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
import '../data/sync_cancellation_token.dart';
import '../data/sync_key_manager.dart';
import '../data/sync_keyfile.dart';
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

  CloudConversion(this.backend, this._logger);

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
      state = await CloudStateClassifier.read(backend, cipher: cipher);
      if (operationId == null &&
          expected != null &&
          !expected.sameSnapshot(state)) {
        throw SyncException(l10n.sync.errManifestRace, kind: .manifestRace);
      }
      final kind = to.encrypted
          ? switch (state.kind) {
              CloudKind.legacy || CloudKind.upgrade => CloudKind.upgrade,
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
        if (envelope?.keyId != keyId) {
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
          if (state.keys == null || state.envelope?.plaintext == true) {
            if (!await SyncKeyManager.claimRemoteKeyfile(backend, upgraded)) {
              throw SyncKeyConflictException(l10n.sync.errKeyConflict);
            }
          } else {
            await SyncKeyManager.replaceKeys(
              backend,
              state.keys,
              upgraded.toBytes(),
            );
          }
          if (candidate != null) {
            await SyncKeyManager.installKey(
              dek: dek,
              keyfile: upgraded,
              backendId: id,
              configured: configured,
            );
          } else {
            SyncKeyManager.cacheKeyfile(upgraded);
          }
          SyncKeyManager.remember(id, upgraded.toBytes());
          if (id != null) await SyncKeyManager.clearPendingUpload(id);
        } else {
          SyncKeyManager.remember(id, state.keys);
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
    if (id != null) SyncKeyManager.setConversion(id, true);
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

    int diaryCount = 0;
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
      void Function(Map<String, dynamic> decoded)? onDecoded,
    }) async {
      _check();
      used.add(path);
      if (skipAmbiguous(path)) return null;
      final bytes = await backend.readObject(path);
      if (bytes == null) return false;
      // Legacy clouds can contain plaintext after an interrupted toggle. V1
      // provides no way to distinguish these objects from original user data.
      final plain = await CloudStateClassifier.source(cipher, path, bytes);
      final decoded = jsonDecode(utf8.decode(plain));
      if (decoded is! Map<String, dynamic>) {
        _logger.warn(.reCipher, reason: .decodeFailed, payload: {'path': path});
        return false;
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

    for (final id in diaryIds) {
      _check();
      try {
        final ok = await reEncodeJson(
          SyncKeys.diaryObjectPath(id),
          onDecoded: (json) => _collectMediaRefs(json, mediaRefs),
        );
        if (ok == true) {
          diaryCount++;
        } else if (ok == false) {
          failed++;
        }
      } catch (e) {
        failed++;
        _logger.error(
          .reCipher,
          payload: {'diaryId': id, 'detail': e.toString()},
        );
      }
      done++;
      emitProgress(l10n.sync.stepDiary(id: id));
    }

    Future<int> reEncodeObjects(
      Iterable<String> ids,
      String Function(String) objectPath,
      String idKey,
      String Function(String) label,
    ) async {
      var converted = 0;
      for (final id in ids) {
        _check();
        try {
          final ok = await reEncodeJson(objectPath(id));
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

    final categoryCount = await reEncodeObjects(
      categoryIds,
      SyncKeys.categoryObjectPath,
      'categoryId',
      (id) => l10n.sync.stepCategory(id: id),
    );
    final tagCount = await reEncodeObjects(
      tagIds,
      SyncKeys.tagObjectPath,
      'tagId',
      (id) => l10n.sync.stepTag(id: id),
    );
    final placeCount = await reEncodeObjects(
      placeIds,
      SyncKeys.placeObjectPath,
      'placeId',
      (id) => l10n.sync.stepPlace(id: id),
    );

    for (final id in mediaInfoIds) {
      _check();
      try {
        final ok = await reEncodeJson(SyncKeys.mediaInfoObjectPath(id));
        if (ok == false) {
          failed++;
        }
      } catch (e) {
        failed++;
        _logger.error(
          .reCipher,
          payload: {'mediaFileName': id, 'detail': e.toString()},
        );
      }
      done++;
      emitProgress(l10n.sync.stepMediaInfo(id: id));
    }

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
              ? await _reEncryptMediaByFile(path, from, to)
              : await _reEncryptMediaByBytes(path, from, to);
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
        await SyncKeyManager.replaceKeys(
          backend,
          state.keys,
          SyncKeyfile.sentinel,
        );
        await SyncKeyManager.clearDek();
      }
      if (id != null) SyncKeyManager.setConversion(id, false);
      SyncKeyManager.clearKeyConflict(id);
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

  Future<bool?> _reEncryptMediaByFile(
    String path,
    SyncCipher from,
    SyncCipher to,
  ) async {
    final src = await _tempFile('rc-src');
    final plain = await _tempFile('rc-plain');
    final out = await _tempFile('rc-out');
    try {
      if (!await backend.readObjectToFile(path, src.path)) return null;
      final head = await SyncCipher.head(src.path);
      final cipher = to.encrypted ? to : from;
      if (SyncCipher.isV1(head)) {
        await _decryptLegacy(src, plain, cipher);
      } else if (SyncCipher.isV2(head)) {
        await cipher.decryptFileTo(path, src.path, plain.path);
        if (to.encrypted) return false;
      } else {
        if (!to.encrypted) return false;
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
    String path,
    SyncCipher from,
    SyncCipher to,
  ) async {
    final bytes = await backend.readObject(path);
    if (bytes == null) return null;
    final plain = await CloudStateClassifier.source(
      to.encrypted ? to : from,
      path,
      bytes,
    );
    if (to.encrypted
        ? SyncCipher.isV2(bytes)
        : !SyncCipher.isCipherText(bytes)) {
      return false;
    }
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
