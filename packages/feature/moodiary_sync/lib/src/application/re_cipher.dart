import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fast_crypto/fast_crypto.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/src/data/codec.dart';
import 'package:moodiary_sync/src/data/incremental_engine.dart';
import 'package:moodiary_sync/src/data/model/manifest.dart';
import 'package:moodiary_sync/src/data/remote_lease.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_logger.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:path/path.dart' as p;

import '../data/archive_apply.dart';
import '../data/cloud_state.dart';
import '../data/impl/local_archive.dart';
import '../data/remote_keyfile.dart';
import '../data/sync_cancellation_token.dart';
import '../data/sync_key_manager.dart';
import '../data/sync_keyfile.dart';
import '../data/sync_stores.dart';
import 'sync_operation_guard.dart';

class ReCipherReport {
  final int diaryCount;
  final int categoryCount;
  final int tagCount;
  final int placeCount;
  final int mediaCount;
  final int failed;
  final bool cleanupIncomplete;
  final Duration elapsed;

  const ReCipherReport({
    required this.diaryCount,
    required this.categoryCount,
    this.tagCount = 0,
    this.placeCount = 0,
    required this.mediaCount,
    required this.failed,
    required this.elapsed,
    this.cleanupIncomplete = false,
  });

  @override
  String toString() {
    final base = l10n.sync.reCipherSummary(
      diary: diaryCount,
      category: categoryCount,
      tag: tagCount,
      media: mediaCount,
      ms: elapsed.inMilliseconds,
    );
    return failed == 0
        ? base
        : l10n.sync.reCipherFailedSuffix(base: base, failed: failed);
  }
}

typedef ReCipherProgress = void Function(int done, int total, String label);

class CloudConversion {
  final RemoteObjectStore backend;
  final SyncLogger _logger;

  final cancellation = SyncCancellationToken();
  void _check() {
    RemoteLease.check();
    if (cancellation.isRequested) throw SyncException(l10n.sync.warnStopped);
  }

  static int _seq = 0;

  CloudConversion(this.backend, this._logger, {this.stores, this.mediaFiles});

  final ArchiveStores? stores;
  final SyncMediaFiles? mediaFiles;
  late final SyncMediaFiles _mediaFiles = mediaFiles ?? DiskSyncMediaFiles();

  void _recovered(String path) {
    _logger.warn(.reCipher, payload: {'path': path, 'recovered': true});
  }

  static bool _damaged(Object error) => switch (error) {
    CryptoError(:final kind) => kind == .invalidFrame || kind == .authFailed,
    // V1 uses the same exception type for AES and filesystem errors.
    FastCryptoException(:final message) =>
      message == '数据长度过短' || message == '解密失败',
    FormatException() => true,
    _ => false,
  };

  Map<String, Object?> _backendPayload() => {
    'backend': backend.displayName,
    'backendId': backend.persistentBackendId ?? 'transient',
  };

  Future<ReCipherReport?> run(
    SyncOperation operation, {
    required SyncCipher from,
    required SyncCipher to,
    SyncKeyfile? candidate,
    CloudState? expected,
    Set<String> configured = const {},
    ReCipherProgress? onProgress,
  }) {
    operation.checkActive();
    return IncrementalSyncEngine.runExclusive(
      () => RemoteLease.protect(backend, () async {
        try {
          return await _run(
            from: from,
            to: to,
            candidate: candidate,
            expected: expected,
            configured: configured,
            onProgress: onProgress,
          );
        } catch (error) {
          _logger.error(
            .syncEnd,
            reason: .aborted,
            payload: {
              ..._backendPayload(),
              'direction': 're-cipher',
              'error': error.toString(),
            },
          );
          rethrow;
        }
      }, logger: _logger),
    );
  }

  Future<ReCipherReport?> _run({
    required SyncCipher from,
    required SyncCipher to,
    SyncKeyfile? candidate,
    CloudState? expected,
    Set<String> configured = const {},
    ReCipherProgress? onProgress,
  }) async {
    if (!from.encrypted && !to.encrypted) return null;

    final sw = Stopwatch()..start();
    _logger.info(
      .syncStart,
      payload: {
        ..._backendPayload(),
        'direction': 're-cipher',
        'fromEncrypted': from.encrypted,
        'toEncrypted': to.encrypted,
      },
    );

    final cipher = to.encrypted ? to : from;
    final dek = cipher.aesKey!;
    final keyId = await SyncKeyManager.keyId(dek);
    final id = backend.persistentBackendId;
    CloudState state;
    SyncManifest manifest;
    Uint8List baseline;
    final used = <String>{};
    final optionalMissing = <String>{};
    var cleanupIncomplete = false;
    String? operationId;
    while (true) {
      _check();
      // A new enable candidate is still private. Compare the observation
      // against the installed key before using the candidate for conversion.
      final initial = operationId == null ? expected : null;
      state = await CloudStateClassifier.read(
        backend,
        cipher: initial == null ? cipher : null,
      );
      initial?.requireUnchanged(state);
      final kind = to.encrypted
          ? switch (state.kind) {
              CloudKind.legacy || CloudKind.upgrade => CloudKind.upgrade,
              CloudKind.plain ||
              CloudKind.downgrade ||
              CloudKind.ambiguous ||
              CloudKind.enable ||
              CloudKind.empty => CloudKind.enable,
              _ => throw SyncException(state.message),
            }
          : switch (state.kind) {
              CloudKind.encrypted ||
              CloudKind.ambiguous ||
              CloudKind.disable ||
              CloudKind.empty => CloudKind.disable,
              _ => throw SyncException(state.message),
            };
      manifest = state.manifest?.copyForUpdate() ?? SyncManifest.empty();
      final op = operationId ??= state.opId ?? uuidV7();
      if (state.opId != null && state.opId != op) {
        throw SyncException(l10n.sync.errManifestRace);
      }
      if (to.encrypted) {
        final envelope = state.envelope;
        if (envelope?.keyId != keyId ||
            candidate != null && kind == CloudKind.upgrade) {
          if (kind == CloudKind.enable && envelope?.keyId != null) {
            throw SyncKeyConflictException(l10n.sync.errKeyConflict);
          }
          final upgraded =
              candidate ?? SyncKeyManager.localEnvelope(keyId, legacy: state);
          if (upgraded == null || upgraded.keyId != keyId) {
            throw SyncException(l10n.sync.errKeyfileNoLocalCache);
          }
          if (!listEquals(
            await backend.readObject(SyncKeys.manifestPath),
            state.baseline,
          )) {
            continue;
          }
          _check();
          if (state.keys == null) {
            if (!await claimRemoteKeyfile(backend, upgraded)) {
              throw SyncKeyConflictException(l10n.sync.errKeyConflict);
            }
          } else {
            await replaceKeys(backend, state.keys, upgraded.toBytes());
          }
          if (candidate != null && kind == CloudKind.enable) {
            await SyncKeyManager.installKey(
              dek: dek,
              keyfile: upgraded,
              backendId: id,
              configured: configured,
            );
          } else {
            SyncKeyManager.cacheKeyfile(upgraded);
          }
          if (id != null) SyncKeyManager.clearPendingUpload(id);
        }
      }
      if (state.opId != null) {
        baseline = state.baseline!;
        break;
      }
      final sealed = await cipher.encode(CloudStateClassifier.statePath, {
        'kind': kind.name,
        'opId': op,
        'inner': manifest.toJson()['entries'],
        if (manifest.extra.isNotEmpty) 'extra': manifest.extra,
      });
      baseline = utf8.encode(
        jsonEncode({
          'version': 5,
          'state': {'kind': kind.name, 'opId': op},
          'sealed': base64Encode(sealed),
        }),
      );
      if (!listEquals(
        await backend.readObject(SyncKeys.manifestPath),
        state.baseline,
      )) {
        continue;
      }
      _check();
      await backend.writeObject(SyncKeys.manifestPath, baseline);
      if (!listEquals(
        await backend.readObject(SyncKeys.manifestPath),
        baseline,
      )) {
        continue;
      }
      break;
    }
    _check();
    final diaryIds = <String>[];
    final categoryIds = <String>[];
    final tagIds = <String>[];
    final placeIds = <String>[];
    final mediaInfoIds = <String>[];
    for (final entry in manifest.entries.entries) {
      if (entry.value.deleted) continue;
      if (entry.key.startsWith(SyncKeys.diaryPrefix)) {
        diaryIds.add(entry.key.substring(SyncKeys.diaryPrefix.length));
      } else if (entry.key.startsWith(SyncKeys.categoryPrefix)) {
        categoryIds.add(entry.key.substring(SyncKeys.categoryPrefix.length));
      } else if (entry.key.startsWith(SyncKeys.tagPrefix)) {
        tagIds.add(entry.key.substring(SyncKeys.tagPrefix.length));
      } else if (entry.key.startsWith(SyncKeys.placePrefix)) {
        placeIds.add(entry.key.substring(SyncKeys.placePrefix.length));
      } else if (entry.key.startsWith(SyncKeys.mediaInfoPrefix)) {
        mediaInfoIds.add(entry.key.substring(SyncKeys.mediaInfoPrefix.length));
      }
    }
    final confirmedMedia = manifest.referencedMedia();
    final mediaRefs = {...confirmedMedia};

    int mediaCount = 0;
    int failed = 0;

    int done = 0;
    int total =
        diaryIds.length +
        categoryIds.length +
        tagIds.length +
        placeIds.length +
        mediaInfoIds.length;
    void emitProgress(String label) => onProgress?.call(done, total, label);
    emitProgress(l10n.sync.stepPrepare);

    bool skipAmbiguous(String path) {
      if (!ambiguousObjectPath(path)) return false;
      cleanupIncomplete = true;
      _logger.warn(
        .reCipher,
        payload: {'path': path, 'detail': l10n.sync.cloudCleanup},
      );
      return true;
    }

    Future<bool?> reEncodeJson(
      String path, {
      Future<JsonMap?> Function()? recover,
      void Function(JsonMap decoded)? onDecoded,
    }) async {
      _check();
      used.add(path);
      if (skipAmbiguous(path)) return null;
      final bytes = await backend.readObject(path);
      if (bytes == null) return false;
      final Uint8List plain;
      final JsonMap decoded;
      try {
        plain = await CloudStateClassifier.source(cipher, path, bytes);
        final json = jsonDecode(utf8.decode(plain));
        if (json is! JsonMap) {
          throw const FormatException('Expected JSON object');
        }
        decoded = json;
      } catch (error) {
        if (!_damaged(error)) rethrow;
        final local = await recover?.call();
        if (local == null) rethrow;
        onDecoded?.call(local);
        final encoded = await to.encode(path, local);
        _check();
        await backend.writeObject(path, encoded);
        _recovered(path);
        return true;
      }
      onDecoded?.call(decoded);
      if (to.encrypted
          ? SyncCipher.isV2(bytes)
          : !SyncCipher.isCipherText(bytes)) {
        return null;
      }
      final encoded = await to.encryptBytes(path, plain);
      _check();
      await backend.writeObject(path, encoded);
      return true;
    }

    Future<int> reEncodeObjects(
      Iterable<String> ids,
      String Function(String) objectPath,
      String idKey,
      String Function(String) label, {
      Future<JsonMap?> Function(String id)? recover,
      void Function(JsonMap decoded)? onDecoded,
    }) async {
      var converted = 0;
      for (final id in ids) {
        _check();
        try {
          final ok = await reEncodeJson(
            objectPath(id),
            recover: recover == null ? null : () => recover(id),
            onDecoded: onDecoded,
          );
          if (ok == true) {
            converted++;
          } else if (ok == false) {
            failed++;
          }
        } catch (e) {
          failed++;
          _logger.error(
            .reCipher,
            payload: {idKey: id, 'detail': e.toString()},
          );
        }
        done++;
        emitProgress(label(id));
      }
      return converted;
    }

    bool matches(String key, DateTime modified) =>
        manifest.entries[key]?.timeMs == modified.millisecondsSinceEpoch;

    final diaryCount = await reEncodeObjects(
      diaryIds,
      SyncKeys.diaryObjectPath,
      'diaryId',
      (id) => l10n.sync.stepDiary(id: id),
      onDecoded: (json) => _collectMediaRefs(json, mediaRefs),
      recover: (id) async {
        final diary = await stores?.diaries.getDiaryByBusinessId(id);
        return diary != null && matches(SyncKeys.diary(id), diary.lastModified)
            ? diary.toJson()
            : null;
      },
    );
    final categoryCount = await reEncodeObjects(
      categoryIds,
      SyncKeys.categoryObjectPath,
      'categoryId',
      (id) => l10n.sync.stepCategory(id: id),
      recover: (id) async {
        final category = await stores?.categories.getCategoryById(id);
        return category != null &&
                matches(SyncKeys.category(id), category.lastModified)
            ? category.toJson()
            : null;
      },
    );
    final tagCount = await reEncodeObjects(
      tagIds,
      SyncKeys.tagObjectPath,
      'tagId',
      (id) => l10n.sync.stepTag(id: id),
      recover: (id) async {
        final tag = await stores?.tags.getTagById(id);
        return tag != null && matches(SyncKeys.tag(id), tag.lastModified)
            ? tag.toJson()
            : null;
      },
    );
    final placeCount = await reEncodeObjects(
      placeIds,
      SyncKeys.placeObjectPath,
      'placeId',
      (id) => l10n.sync.stepPlace(id: id),
      recover: (id) async {
        final place = await stores?.places.getPlaceById(id);
        return place != null && matches(SyncKeys.place(id), place.lastModified)
            ? place.toJson()
            : null;
      },
    );
    await reEncodeObjects(
      mediaInfoIds,
      SyncKeys.mediaInfoObjectPath,
      'mediaFileName',
      (id) => l10n.sync.stepMediaInfo(id: id),
    );

    total += mediaRefs.length;
    await runPooled(
      mediaRefs.toList(),
      IncrementalSyncEngine.resolveConcurrency(),
      (ref) async {
        _check();
        try {
          final path = SyncKeys.mediaObjectPathFromRef(ref);
          _check();
          used.add(path);
          if (skipAmbiguous(path)) {
            done++;
            emitProgress(l10n.sync.stepMedia(ref: ref));
            return;
          }
          final rewritten = backend.supportsFileObjects
              ? await _reEncryptMediaByFile(ref, cipher, to)
              : await _reEncryptMediaByBytes(ref, cipher, to);
          if (rewritten == null) {
            if (confirmedMedia.contains(ref)) {
              throw SyncException(l10n.sync.errDecryptFailed);
            }
            optionalMissing.add(path);
          } else if (rewritten) {
            mediaCount++;
          }
        } catch (e) {
          failed++;
          _logger.error(
            .reCipher,
            payload: {'ref': ref, 'detail': e.toString()},
          );
        }
        done++;
        emitProgress(l10n.sync.stepMedia(ref: ref));
      },
    );

    emitProgress(l10n.sync.stepManifest);
    _check();
    if (failed == 0) {
      if (to.encrypted && backend is IRemoteSyncBackend) {
        try {
          final all = (await (backend as IRemoteSyncBackend).listObjects())
              .toSet();
          final live = manifest.entries.values
              .where((entry) => !entry.deleted)
              .length;
          final orphans = all.difference(used).where(deletableAppObject);
          if (!all.containsAll({
                ...used.difference(optionalMissing),
                SyncKeys.keysPath,
                SyncKeys.manifestPath,
              }) ||
              optionalMissing.any(all.contains) ||
              diaryIds.length +
                      categoryIds.length +
                      tagIds.length +
                      placeIds.length +
                      mediaInfoIds.length !=
                  live ||
              live == 0 && orphans.isNotEmpty) {
            throw SyncException(l10n.sync.cloudCleanup);
          }
          if (!listEquals(
            await backend.readObject(SyncKeys.manifestPath),
            baseline,
          )) {
            throw SyncException(l10n.sync.errManifestRace);
          }
          for (final path in orphans) {
            _check();
            await backend.deleteObject(path);
          }
        } catch (e) {
          cleanupIncomplete = true;
          _logger.warn(.reCipher, payload: {'detail': e.toString()});
        }
      }
      _check();
      final committed = await _commitManifest(manifest, baseline, to);
      if (!to.encrypted) {
        if (!listEquals(
          await backend.readObject(SyncKeys.manifestPath),
          committed,
        )) {
          throw SyncException(l10n.sync.errManifestRace);
        }
        _check();
        await replaceKeys(backend, state.keys, SyncKeyfile.sentinel);
        await SyncKeyManager.clearDek();
      }
    }

    sw.stop();
    _logger.info(
      .syncEnd,
      payload: {
        ..._backendPayload(),
        'direction': 're-cipher',
        'diaryCount': diaryCount,
        'categoryCount': categoryCount,
        'tagCount': tagCount,
        'placeCount': placeCount,
        'mediaCount': mediaCount,
        'failed': failed,
        'elapsedMs': sw.elapsedMilliseconds,
      },
    );

    return ReCipherReport(
      diaryCount: diaryCount,
      categoryCount: categoryCount,
      tagCount: tagCount,
      placeCount: placeCount,
      mediaCount: mediaCount,
      failed: failed,
      elapsed: sw.elapsed,
      cleanupIncomplete: cleanupIncomplete,
    );
  }

  Future<Uint8List> _commitManifest(
    SyncManifest manifest,
    Uint8List baseline,
    SyncCipher cipher,
  ) async {
    final token =
        'recipher:${MoodiaryKVs.syncDeviceId.get() ?? ''}:'
        '${DateTime.now().microsecondsSinceEpoch}:${_seq++}';
    final updated = manifest.withWriteToken(token);
    final newMfBytes = await cipher.encode(
      SyncKeys.manifestPath,
      updated.toJson(),
    );
    if (!listEquals(
      await backend.readObject(SyncKeys.manifestPath),
      baseline,
    )) {
      throw SyncException(l10n.sync.errManifestRace, kind: .manifestRace);
    }
    _check();
    await backend.writeObject(SyncKeys.manifestPath, newMfBytes);
    final verifyBytes = await backend.readObject(SyncKeys.manifestPath);
    final verifyDecoded = verifyBytes == null
        ? null
        : await cipher.decode(SyncKeys.manifestPath, verifyBytes);
    final verifyToken = verifyDecoded is Map<String, dynamic>
        ? SyncManifest.fromJson(verifyDecoded).writeToken
        : null;
    if (verifyToken != token) {
      throw SyncException(l10n.sync.errManifestRace, kind: .manifestRace);
    }
    return newMfBytes;
  }

  // Only the one-shot V1 decryption stage needs exclusive access for large inputs.
  final _decoders = <Future<void>>{};
  Future<void>? _largeDecoder;
  Future<void> _decryptLegacy(File src, File output, SyncCipher cipher) async {
    final large = await src.length() > 32 * 1024 * 1024;
    final done = Completer<void>();
    final previous = large ? Future.wait(_decoders.toList()) : _largeDecoder;
    if (large) _largeDecoder = done.future;
    _decoders.add(done.future);
    try {
      if (previous != null) await previous;
      _check();
      await Aes.decryptFile(
        key: cipher.aesKey!,
        inPath: src.path,
        outPath: output.path,
        skipPrefix: SyncCipher.magic.length,
      );
    } finally {
      done.complete();
      _decoders.remove(done.future);
      if (_largeDecoder == done.future) _largeDecoder = null;
    }
  }

  Future<bool> _recoverMedia(
    String ref,
    SyncCipher to, {
    File? out,
    int? plainLength,
  }) async {
    final path = SyncKeys.mediaObjectPathFromRef(ref);
    final parts = ref.split('/');
    if (parts.length != 2 ||
        !MediaType.values.any((type) => type.value == parts.first) ||
        parts.last.isEmpty ||
        parts.last == '.' ||
        parts.last == '..' ||
        !await _mediaFiles.exists(parts.first, parts.last)) {
      if (plainLength != null) return false;
      throw SyncException(l10n.sync.errDecryptFailed);
    }
    final [type, name] = parts;
    final local = _mediaFiles.realPath(type, name);
    if (plainLength != null &&
        local != null &&
        await File(local).length() == plainLength) {
      return false;
    }
    if (local != null && out != null) {
      if (to.encrypted) await to.encryptFileTo(path, local, out.path);
      _check();
      await backend.writeObjectFile(path, to.encrypted ? out.path : local);
    } else {
      final bytes = await _mediaFiles.read(type, name);
      if (bytes.length == plainLength) return false;
      final encoded = await to.encryptBytes(path, bytes);
      _check();
      await backend.writeObject(path, encoded);
    }
    _recovered(path);
    return true;
  }

  Future<bool?> _reEncryptMediaByFile(
    String ref,
    SyncCipher cipher,
    SyncCipher to,
  ) async {
    final path = SyncKeys.mediaObjectPathFromRef(ref);
    final src = await _tempFile('rc-src');
    final plain = await _tempFile('rc-plain');
    final out = await _tempFile('rc-out');
    try {
      if (!await backend.readObjectToFile(path, src.path)) return null;
      final head = await SyncCipher.head(src.path);
      if (SyncCipher.isCipherText(head)) {
        try {
          if (SyncCipher.isV1(head)) {
            await _decryptLegacy(src, plain, cipher);
          } else {
            await cipher.decryptFileTo(path, src.path, plain.path);
            if (to.encrypted) return false;
          }
        } catch (error) {
          if (!_damaged(error)) rethrow;
          return await _recoverMedia(ref, to, out: out);
        }
      } else {
        if (!to.encrypted) {
          return await _recoverMedia(
            ref,
            to,
            out: out,
            plainLength: await src.length(),
          );
        }
        await src.rename(plain.path);
      }
      if (await src.exists()) await src.delete();
      if (to.encrypted) {
        await to.encryptFileTo(path, plain.path, out.path);
        await plain.delete();
      }
      _check();
      await backend.writeObjectFile(path, to.encrypted ? out.path : plain.path);
      return true;
    } finally {
      for (final f in [src, plain, out]) {
        try {
          await f.delete();
        } catch (_) {}
      }
    }
  }

  Future<bool?> _reEncryptMediaByBytes(
    String ref,
    SyncCipher cipher,
    SyncCipher to,
  ) async {
    final path = SyncKeys.mediaObjectPathFromRef(ref);
    final bytes = await backend.readObject(path);
    if (bytes == null) return null;
    if (!to.encrypted && !SyncCipher.isCipherText(bytes)) {
      return _recoverMedia(ref, to, plainLength: bytes.length);
    }
    final Uint8List plain;
    try {
      plain = await CloudStateClassifier.source(cipher, path, bytes);
    } catch (error) {
      if (!_damaged(error)) rethrow;
      return _recoverMedia(ref, to);
    }
    if (to.encrypted && SyncCipher.isV2(bytes)) return false;
    final encoded = await to.encryptBytes(path, plain);
    _check();
    await backend.writeObject(path, encoded);
    return true;
  }

  Future<File> _tempFile(String tag) async {
    final dir = Directory(
      p.join(PlatformService.get().applicationCachePath, 'sync-media'),
    );
    await dir.create(recursive: true);
    return File(p.join(dir.path, '$tag-${uuidV7()}.tmp'));
  }

  static void _collectMediaRefs(Map<String, dynamic> json, Set<String> into) {
    void addAll(String type, Object? names) {
      if (names is! List) return;
      for (final n in names.whereType<String>()) {
        into.add('$type/$n');
        if (type == 'video') {
          final thumb = AppFiles.thumbnailNameOf(n);
          if (thumb != null) into.add('video/$thumb');
        }
      }
    }

    addAll('image', json['imageName']);
    addAll('audio', json['audioName']);
    addAll('video', json['videoName']);
    addAll('file', json['fileName']);
  }
}
