import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:meta/meta.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/src/data/archive_apply.dart';
import 'package:moodiary_sync/src/data/codec.dart';
import 'package:moodiary_sync/src/data/media_refs.dart';
import 'package:moodiary_sync/src/data/model/manifest.dart';
import 'package:moodiary_sync/src/data/model/sync_event.dart';
import 'package:moodiary_sync/src/data/remote_lease.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_cancellation_token.dart';
import 'package:moodiary_sync/src/data/sync_exclusive.dart';
import 'package:moodiary_sync/src/data/sync_key_manager.dart';
import 'package:moodiary_sync/src/data/sync_logger.dart';
import 'package:moodiary_sync/src/data/sync_stores.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:path/path.dart' as p;
import 'package:pool/pool.dart';

import 'cloud_state.dart';
import 'remote_keyfile.dart';
import 'sync_keyfile.dart';

@internal
class IncrementalSyncEngine {
  final RemoteObjectStore backend;

  final int concurrency;

  final SyncLogger _logger;

  final Pool _mediaGate;

  final SyncDiaryStore _diaryStore;
  final SyncCategoryStore _categoryStore;
  final SyncPlaceStore _placeStore;
  final SyncTagStore _tagStore;
  final SyncTombstoneStore _tombstoneStore;
  final SyncMediaFiles _mediaFiles;

  final Future<SyncCipher> Function() _cipherProvider;

  SyncCipher? _cipherCache;

  Future<SyncCipher> _cipher() async =>
      _cipherCache ??= await _cipherProvider();

  static const int defaultConcurrency = 8;
  static const int _minConcurrency = 1;
  static const int _maxConcurrency = 32;

  factory IncrementalSyncEngine(
    RemoteObjectStore backend, {
    required SyncLogger logger,
    required SyncDiaryStore diaryStore,
    required SyncCategoryStore categoryStore,
    required SyncPlaceStore placeStore,
    required SyncTagStore tagStore,
    required SyncTombstoneStore tombstoneStore,
    SyncMediaFiles? mediaFiles,
    Future<SyncCipher> Function()? cipherProvider,
    int? concurrency,
    required OpenDiaryRegistry openDiaries,
    required SyncCancellationToken cancellation,
    required SyncDirtyTracker dirty,
    required SyncPendingTracker pending,
    String? cacheDirectory,
    required Future<Set<String>> Function() configuredBackends,
    SyncTrigger? trigger,
  }) {
    final n = concurrency ?? resolveConcurrency();
    return IncrementalSyncEngine._(
      _GatedBackend(backend, n, cancellation),
      n,
      logger,
      diaryStore,
      categoryStore,
      placeStore,
      tagStore,
      tombstoneStore,
      mediaFiles ?? DiskSyncMediaFiles(),
      cipherProvider ?? SyncCipher.current,
      openDiaries,
      cancellation,
      dirty,
      pending,
      cacheDirectory,
      configuredBackends,
      trigger,
    );
  }

  IncrementalSyncEngine._(
    this.backend,
    this.concurrency,
    this._logger,
    this._diaryStore,
    this._categoryStore,
    this._placeStore,
    this._tagStore,
    this._tombstoneStore,
    this._mediaFiles,
    this._cipherProvider,
    this._openDiaries,
    this._cancellation,
    this._dirty,
    this._pending,
    this._cacheDirectory,
    this._configuredBackends,
    this._trigger,
  ) : _mediaGate = Pool(concurrency);

  final OpenDiaryRegistry _openDiaries;
  final SyncCancellationToken _cancellation;
  final SyncDirtyTracker _dirty;
  final SyncPendingTracker _pending;
  final String? _cacheDirectory;
  final Future<Set<String>> Function() _configuredBackends;

  final SyncTrigger? _trigger;

  int _mediaUploaded = 0;

  static int resolveConcurrency() {
    final raw = MoodiaryKVs.syncConcurrency.get() ?? defaultConcurrency;
    return raw.clamp(_minConcurrency, _maxConcurrency).toInt();
  }

  static Future<T> runExclusive<T>(Future<T> Function() body) =>
      runMediaExclusive(body);

  bool _distrustRemoteMedia = false;

  Map<String, Object?> _backendPayload() => {
    'backend': backend.displayName,
    'backendId': backend.persistentBackendId ?? 'transient',
    if (_trigger != null) 'trigger': _trigger.name,
  };

  Future<T> _exclusive<T>(Future<T> Function() body) {
    return runSyncExclusive(
      _cancellation,
      (_) => RemoteLease.protect(backend, () async {
        try {
          return await body();
        } on SyncPausedException {
          _logger.info(
            .syncEnd,
            payload: {..._backendPayload(), 'paused': true},
          );
          rethrow;
        } catch (e) {
          _logger.error(
            .syncEnd,
            reason: .aborted,
            payload: {..._backendPayload(), 'error': e.toString()},
          );
          rethrow;
        }
      }, logger: _logger),
    );
  }

  Future<SyncReport> pull({bool markSynced = true}) async {
    if (_cancellation.isRequested) {
      return const SyncReport(elapsed: Duration.zero, cancelled: true);
    }
    final report = await _exclusive(_pull);
    if (markSynced &&
        report.failed == 0 &&
        report.deferred == 0 &&
        !report.cancelled) {
      _markSynced();
    }
    return report;
  }

  Future<SyncReport> _pull() async => (await _pullCore()).$1;

  Future<(SyncReport, SyncManifest?, Uint8List?)> _pullCore() async {
    final sw = Stopwatch()..start();
    final (manifest, manifestBytes) = await _readCurrentManifest();
    if (manifest == null) {
      sw.stop();
      _logger.info(
        .syncStart,
        payload: {..._backendPayload(), 'direction': 'pull'},
      );
      _logger.warn(.manifestRead, reason: .remoteMissing);
      _logger.info(
        .syncEnd,
        payload: {
          ..._backendPayload(),
          'direction': 'pull',
          'diaryCount': 0,
          'categoryCount': 0,
          'tagCount': 0,
          'failed': 0,
          'elapsedMs': sw.elapsedMilliseconds,
        },
      );
      return (
        SyncReport(elapsed: sw.elapsed, warning: l10n.sync.warnRemoteEmpty),
        null,
        null,
      );
    }
    _logger.info(.manifestRead, payload: {'entries': manifest.entries.length});

    final report = await ArchiveApplier(
      backend,
      policy: const SyncPullPolicy(),
      logger: _logger,
      diaryStore: _diaryStore,
      categoryStore: _categoryStore,
      placeStore: _placeStore,
      tagStore: _tagStore,
      tombstoneStore: _tombstoneStore,
      mediaFiles: _mediaFiles,
      cipherProvider: _cipher,
      concurrency: concurrency,
      openDiaries: _openDiaries,
      cancellation: _cancellation,
      pending: _pending,
      cacheDirectory: _cacheDirectory,
      trigger: _trigger,
    ).apply(manifest);
    if (!report.cancelled) _openDiaries.deferredPull = report.deferred > 0;
    return (report, manifest, manifestBytes);
  }

  Future<SyncReport> push() async {
    if (_cancellation.isRequested) {
      return const SyncReport(elapsed: Duration.zero, cancelled: true);
    }
    final report = await _exclusive(_push);
    if (report.failed == 0 && report.deferred == 0 && !report.cancelled) {
      _markSynced();
    }
    return report;
  }

  Future<SyncReport> sync() async {
    if (_cancellation.isRequested) {
      return const SyncReport(elapsed: Duration.zero, cancelled: true);
    }
    final report = await _exclusive(() async {
      final sw = Stopwatch()..start();
      final (pulled, manifest, manifestBytes) = await _pullCore();
      if (pulled.cancelled) {
        sw.stop();
        return SyncReport(
          pulled: pulled.pulled,
          elapsed: sw.elapsed,
          warning: pulled.warning,
          failed: pulled.failed,
          deferredOpen: pulled.deferredOpen,
          deferredEditing: pulled.deferredEditing,
          rejected: pulled.rejected,
          destination: backend.persistentBackendId,
          cancelled: true,
        );
      }
      final reuse =
          manifest != null &&
          !pulled.pulled.hasEntryChanges &&
          pulled.failed == 0;
      final pushed = await _push(
        preloaded: reuse ? manifest : null,
        preloadedBytes: reuse ? manifestBytes : null,
      );
      sw.stop();
      final warnings = [
        pulled.warning,
        pushed.warning,
      ].whereType<String>().join('\n');
      return SyncReport(
        pushed: pushed.pushed,
        pulled: pulled.pulled,
        elapsed: sw.elapsed,
        warning: warnings.isEmpty ? null : warnings,
        failed: pulled.failed + pushed.failed,
        cancelled: pushed.cancelled,
        rejected: pulled.rejected,
        destination: backend.persistentBackendId,
        skippedOpen: pushed.skippedOpen,
        deferredOpen: pulled.deferredOpen,
        deferredEditing: pulled.deferredEditing,
      );
    });
    if (report.failed == 0 && report.deferred == 0 && !report.cancelled) {
      _markSynced();
    }
    return report;
  }

  static void _markSynced() =>
      MoodiaryKVs.lastSyncTime.set(DateTime.now().millisecondsSinceEpoch);

  static int _writeSeq = 0;

  String _newWriteToken() {
    final id = MoodiaryKVs.syncDeviceId.get() ?? '';
    return '$id:${DateTime.now().microsecondsSinceEpoch}:${_writeSeq++}';
  }

  Future<SyncReport> _push({
    SyncManifest? preloaded,
    Uint8List? preloadedBytes,
  }) async {
    _distrustRemoteMedia = SyncKeyManager.hasForceMediaReupload(
      backend.persistentBackendId,
    );
    final sw = Stopwatch()..start();
    _mediaUploaded = 0;
    _logger.info(
      .syncStart,
      payload: {..._backendPayload(), 'direction': 'push'},
    );
    SyncManifest? read = preloaded;
    var baseBytes = preloadedBytes;

    if (read == null) {
      (read, baseBytes) = await _readCurrentManifest();
    }
    final manifest = read ?? .empty();

    _logger.info(.manifestRead, payload: {'entries': manifest.entries.length});
    final updated = manifest.copyForUpdate();

    final remoteMedia = manifest.referencedMedia();

    bool stillReferenced(String ref) =>
        updated.entries.values.any((e) => !e.deleted && e.media.contains(ref));

    final openSnapshot = _openDiaries.editingSnapshot();
    final allDiaries = await _diaryStore.getAllDiaries();
    final diaries = allDiaries
        .where((d) => !openSnapshot.contains(d.id))
        .toList();
    final skippedOpen = allDiaries.length - diaries.length;
    final categories = await _categoryStore.getAllCategoriesForSync();
    final tags = await _tagStore.getAllTagsForSync();
    final places = await _placeStore.getAllPlacesForSync();

    int diaryChanged = 0;
    int categoryChanged = 0;
    int tagChanged = 0;
    int placeChanged = 0;
    int failed = 0;

    final trackingId = backend.persistentBackendId;
    final configuredBackends = await _configuredBackends();
    final tombstones = TombstoneBatch(await _tombstoneStore.getAll());
    final coveredTombstoneKeys = <String>[];

    final pushedDiaryIds = <String>[];

    final deferredObjectDeletes = <String>[];
    final deferredMediaDeletes = <String>{};

    void scheduleCleanup(String key) {
      if (trackingId == null) {
        coveredTombstoneKeys.add(key);
        return;
      }
      final pushed = tombstones[key]?.pushedBackends ?? const <String>[];
      if (pushed.toSet().containsAll(configuredBackends)) {
        coveredTombstoneKeys.add(key);
      }
    }

    Future<void> pushOneDiary(Diary diary) async {
      if (_cancellation.isRequested) return;
      final key = SyncKeys.diary(diary.id);
      final remoteEntry = manifest.entries[key];

      final remoteMs = remoteEntry?.timeMs;
      if (remoteMs != null &&
          diary.lastModified.millisecondsSinceEpoch <= remoteMs) {
        _logger.info(
          .diarySkip,
          reason: .upToDate,
          payload: {'diaryId': diary.id},
        );
        pushedDiaryIds.add(diary.id);
        return;
      }

      try {
        final confirmedRefs = await _pushDiaryMedia(diary, remoteMedia);
        final bytes = await (await _cipher()).encode(
          SyncKeys.diaryObjectPath(diary.id),
          diary.toJson(),
        );
        await backend.writeObject(SyncKeys.diaryObjectPath(diary.id), bytes);
        updated.entries[key] = ManifestEntry(
          extra: manifest.entries[key]?.extra ?? {},
          timeMs: diary.lastModified.millisecondsSinceEpoch,
          media: confirmedRefs,
        );
        remoteMedia.addAll(confirmedRefs);
        final newRefs = _mediaRefs(diary).toSet();
        final staleRefs =
            (remoteEntry?.deleted ?? true
                    ? const <String>[]
                    : remoteEntry!.media)
                .where((r) => !newRefs.contains(r) && !stillReferenced(r))
                .toList();
        deferredMediaDeletes.addAll(staleRefs);
        remoteMedia.removeAll(staleRefs);
        pushedDiaryIds.add(diary.id);
        diaryChanged++;
        _logger.info(
          .diaryUpload,
          payload: {
            'diaryId': diary.id,
            'bytes': bytes.length,
            'lastModified': diary.lastModified.toIso8601String(),
          },
        );
      } catch (e) {
        failed++;
        _logger.error(
          .diaryUpload,
          payload: {'diaryId': diary.id, 'detail': e.toString()},
        );
      }
    }

    Future<void> pushOneTag(Tag tag) async {
      if (_cancellation.isRequested) return;
      final key = SyncKeys.tag(tag.id);
      final remoteEntry = manifest.entries[key];
      final remoteMs = remoteEntry?.timeMs;
      if (remoteMs != null &&
          tag.lastModified.millisecondsSinceEpoch <= remoteMs) {
        _logger.info(.tagSkip, reason: .upToDate, payload: {'tagId': tag.id});
        return;
      }
      try {
        final bytes = await (await _cipher()).encode(
          SyncKeys.tagObjectPath(tag.id),
          tag.toJson(),
        );
        await backend.writeObject(SyncKeys.tagObjectPath(tag.id), bytes);
        updated.entries[key] = ManifestEntry(
          extra: manifest.entries[key]?.extra ?? {},
          timeMs: tag.lastModified.millisecondsSinceEpoch,
        );
        tagChanged++;
        _logger.info(
          .tagUpload,
          payload: {'tagId': tag.id, 'bytes': bytes.length},
        );
      } catch (e) {
        failed++;
        _logger.error(
          .tagUpload,
          payload: {'tagId': tag.id, 'detail': e.toString()},
        );
      }
    }

    await runPooled(tags, concurrency, pushOneTag);

    await runPooled(diaries, concurrency, pushOneDiary);

    Future<void> pushOneCategory(Category category) async {
      if (_cancellation.isRequested) return;
      final key = SyncKeys.category(category.id);
      final remoteEntry = manifest.entries[key];
      final remoteMs = remoteEntry?.timeMs;
      final localMs = category.lastModified.millisecondsSinceEpoch;
      final replacesTombstone =
          remoteEntry?.deleted == true &&
          category.deleted &&
          localMs == remoteMs;
      if (remoteMs != null && localMs <= remoteMs && !replacesTombstone) {
        _logger.info(
          .categorySkip,
          reason: .upToDate,
          payload: {'categoryId': category.id},
        );
        return;
      }
      try {
        final bytes = await (await _cipher()).encode(
          SyncKeys.categoryObjectPath(category.id),
          category.toJson(),
        );
        await backend.writeObject(
          SyncKeys.categoryObjectPath(category.id),
          bytes,
        );
        updated.entries[key] = ManifestEntry(
          extra: manifest.entries[key]?.extra ?? {},
          timeMs: category.lastModified.millisecondsSinceEpoch,
        );
        categoryChanged++;
        _logger.info(
          .categoryUpload,
          payload: {'categoryId': category.id, 'bytes': bytes.length},
        );
      } catch (e) {
        failed++;
        _logger.error(
          .categoryUpload,
          payload: {'categoryId': category.id, 'detail': e.toString()},
        );
      }
    }

    await runPooled(categories, concurrency, pushOneCategory);

    Future<void> pushOnePlace(Place place) async {
      if (_cancellation.isRequested) return;
      final key = SyncKeys.place(place.id);
      final remoteEntry = manifest.entries[key];
      final remoteMs = remoteEntry?.timeMs;
      if (remoteMs != null &&
          place.lastModified.millisecondsSinceEpoch <= remoteMs) {
        _logger.info(
          .placeSkip,
          reason: .upToDate,
          payload: {'placeId': place.id, 'placeName': place.name},
        );
        return;
      }
      try {
        final bytes = await (await _cipher()).encode(
          SyncKeys.placeObjectPath(place.id),
          place.toJson(),
        );
        await backend.writeObject(SyncKeys.placeObjectPath(place.id), bytes);
        updated.entries[key] = ManifestEntry(
          extra: manifest.entries[key]?.extra ?? {},
          timeMs: place.lastModified.millisecondsSinceEpoch,
        );
        placeChanged++;
        _logger.info(
          .placeUpload,
          payload: {
            'placeId': place.id,
            'placeName': place.name,
            'bytes': bytes.length,
          },
        );
      } catch (e) {
        failed++;
        _logger.error(
          .placeUpload,
          payload: {'placeId': place.id, 'detail': e.toString()},
        );
      }
    }

    await runPooled(places, concurrency, pushOnePlace);

    void pushOneTombstone(SyncTombstone t) {
      final key = t.key;
      final remoteEntry = manifest.entries[key];
      final kind = t.kind;
      if (kind == null) {
        _logger.warn(.error, reason: .unknownTombstone, payload: {'key': key});
        return;
      }
      if (kind == .category) return;
      final (skipKind, pushKind, idKey) = kind == .diary
          ? (
              SyncEventKind.diarySkip,
              SyncEventKind.diaryTombstonePush,
              'diaryId',
            )
          : (
              SyncEventKind.placeSkip,
              SyncEventKind.placeTombstonePush,
              'placeId',
            );
      if (remoteEntry == null || remoteEntry.deleted) {
        if (trackingId != null) tombstones.markPushed(key, trackingId);
        scheduleCleanup(key);
        return;
      }
      if (remoteEntry.timeMs >= t.timeMs) {
        _logger.info(
          skipKind,
          reason: .remoteNewer,
          payload: {
            idKey: t.entityId,
            'remoteMs': remoteEntry.timeMs,
            'localDeleteMs': t.timeMs,
          },
        );
        return;
      }
      updated.entries[key] = ManifestEntry(
        timeMs: t.timeMs,
        deleted: true,
        extra: remoteEntry.extra,
      );
      if (kind == .diary) {
        deferredObjectDeletes.add(SyncKeys.diaryObjectPath(t.entityId));
        final staleRefs = remoteEntry.media
            .where((r) => !stillReferenced(r))
            .toList();
        deferredMediaDeletes.addAll(staleRefs);
        remoteMedia.removeAll(staleRefs);
        diaryChanged++;
      } else {
        deferredObjectDeletes.add(SyncKeys.placeObjectPath(t.entityId));
        placeChanged++;
      }
      if (trackingId != null) tombstones.markPushed(key, trackingId);
      _logger.info(
        pushKind,
        payload: {idKey: t.entityId, 'tombstoneMs': t.timeMs},
      );
      scheduleCleanup(key);
    }

    for (final t in tombstones.snapshot()) {
      if (_cancellation.isRequested) break;
      pushOneTombstone(t);
    }

    if (diaryChanged > 0 ||
        categoryChanged > 0 ||
        tagChanged > 0 ||
        placeChanged > 0) {
      await _commitManifest(updated, baseBytes);
    }

    await _deleteRemoteObjects(deferredObjectDeletes);
    final mediaToDelete = deferredMediaDeletes
        .where((r) => !stillReferenced(r))
        .toList();
    await _deleteRemoteMediaRefs(mediaToDelete);
    for (final key in coveredTombstoneKeys) {
      tombstones.remove(key);
    }
    await tombstones.flush(_tombstoneStore);
    for (final id in pushedDiaryIds) {
      _dirty.clearDirty(id);
    }

    sw.stop();
    final stopped = _cancellation.isRequested;
    if (_distrustRemoteMedia && failed == 0 && !stopped) {
      SyncKeyManager.clearForceMediaReupload(backend.persistentBackendId);
      _distrustRemoteMedia = false;
    }
    _logger.info(
      .syncEnd,
      reason: stopped ? .stopped : null,
      payload: {
        ..._backendPayload(),
        'direction': 'push',
        'diaryCount': diaryChanged,
        'categoryCount': categoryChanged,
        'tagCount': tagChanged,
        'placeCount': placeChanged,
        'mediaCount': _mediaUploaded,
        'failed': failed,
        'cancelled': stopped,
        'skippedOpen': skippedOpen,
        'elapsedMs': sw.elapsedMilliseconds,
      },
    );
    final warnings = [
      if (failed > 0) l10n.sync.warnFailedSkipped(count: failed),
      if (stopped) l10n.sync.warnStopped,
    ].join('\n');
    return SyncReport(
      pushed: SyncCounts(
        diaries: diaryChanged,
        categories: categoryChanged,
        tags: tagChanged,
        places: placeChanged,
        mediaFiles: _mediaUploaded,
      ),
      elapsed: sw.elapsed,
      warning: warnings.isEmpty ? null : warnings,
      failed: failed,
      cancelled: stopped,
      skippedOpen: skippedOpen,
    );
  }

  Future<Uint8List> _commitManifest(
    SyncManifest updated,
    Uint8List? baseBytes, {
    SyncCipher? cipher,
  }) async {
    final token = _newWriteToken();
    final manifestBytes = await (cipher ?? await _cipher()).encode(
      SyncKeys.manifestPath,
      updated.withWriteToken(token).toJson(),
    );
    if (!listEquals(
      await backend.readObject(SyncKeys.manifestPath),
      baseBytes,
    )) {
      throw SyncException(l10n.sync.errManifestRacePush, kind: .manifestRace);
    }
    await backend.writeObject(SyncKeys.manifestPath, manifestBytes);
    final readback = await _readManifest();
    if (readback?.writeToken != token) {
      throw SyncException(l10n.sync.errManifestRacePush, kind: .manifestRace);
    }
    _logger.info(
      .manifestWrite,
      payload: {
        'entries': updated.entries.length,
        'bytes': manifestBytes.length,
      },
    );
    return manifestBytes;
  }

  Future<void> _uploadPendingKeyfile(CloudState state, List<int> dek) async {
    final id = backend.persistentBackendId;
    if (id == null || !SyncKeyManager.pendingUploadBackends().contains(id)) {
      return;
    }
    try {
      final keyId = await SyncKeyManager.keyId(dek);
      final remote = state.envelope;
      final cached = SyncKeyManager.localEnvelope(keyId);
      if (remote == null ||
          remote.keyId != keyId ||
          cached == null ||
          cached.passwords.isEmpty) {
        return;
      }
      await replaceKeys(
        backend,
        state.keys,
        remote.replacePassword(cached).toBytes(),
      );
      SyncKeyManager.clearPendingUpload(id);
    } on SyncKeyConflictException catch (e) {
      _logger.error(
        .keyConflict,
        payload: {..._backendPayload(), 'detail': e.message},
      );
      rethrow;
    } catch (e) {
      _logger.warn(
        .keyfileUpload,
        payload: {..._backendPayload(), 'detail': e.toString()},
      );
    }
  }

  Future<(SyncManifest?, Uint8List?)> _readCurrentManifest() async {
    final cipher = await _cipher();
    final inner = (backend as _GatedBackend)._inner;
    final state = await CloudStateClassifier.read(
      backend,
      cipher: cipher,
      listing: inner is IRemoteSyncBackend ? inner : null,
    );
    if (!state.ready) {
      if (_trigger != null && _trigger != SyncTrigger.manual) {
        throw SyncPausedException(state.message);
      }
      state.requireReady();
    }
    if (!cipher.encrypted) {
      if (state.envelope?.plaintext != true) {
        await replaceKeys(backend, state.keys, SyncKeyfile.sentinel);
      }
    } else if (state.envelope?.keyId == null) {
      final next = SyncKeyManager.localEnvelope(
        await SyncKeyManager.keyId(cipher.aesKey!),
        legacy: state,
      );
      if (next == null) {
        if (_trigger != null && _trigger != SyncTrigger.manual) {
          throw SyncPausedException(l10n.sync.cloudWrap);
        }
        throw SyncException(l10n.sync.errKeyfileNoLocalCache);
      }
      await publishEnvelope(backend, state, next);
      SyncKeyManager.cacheKeyfile(next);
      if (backend.persistentBackendId case final id?) {
        SyncKeyManager.clearPendingUpload(id);
      }
    } else {
      await _uploadPendingKeyfile(state, cipher.aesKey!);
    }
    final manifest = state.manifest;
    if (manifest != null && manifest.version == 5) {
      return (manifest, state.baseline);
    }
    final updated = manifest?.copyForUpdate() ?? SyncManifest.empty();
    final bytes = await _commitManifest(updated, state.baseline);
    if (manifest != null) MoodiaryKVs.syncMigrated.set(true);
    return (updated, bytes);
  }

  Future<SyncManifest?> _readManifest() async {
    final bytes = await backend.readObject(SyncKeys.manifestPath);
    if (bytes == null) return null;
    return _decodeManifest(bytes);
  }

  Future<SyncManifest> _decodeManifest(Uint8List bytes) async {
    final decoded = await (await _cipher()).decode(
      SyncKeys.manifestPath,
      bytes,
    );
    if (decoded is! Map<String, dynamic>) {
      throw SyncException(l10n.sync.errManifestCorrupt, kind: .manifestCorrupt);
    }
    return .fromJson(decoded);
  }

  List<String> _mediaRefs(Diary diary) => [
    for (final e in collectDiaryMediaEntries(diary))
      SyncKeys.mediaRef(e.$1, e.$2),
  ];

  Future<List<String>> _pushDiaryMedia(
    Diary diary,
    Set<String> remoteMedia,
  ) async {
    final entries = collectDiaryMediaEntries(diary);
    final results = await Future.wait(
      entries.map((e) => _uploadMediaIfNeeded(e.$1, e.$2, remoteMedia)),
      eagerError: false,
    );
    if (results.any((r) => r == false)) {
      throw SyncException(l10n.sync.errMediaUpload);
    }
    return [
      for (var i = 0; i < entries.length; i++)
        if (results[i] == true) SyncKeys.mediaRef(entries[i].$1, entries[i].$2),
    ];
  }

  Future<bool?> _uploadMediaIfNeeded(
    String type,
    String filename,
    Set<String> remoteMedia,
  ) {
    if (remoteMedia.contains(SyncKeys.mediaRef(type, filename))) {
      return .value(true);
    }
    return _mediaGate.withResource(
      () => _uploadMediaNow(type, filename, remoteMedia),
    );
  }

  Future<bool?> _uploadMediaNow(
    String type,
    String filename,
    Set<String> remoteMedia,
  ) async {
    try {
      if (!await _mediaFiles.exists(type, filename)) {
        _logger.warn(
          .mediaSkip,
          reason: .localMissing,
          payload: {'type': type, 'filename': filename},
        );
        return null;
      }

      final remotePath = SyncKeys.mediaObjectPath(type, filename);
      // stat 失败照常上传：无 ListBucket 权限的 S3 回 403、反代回 405/429，都不是 404
      String? remoteModified;
      try {
        remoteModified = _distrustRemoteMedia || (await _cipher()).encrypted
            ? null
            : await backend.statObject(remotePath);
      } catch (e) {
        _logger.warn(
          .mediaSkip,
          reason: .probeFailed,
          payload: {'type': type, 'filename': filename, 'detail': e.toString()},
        );
      }
      if (remoteModified != null) {
        _logger.info(
          .mediaSkip,
          reason: .remoteExists,
          payload: {'type': type, 'filename': filename},
        );
        remoteMedia.add(SyncKeys.mediaRef(type, filename));
        return true;
      }

      final localPath = _mediaFiles.realPath(type, filename);
      final int bytes;
      if (localPath != null && backend.supportsFileObjects) {
        bytes = await _uploadMediaByFile(localPath, remotePath);
      } else {
        final plain = await _mediaFiles.read(type, filename);
        final encrypted = await (await _cipher()).encryptBytes(
          remotePath,
          plain,
        );
        await backend.writeObject(remotePath, encrypted);
        bytes = encrypted.length;
      }
      _logger.info(
        .mediaUpload,
        payload: {'type': type, 'filename': filename, 'bytes': bytes},
      );
      _mediaUploaded++;
      remoteMedia.add(SyncKeys.mediaRef(type, filename));
      return true;
    } catch (e) {
      _logger.error(
        .mediaUpload,
        payload: {'type': type, 'filename': filename, 'detail': e.toString()},
      );
      return false;
    }
  }

  Future<void> _deleteRemoteObjects(Iterable<String> paths) async {
    await Future.wait(
      paths.map((path) async {
        try {
          await backend.deleteObject(path);
        } catch (_) {}
      }),
      eagerError: false,
    );
  }

  Future<void> _deleteRemoteMediaRefs(Iterable<String> refs) async {
    await Future.wait(
      refs.map((ref) async {
        try {
          await backend.deleteObject(SyncKeys.mediaObjectPathFromRef(ref));
          _logger.info(.mediaDelete, payload: {'ref': ref});
        } catch (_) {}
      }),
      eagerError: false,
    );
  }

  Future<int> _uploadMediaByFile(String localPath, String remotePath) async {
    final temp = await _mediaTempFile('enc');
    try {
      await (await _cipher()).encryptFileTo(remotePath, localPath, temp.path);
      await backend.writeObjectFile(remotePath, temp.path);
      return await temp.length();
    } finally {
      try {
        await temp.delete();
      } catch (_) {}
    }
  }

  Future<File> _mediaTempFile(String tag) async {
    final dir = Directory(
      p.join(
        _cacheDirectory ?? PlatformService.get().applicationCachePath,
        'sync-media',
      ),
    );
    await dir.create(recursive: true);
    return File(p.join(dir.path, '$tag-${uuidV7()}.tmp'));
  }
}

class _GatedBackend implements RemoteObjectStore {
  final RemoteObjectStore _inner;
  final Pool _gate;

  final SyncCancellationToken token;
  Future<T> _run<T>(Future<T> Function() action) => _gate.withResource(() {
    RemoteLease.check();
    if (token.isRequested) throw SyncException(l10n.sync.warnStopped);
    return action();
  });
  _GatedBackend(this._inner, int concurrency, this.token)
    : _gate = Pool(concurrency);

  @override
  Future<Uint8List?> readObject(String key) => key == SyncKeys.lockPath
      ? _inner.readObject(key)
      : _run(() => _inner.readObject(key));

  @override
  Future<void> writeObject(String key, Uint8List bytes) =>
      key == SyncKeys.lockPath
      ? _inner.writeObject(key, bytes)
      : _run(() => _inner.writeObject(key, bytes));

  @override
  bool get supportsFileObjects => _inner.supportsFileObjects;

  @override
  Future<bool> readObjectToFile(String key, String filePath) =>
      _run(() => _inner.readObjectToFile(key, filePath));

  @override
  Future<void> writeObjectFile(String key, String filePath) =>
      _run(() => _inner.writeObjectFile(key, filePath));

  @override
  Future<ExclusiveCreate> tryCreateExclusive(String key, Uint8List bytes) =>
      _run(() => _inner.tryCreateExclusive(key, bytes));

  @override
  Future<void> deleteObject(String key) => key == SyncKeys.lockPath
      ? _inner.deleteObject(key)
      : _run(() => _inner.deleteObject(key));

  @override
  Future<String?> statObject(String key) => _run(() => _inner.statObject(key));

  @override
  String get displayName => _inner.displayName;

  @override
  String? get persistentBackendId => _inner.persistentBackendId;
}

Future<void> purgeSyncMediaTemp() async {
  final dir = Directory(
    p.join(PlatformService.get().applicationCachePath, 'sync-media'),
  );
  try {
    if (await dir.exists()) await dir.delete(recursive: true);
  } catch (_) {}
}
