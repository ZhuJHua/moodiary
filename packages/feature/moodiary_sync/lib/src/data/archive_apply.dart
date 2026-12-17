import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:fast_crypto/fast_crypto.dart';
import 'package:fast_image/fast_image.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_sync/src/data/codec.dart';
import 'package:moodiary_sync/src/data/media_refs.dart';
import 'package:moodiary_sync/src/data/model/manifest.dart';
import 'package:moodiary_sync/src/data/model/sync_event.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_cancellation_token.dart';
import 'package:moodiary_sync/src/data/sync_logger.dart';
import 'package:moodiary_sync/src/data/sync_stores.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:path/path.dart' as p;
import 'package:pool/pool.dart';

abstract class ArchiveApplyPolicy {
  const ArchiveApplyPolicy();

  bool get appliesTombstones;

  bool get localTombstonesBlockWrite;
}

class SyncPullPolicy extends ArchiveApplyPolicy {
  const SyncPullPolicy();

  @override
  bool get appliesTombstones => true;

  @override
  bool get localTombstonesBlockWrite => true;
}

class RestorePolicy extends ArchiveApplyPolicy {
  const RestorePolicy();

  @override
  bool get appliesTombstones => false;

  @override
  bool get localTombstonesBlockWrite => false;
}

class ArchiveApplier {
  final RemoteObjectStore backend;
  final ArchiveApplyPolicy policy;
  final SyncLogger _logger;
  final SyncDiaryStore _diaryStore;
  final SyncCategoryStore _categoryStore;
  final SyncPlaceStore _placeStore;
  final SyncTagStore _tagStore;
  final SyncTombstoneStore _tombstoneStore;
  final SyncMediaFiles _mediaFiles;
  final Future<SyncCipher> Function() _cipherProvider;
  final int concurrency;
  final Pool _mediaGate;

  factory ArchiveApplier(
    RemoteObjectStore backend, {
    required ArchiveApplyPolicy policy,
    required SyncLogger logger,
    required SyncDiaryStore diaryStore,
    required SyncCategoryStore categoryStore,
    required SyncPlaceStore placeStore,
    required SyncTagStore tagStore,
    required SyncTombstoneStore tombstoneStore,
    SyncMediaFiles? mediaFiles,
    Future<SyncCipher> Function()? cipherProvider,
    int concurrency = 4,
    String? cacheDirectory,
    required OpenDiaryRegistry openDiaries,
    required SyncCancellationToken cancellation,
    required SyncPendingTracker pending,
    SyncTrigger? trigger,
  }) => ArchiveApplier._(
    backend,
    policy,
    concurrency,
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
    pending,
    cacheDirectory,
    trigger,
  );

  ArchiveApplier._(
    this.backend,
    this.policy,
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
    this._pending,
    this._cacheDirectory,
    this._trigger,
  ) : _mediaGate = Pool(concurrency);

  final OpenDiaryRegistry _openDiaries;
  final SyncCancellationToken _cancellation;
  final SyncPendingTracker _pending;
  final String? _cacheDirectory;

  final SyncTrigger? _trigger;

  int _mediaFailed = 0;
  int _mediaDownloaded = 0;

  SyncCipher? _cipherCache;

  Future<SyncCipher> _cipher() async =>
      _cipherCache ??= await _cipherProvider();

  bool get _restoring => !policy.localTombstonesBlockWrite;

  Map<String, Object?> _backendPayload() => {
    'backend': backend.displayName,
    'backendId': backend.persistentBackendId ?? 'transient',
    if (_trigger != null) 'trigger': _trigger.name,
  };

  final _rejected = <String>{};
  void _reject(String path) {
    _rejected.add(path);
    _logger.error(
      .error,
      payload: {'path': path, 'detail': l10n.sync.errDecryptFailed},
    );
  }

  Future<dynamic> _decode(String path, Uint8List bytes) async {
    try {
      return await (await _cipher()).decode(path, bytes);
    } on CryptoError catch (e) {
      if (e.kind != .io) _reject(path);
      rethrow;
    } on SyncException {
      _reject(path);
      rethrow;
    }
  }

  Future<SyncReport> apply(SyncManifest manifest) async {
    final restoring = _restoring;
    final confirmedMedia = manifest.referencedMedia();
    final sw = Stopwatch()..start();
    _mediaFailed = 0;
    _mediaDownloaded = 0;
    _logger.info(
      .syncStart,
      payload: {
        ..._backendPayload(),
        'direction': restoring ? 'restore' : 'pull',
      },
    );
    final diaryRepo = _diaryStore;
    final categoryRepo = _categoryStore;
    final placeRepo = _placeStore;
    final localDiaries = {
      for (final d in await diaryRepo.getAllDiaries()) d.id: d,
    };
    final localPlaces = {
      for (final p in await placeRepo.getAllPlacesForSync()) p.id: p,
    };
    final localCategories = {
      for (final c in await categoryRepo.getAllCategoriesForSync()) c.id: c,
    };
    final hasTags = manifest.entries.keys.any(
      (key) => key.startsWith(SyncKeys.tagPrefix),
    );
    final localTags = {
      if (hasTags)
        for (final tag in await _tagStore.getAllTagsForSync()) tag.id: tag,
    };
    final tombstones = TombstoneBatch(await _tombstoneStore.getAll());

    final pending = _pending;
    {
      final newDiaries = <String>{};
      final updDiaries = <String>{};
      final newCategories = <String>{};
      final updCategories = <String>{};
      for (final entry in manifest.entries.entries) {
        if (entry.value.deleted) continue;
        final remoteMs = entry.value.timeMs;
        if (entry.key.startsWith(SyncKeys.diaryPrefix)) {
          final id = entry.key.substring(SyncKeys.diaryPrefix.length);
          final local = localDiaries[id];
          final tombMs = tombstones[entry.key]?.timeMs;
          if (local == null) {
            if (tombMs == null || remoteMs > tombMs) newDiaries.add(id);
          } else if (remoteMs > local.lastModified.millisecondsSinceEpoch) {
            updDiaries.add(id);
          }
        } else if (entry.key.startsWith(SyncKeys.categoryPrefix)) {
          final id = entry.key.substring(SyncKeys.categoryPrefix.length);
          final local = localCategories[id];
          if (local == null) {
            newCategories.add(id);
          } else if (remoteMs > local.lastModified.millisecondsSinceEpoch) {
            updCategories.add(id);
          }
        }
      }
      pending.begin(
        newDiaryIds: newDiaries,
        updateDiaryIds: updDiaries,
        newCategoryIds: newCategories,
        updateCategoryIds: updCategories,
      );
    }

    final trackingId = backend.persistentBackendId;
    final fromSync = trackingId != null;

    int skipped = 0;
    int deferredEditing = 0, deferredOpen = 0;
    int diaryChanged = 0;
    int categoryChanged = 0;
    int tagChanged = 0;
    int placeChanged = 0;
    int failed = 0;

    final legacyAudioNames = <String, Future<String?>>{};

    Future<void> pullOneEntry(MapEntry<String, ManifestEntry> entry) async {
      if (_cancellation.isRequested) return;
      final key = entry.key;
      final isTombstone = entry.value.deleted;
      try {
        if (key.startsWith(SyncKeys.diaryPrefix)) {
          final id = key.substring(SyncKeys.diaryPrefix.length);
          final remoteMs = entry.value.timeMs;
          final localMs =
              localDiaries[id]?.lastModified.millisecondsSinceEpoch ??
              (restoring ? null : tombstones[key]?.timeMs);
          if (isTombstone) {
            if (restoring || localMs != null && localMs > remoteMs) return;
          } else if (localMs != null && remoteMs <= localMs) {
            skipped++;
            _logger.info(
              .diarySkip,
              reason: .upToDate,
              payload: {'diaryId': id},
            );
            final local = localDiaries[id];
            if (local != null) await _pullDiaryMedia(local, confirmedMedia);
            return;
          }
          late final Map<String, dynamic> decoded;
          late Diary diary;
          Diary? previous;
          if (!isTombstone) {
            final bytes = await backend.readObject(
              SyncKeys.diaryObjectPath(id),
            );
            if (bytes == null && (await _cipher()).encrypted) {
              _reject(SyncKeys.diaryObjectPath(id));
              throw SyncException(l10n.sync.errDecryptFailed);
            }
            if (bytes == null) {
              return;
            }
            final data = await _decode(SyncKeys.diaryObjectPath(id), bytes);
            if (data is! Map<String, dynamic>) {
              throw SyncException(l10n.sync.errDecryptFailed);
            }

            decoded = data;
            await _adoptLegacyAudioNames(decoded, manifest, legacyAudioNames);
            if (LegacyMood.fromName(decoded['mood'] as String?)
                case final legacy?) {
              decoded['mood'] = legacy.mood?.name;
              if (legacy.scene case final scene?) {
                final tags = List<String>.from(decoded['tags'] as List? ?? []);
                final tag = scene.labelOf(l10n);
                if (!tags.contains(tag)) tags.add(tag);
                decoded['tags'] = tags;
              }
            }
            _adoptLegacyDocument(decoded);
            diary = Diary.fromJson(decoded);
            if (diary.id != id ||
                (!restoring &&
                    diary.lastModified.millisecondsSinceEpoch < remoteMs)) {
              _reject(SyncKeys.diaryObjectPath(id));
              failed++;
              _logger.error(
                .diaryDownload,
                payload: {'key': key, 'objectId': diary.id},
              );
              return;
            }
            await _pullDiaryMedia(diary, confirmedMedia);
          }
          final result = await _openDiaries.runRemoteWrite(id, () async {
            if (isTombstone) {
              final tombstoneMs = entry.value.timeMs;
              final local = await diaryRepo.getDiaryByBusinessId(id);
              if (local != null &&
                  local.lastModified.millisecondsSinceEpoch > tombstoneMs) {
                _logger.info(
                  .diarySkip,
                  reason: .localNewer,
                  payload: {
                    'diaryId': id,
                    'localLastModified': local.lastModified.toIso8601String(),
                    'tombstoneMs': tombstoneMs,
                  },
                );
                return;
              }
              if (local != null) {
                tombstones.add(
                  await diaryRepo.tombstoneDiary(local, fromSync: fromSync),
                );
                previous = local;
                diaryChanged++;
                _logger.info(.diaryTombstonePull, payload: {'diaryId': id});
              }
              if (trackingId != null) tombstones.markPushed(key, trackingId);
              return;
            }
            Future<({Diary? local, bool stale})> fresh() async {
              final local = await diaryRepo.getDiaryByBusinessId(id);
              final ms =
                  local?.lastModified.millisecondsSinceEpoch ??
                  (restoring
                      ? null
                      : (await _tombstoneStore.getByKey(key))?.timeMs);
              return (local: local, stale: ms != null && remoteMs <= ms);
            }

            void skip() {
              skipped++;
              pending.completeDiary(id);
              _logger.info(
                .diarySkip,
                reason: .upToDate,
                payload: {'diaryId': id},
              );
            }

            var check = await fresh();
            if (check.stale) return skip();
            if (decoded['position'] is Map && decoded['placeId'] == null) {
              await _adoptLegacyPosition(decoded);
              diary = diary.copyWith(placeId: decoded['placeId'] as String?);
              check = await fresh();
              if (check.stale) return skip();
            }
            if (decoded['tags'] case final List names
                when !decoded.containsKey('tagIds')) {
              diary = diary.copyWith(
                tagIds: await _tagStore.adoptLegacyTags(
                  List<String>.from(names),
                  fromSync: fromSync,
                  restoring: restoring,
                ),
              );
              // Adoption runs its own transaction; a local write may land meanwhile.
              check = await fresh();
              if (check.stale) return skip();
            }
            final oldDiary = check.local;
            await diaryRepo.insertADiary(
              restoring && oldDiary == null
                  ? diary.copyWith(lastModified: DateTime.timestamp())
                  : diary,
              fromSync: fromSync,
            );
            tombstones.remove(key);
            previous = oldDiary;
            pending.completeDiary(id);
            diaryChanged++;
            _logger.info(
              .diaryDownload,
              payload: {
                'diaryId': id,
                'lastModified': diary.lastModified.toIso8601String(),
              },
            );
          }, deferIfOpen: isTombstone);
          if (previous case final old?) {
            if (isTombstone) {
              await _deleteLocalMedia(old);
            } else {
              await _mediaFiles.cleanUpReplaced(old, diary);
            }
          }
          if (result == .deferredEditing) deferredEditing++;
          if (result == .deferredOpen) deferredOpen++;
          if (result != .applied) {
            if (fromSync) _openDiaries.deferredPull = true;
            _logger.info(
              .diarySkip,
              reason: .openDiary,
              payload: {'diaryId': id},
            );
          }
        } else if (key.startsWith(SyncKeys.categoryPrefix)) {
          final id = key.substring(SyncKeys.categoryPrefix.length);
          if (isTombstone) {
            final local = await categoryRepo.getCategoryById(id);
            final ms = entry.value.timeMs;
            if (local != null &&
                (restoring ||
                    local.lastModified.millisecondsSinceEpoch > ms ||
                    (local.deleted &&
                        local.lastModified.millisecondsSinceEpoch == ms))) {
              skipped++;
              return;
            }
            final time = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
            final category =
                local ?? Category(id: id, categoryName: '', lastModified: time);
            await categoryRepo.insertACategory(
              category.copyWith(deleted: true, lastModified: time),
              fromSync: fromSync,
            );
            categoryChanged++;
            _logger.info(.categoryTombstonePull, payload: {'categoryId': id});
            return;
          }
          final remoteMs = entry.value.timeMs;
          final local = localCategories[id];
          final localMs = restoring && local?.deleted == true
              ? null
              : local?.lastModified.millisecondsSinceEpoch;
          if (localMs != null && remoteMs <= localMs) {
            skipped++;
            _logger.info(
              .categorySkip,
              reason: .upToDate,
              payload: {'categoryId': id},
            );
            return;
          }
          final bytes = await backend.readObject(
            SyncKeys.categoryObjectPath(id),
          );
          if (bytes == null && (await _cipher()).encrypted) {
            _reject(SyncKeys.categoryObjectPath(id));
            throw SyncException(l10n.sync.errDecryptFailed);
          }
          final decoded = bytes == null
              ? null
              : await _decode(SyncKeys.categoryObjectPath(id), bytes);
          if (decoded is! Map<String, dynamic>) {
            failed++;
            _logger.error(
              .categoryDownload,
              reason: .remoteMissing,
              payload: {'categoryId': id},
            );
            return;
          }
          final freshLocal = await categoryRepo.getCategoryById(id);
          final reviving = restoring && freshLocal?.deleted == true;
          final freshMs = reviving
              ? null
              : freshLocal?.lastModified.millisecondsSinceEpoch;
          if (freshMs != null && remoteMs <= freshMs) {
            pending.completeCategory(id);
            _logger.info(
              .categorySkip,
              reason: .upToDate,
              payload: {'categoryId': id},
            );
            return;
          }
          final category = Category.fromJson(decoded);
          if (category.id != id ||
              !restoring &&
                  category.lastModified.millisecondsSinceEpoch < remoteMs) {
            _reject(SyncKeys.categoryObjectPath(id));
            failed++;
            _logger.error(
              .categoryDownload,
              payload: {'key': key, 'objectId': category.id},
            );
            return;
          }
          if (restoring && category.deleted && freshLocal != null) {
            skipped++;
            pending.completeCategory(id);
            _logger.info(
              .categorySkip,
              reason: .localExists,
              payload: {'categoryId': id},
            );
            return;
          }
          await categoryRepo.insertACategory(
            restoring && (freshLocal == null || reviving) && !category.deleted
                ? category.copyWith(lastModified: DateTime.timestamp())
                : category,
            fromSync: fromSync,
          );
          pending.completeCategory(id);
          categoryChanged++;
          _logger.info(.categoryDownload, payload: {'categoryId': id});
        } else if (key.startsWith(SyncKeys.tagPrefix)) {
          final id = key.substring(SyncKeys.tagPrefix.length);
          final remoteMs = entry.value.timeMs;
          bool upToDate(Tag? local) =>
              local != null &&
              !(restoring && local.deleted) &&
              local.lastModified.millisecondsSinceEpoch >= remoteMs;
          if (upToDate(localTags[id])) {
            skipped++;
            _logger.info(.tagSkip, reason: .upToDate, payload: {'tagId': id});
            return;
          }
          final bytes = await backend.readObject(SyncKeys.tagObjectPath(id));
          if (bytes == null && (await _cipher()).encrypted) {
            _reject(SyncKeys.tagObjectPath(id));
            throw SyncException(l10n.sync.errDecryptFailed);
          }
          if (bytes == null) {
            failed++;
            _logger.error(
              .tagDownload,
              reason: .remoteMissing,
              payload: {'tagId': id},
            );
            return;
          }
          final decoded = await _decode(SyncKeys.tagObjectPath(id), bytes);
          final tag = Tag.fromJson(decoded as Map<String, dynamic>);
          if (tag.id != id ||
              !restoring &&
                  tag.lastModified.millisecondsSinceEpoch < remoteMs) {
            _reject(SyncKeys.tagObjectPath(id));
            failed++;
            _logger.error(
              .tagDownload,
              payload: {'tagId': id, 'objectId': tag.id},
            );
            return;
          }
          final local = await _tagStore.getTagById(id);
          if (upToDate(local) || (restoring && tag.deleted && local != null)) {
            skipped++;
            _logger.info(
              .tagSkip,
              reason: upToDate(local) ? .upToDate : .localExists,
              payload: {'tagId': id},
            );
            return;
          }
          await _tagStore.insertATag(
            restoring && (local == null || local.deleted) && !tag.deleted
                ? tag.copyWith(lastModified: DateTime.timestamp())
                : tag,
            fromSync: fromSync,
          );
          tagChanged++;
          _logger.info(.tagDownload, payload: {'tagId': id});
        } else if (key.startsWith(SyncKeys.placePrefix)) {
          final id = key.substring(SyncKeys.placePrefix.length);
          if (isTombstone) {
            if (restoring) return;
            final tombstoneMs = entry.value.timeMs;
            Place? local = localPlaces[id];
            if (local != null) {
              local = await placeRepo.getPlaceById(id);
            }
            if (local != null &&
                local.lastModified.millisecondsSinceEpoch > tombstoneMs) {
              _logger.info(
                .placeSkip,
                reason: .localNewer,
                payload: {'placeId': id},
              );
              return;
            }
            if (local != null) {
              tombstones.add(
                await placeRepo.tombstonePlace(id, fromSync: fromSync),
              );
              placeChanged++;
              _logger.info(.placeTombstonePull, payload: {'placeId': id});
            }
            if (trackingId != null) tombstones.markPushed(key, trackingId);
            return;
          }
          final remoteMs = entry.value.timeMs;
          final localMs =
              localPlaces[id]?.lastModified.millisecondsSinceEpoch ??
              (restoring ? null : tombstones[key]?.timeMs);
          if (localMs != null && remoteMs <= localMs) {
            skipped++;
            _logger.info(
              .placeSkip,
              reason: .upToDate,
              payload: {'placeId': id},
            );
            return;
          }
          final bytes = await backend.readObject(SyncKeys.placeObjectPath(id));
          if (bytes == null && (await _cipher()).encrypted) {
            _reject(SyncKeys.placeObjectPath(id));
            throw SyncException(l10n.sync.errDecryptFailed);
          }
          if (bytes == null) {
            if ((await _cipher()).encrypted) {
              throw SyncException(l10n.sync.errDecryptFailed);
            }
            return;
          }
          final decoded = await _decode(SyncKeys.placeObjectPath(id), bytes);
          if (decoded is! Map<String, dynamic>) {
            throw SyncException(l10n.sync.errDecryptFailed);
          }
          final freshLocal = await placeRepo.getPlaceById(id);
          final freshMs =
              freshLocal?.lastModified.millisecondsSinceEpoch ??
              (restoring
                  ? null
                  : (await _tombstoneStore.getByKey(key))?.timeMs);
          if (freshMs != null && remoteMs <= freshMs) {
            _logger.info(
              .placeSkip,
              reason: .upToDate,
              payload: {'placeId': id},
            );
            return;
          }
          final place = Place.fromJson(decoded);
          if (place.id != id ||
              !restoring &&
                  place.lastModified.millisecondsSinceEpoch < remoteMs) {
            _reject(SyncKeys.placeObjectPath(id));
            failed++;
            _logger.error(
              .placeDownload,
              payload: {'key': key, 'objectId': place.id},
            );
            return;
          }
          await placeRepo.insertAPlace(
            restoring && freshLocal == null
                ? place.copyWith(lastModified: DateTime.timestamp())
                : place,
            fromSync: fromSync,
          );
          tombstones.remove(key);
          placeChanged++;
          _logger.info(
            .placeDownload,
            payload: {'placeId': id, 'placeName': place.name},
          );
        }
      } catch (e) {
        failed++;
        _logger.error(
          switch (key) {
            final k when k.startsWith(SyncKeys.diaryPrefix) => .diaryDownload,
            final k when k.startsWith(SyncKeys.categoryPrefix) =>
              .categoryDownload,
            final k when k.startsWith(SyncKeys.tagPrefix) => .tagDownload,
            final k when k.startsWith(SyncKeys.placePrefix) => .placeDownload,
            _ => .error,
          },
          payload: {'key': key, 'detail': e.toString()},
        );
      }
    }

    final entries = manifest.entries.entries.toList();
    bool catalog(MapEntry<String, ManifestEntry> entry) =>
        entry.key.startsWith(SyncKeys.placePrefix) ||
        entry.key.startsWith(SyncKeys.tagPrefix);
    try {
      await runPooled(
        entries.where(catalog).toList(),
        concurrency,
        pullOneEntry,
      );
      await runPooled(
        entries.where((entry) => !catalog(entry)).toList(),
        concurrency,
        pullOneEntry,
      );
    } finally {
      pending.clear();
    }

    await tombstones.flush(_tombstoneStore);

    sw.stop();
    final stopped = _cancellation.isRequested;
    _logger.info(
      .syncEnd,
      reason: stopped ? .stopped : null,
      payload: {
        ..._backendPayload(),
        'direction': 'pull',
        'diaryCount': diaryChanged,
        'categoryCount': categoryChanged,
        'tagCount': tagChanged,
        'placeCount': placeChanged,
        'mediaCount': _mediaDownloaded,
        'failed': failed,
        'mediaFailed': _mediaFailed,
        'deferredEditing': deferredEditing,
        'deferredOpen': deferredOpen,
        'cancelled': stopped,
        'elapsedMs': sw.elapsedMilliseconds,
      },
    );
    final totalFailed = failed + _mediaFailed;
    final warnings = [
      if (failed > 0) l10n.sync.warnFailedSkipped(count: failed),
      if (_mediaFailed > 0) l10n.sync.warnMediaFailed(count: _mediaFailed),
      if (stopped) l10n.sync.warnStopped,
    ].join('\n');
    return SyncReport(
      pulled: SyncCounts(
        diaries: diaryChanged,
        categories: categoryChanged,
        tags: tagChanged,
        places: placeChanged,
        mediaFiles: _mediaDownloaded,
      ),
      elapsed: sw.elapsed,
      warning: warnings.isEmpty ? null : warnings,
      destination: backend.persistentBackendId,
      rejected: _rejected,
      failed: totalFailed,
      deferredEditing: deferredEditing,
      deferredOpen: deferredOpen,
      cancelled: stopped,
      skipped: skipped,
    );
  }

  static void _adoptLegacyDocument(Map<String, dynamic> decoded) {
    final type = decoded['type'] as String;
    final raw = decoded['content'] as String;
    if (type == 'tiptap' && TiptapContent.rawVersion(raw) >= 3) return;
    final converted = convertLegacyContentToTiptap(
      type: type,
      content: raw,
      contentText: decoded['contentText'] as String,
      images: List<String>.from(decoded['imageName'] as List),
      audios: List<String>.from(decoded['audioName'] as List),
      videos: List<String>.from(decoded['videoName'] as List),
      files: List<String>.from(decoded['fileName'] as List? ?? const []),
    );
    final content = TiptapContent.embedLegacyTitle(
      converted,
      decoded['title'] as String? ?? '',
      force: true,
    );
    final doc = TiptapContent.parse(content);
    decoded.addAll({
      'type': 'tiptap',
      'content': content,
      'contentText': doc.plainText,
      'imageName': doc.media.images,
      'audioName': doc.media.audios,
      'videoName': doc.media.videos,
      'fileName': doc.media.files,
    });
  }

  Future<void> _adoptLegacyAudioNames(
    Map<String, dynamic> decoded,
    SyncManifest manifest,
    Map<String, Future<String?>> cache,
  ) async {
    final content = decoded['content'];
    if (decoded['type'] != 'tiptap' || content is! String) return;
    final parsed = TiptapContent.parse(content);
    if (!parsed.isDoc || TiptapContent.rawVersion(content) >= 2) return;
    final named = parsed.mediaNames.keys.toSet();
    final names = <String, String>{};
    for (final src in parsed.media.audios) {
      if (named.contains(src)) continue;
      final entry = manifest.entries[SyncKeys.mediaInfo(src)];
      if (entry == null || entry.deleted) continue;
      final name = await (cache[src] ??= _readLegacyAudioName(src));
      if (name != null) names[src] = name;
    }
    if (names.isEmpty) return;
    decoded['content'] = TiptapContent.mapMediaNames(
      content,
      (type, src, name) =>
          type == 'audio' && (name == null || name.trim().isEmpty)
          ? names[src] ?? name
          : name,
    );
  }

  Future<String?> _readLegacyAudioName(String src) async {
    final path = SyncKeys.mediaInfoObjectPath(src);
    final bytes = await backend.readObject(path);
    if (bytes == null) {
      if (!(await _cipher()).encrypted) return null;
      _reject(path);
      throw SyncException(l10n.sync.errDecryptFailed);
    }
    final info = await _decode(path, bytes);
    final name = info is Map ? info['name'] : null;
    final trimmed = name is String ? name.trim() : '';
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _adoptLegacyPosition(Map<String, dynamic> decoded) async {
    if (decoded['placeId'] is String) return;
    final position = decoded['position'];
    if (position is! Map) return;
    final lat = position['latitude'];
    final lon = position['longitude'];
    if (lat is! num || lon is! num) return;
    var name = (position['name'] is String ? position['name'] as String : '')
        .trim();
    if (name.isEmpty) {
      name = Place.coordinateName(lat.toDouble(), lon.toDouble());
    }
    var place =
        await _placeStore.getPlaceById(Place.idForName(name)) ??
        await _placeStore.getPlaceByName(name);
    if (place == null) {
      place = Place.forName(
        name,
        latitude: lat.toDouble(),
        longitude: lon.toDouble(),
      );
      await _placeStore.insertAPlace(place, fromSync: true);
    }
    decoded['placeId'] = place.id;
  }

  Future<void> _pullDiaryMedia(Diary diary, Set<String> confirmedMedia) async {
    final entries = collectDiaryMediaEntries(diary);
    await Future.wait(
      entries.map(
        (e) => _downloadMediaIfNeeded(
          e.$1,
          e.$2,
          confirmedMedia.contains(SyncKeys.mediaRef(e.$1, e.$2)),
        ),
      ),
      eagerError: false,
    );
  }

  final _downloads = <String, Future<void>>{};
  Future<void> _downloadMediaIfNeeded(
    String type,
    String filename,
    bool confirmed,
  ) async {
    if (await _mediaFiles.exists(type, filename)) return;
    final path = SyncKeys.mediaObjectPath(type, filename);
    await (_downloads[path] ??= _mediaGate
        .withResource(() => _downloadMediaNow(type, filename, confirmed))
        .whenComplete(() {
          _downloads.remove(path);
        }));
  }

  Future<void> _downloadMediaNow(
    String type,
    String filename,
    bool confirmed,
  ) async {
    try {
      if (await _mediaFiles.exists(type, filename)) {
        _logger.info(
          .mediaSkip,
          reason: .localExists,
          payload: {'type': type, 'filename': filename},
        );
        return;
      }

      final remotePath = SyncKeys.mediaObjectPath(type, filename);
      final localPath = _mediaFiles.realPath(type, filename);
      // Only attachments may legitimately be empty; an empty image, audio or
      // video is a failed upload and must stay retryable.
      final allowEmpty = type == MediaType.file.value;
      final int bytes;
      if (localPath != null && backend.supportsFileObjects) {
        final size = await _downloadMediaByFile(
          remotePath,
          localPath,
          allowEmpty: allowEmpty,
        );
        if (size == null) {
          if (confirmed) {
            throw SyncException(l10n.sync.errDecryptFailed);
          }
          _logger.warn(
            .mediaSkip,
            reason: .remoteMissing,
            payload: {'type': type, 'filename': filename},
          );
          return;
        }
        bytes = size;
      } else {
        final encrypted = await backend.readObject(remotePath);
        if (encrypted == null || encrypted.isEmpty && !allowEmpty) {
          if (confirmed) {
            throw SyncException(l10n.sync.errDecryptFailed);
          }
          _logger.warn(
            .mediaSkip,
            reason: .remoteMissing,
            payload: {'type': type, 'filename': filename},
          );
          return;
        }
        final plain = await (await _cipher()).decryptBytes(
          remotePath,
          encrypted,
        );
        if (plain.isEmpty && !allowEmpty) {
          throw SyncException(l10n.sync.errDecryptFailed);
        }
        await _mediaFiles.write(type, filename, plain);
        bytes = plain.length;
      }
      _logger.info(
        .mediaDownload,
        payload: {'type': type, 'filename': filename, 'bytes': bytes},
      );
      _mediaDownloaded++;
      if (type == MediaType.image.value && localPath != null) {
        unawaited(FastImageDerivatives.warm(localPath));
      }
    } catch (e) {
      if (e is CryptoError && e.kind != CryptoErrorKind.io ||
          e is SyncException && e.message == l10n.sync.errDecryptFailed) {
        _reject(SyncKeys.mediaObjectPath(type, filename));
      }
      _mediaFailed++;
      _logger.error(
        .mediaDownload,
        payload: {'type': type, 'filename': filename, 'detail': e.toString()},
      );
    }
  }

  Future<int?> _downloadMediaByFile(
    String remotePath,
    String localPath, {
    required bool allowEmpty,
  }) async {
    final temp = await _mediaTempFile('dec');
    try {
      if (!await backend.readObjectToFile(remotePath, temp.path)) return null;
      if (!allowEmpty && await temp.length() == 0) return null;

      await File(localPath).parent.create(recursive: true);
      final part = File('$localPath.${uuidV7()}.part');
      try {
        await (await _cipher()).decryptFileTo(remotePath, temp.path, part.path);
        if (!allowEmpty && await part.length() == 0) {
          throw SyncException(l10n.sync.errDecryptFailed);
        }
        await part.rename(localPath);
      } catch (_) {
        try {
          await part.delete();
        } catch (_) {}
        rethrow;
      }
      return await File(localPath).length();
    } finally {
      try {
        await temp.delete();
      } catch (_) {}
    }
  }

  Future<void> _deleteLocalMedia(Diary diary) async {
    final entries = collectDiaryMediaEntries(diary);
    await Future.wait(
      entries.map((e) async {
        try {
          await _mediaFiles.delete(e.$1, e.$2);
          _logger.info(.mediaDelete, payload: {'type': e.$1, 'filename': e.$2});
        } catch (_) {}
      }),
      eagerError: false,
    );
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

class TombstoneBatch {
  final Map<String, SyncTombstone> _rows;
  final Set<String> _dirty = {};
  final _removed = <String, SyncTombstone>{};

  TombstoneBatch(List<SyncTombstone> all)
    : _rows = {for (final t in all) t.key: t};

  SyncTombstone? operator [](String key) => _rows[key];

  List<SyncTombstone> snapshot() => _rows.values.toList();

  void add(SyncTombstone row) {
    _rows[row.key] = row;
    _removed.remove(row.key);
  }

  void markPushed(String key, String backendId) {
    final row = _rows[key];
    if (row == null || row.pushedBackends.contains(backendId)) return;
    _rows[key] = SyncTombstone(
      key: row.key,
      timeMs: row.timeMs,
      pushedBackends: [...row.pushedBackends, backendId],
    );
    _dirty.add(key);
  }

  void remove(String key) {
    if (_rows.remove(key) case final row?) {
      _dirty.remove(key);
      _removed[key] = row;
    }
  }

  Future<void> flush(SyncTombstoneStore store) async {
    if (_dirty.isNotEmpty) {
      await store.putAll([for (final key in _dirty) _rows[key]!]);
    }
    if (_removed.isNotEmpty) {
      await store.deleteAcknowledged(_removed.values.toList());
    }
    _dirty.clear();
    _removed.clear();
  }
}

Future<void> runPooled<T>(
  List<T> items,
  int concurrency,
  Future<void> Function(T) task,
) async {
  if (items.isEmpty) return;
  final pool = Pool(concurrency);
  try {
    await Future.wait(items.map((item) => pool.withResource(() => task(item))));
  } finally {
    await pool.close();
  }
}
