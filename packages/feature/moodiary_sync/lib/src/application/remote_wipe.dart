import 'dart:convert';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_sync/src/application/re_cipher.dart';
import 'package:moodiary_sync/src/data/codec.dart';
import 'package:moodiary_sync/src/data/incremental_engine.dart';
import 'package:moodiary_sync/src/data/model/manifest.dart';
import 'package:moodiary_sync/src/data/remote_lease.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_key_manager.dart';
import 'package:moodiary_sync/src/data/sync_keyfile.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:pool/pool.dart';

import '../data/cloud_state.dart';
import '../data/sync_logger.dart';
import 'sync_operation_guard.dart';

class RemoteWipeReport {
  final int deleted;
  final int failed;

  const RemoteWipeReport({required this.deleted, required this.failed});
}

typedef _NewKey = ({List<int> dek, SyncKeyfile keyfile});

abstract final class RemoteWipe {
  static Future<RemoteWipeReport> run(
    IRemoteSyncBackend backend, {
    required SyncOperation operation,
    required CloudState target,
    required SyncLogger logger,
    required String? passphrase,
    bool useLocal = false,
    Set<String> configured = const {},
    ReCipherProgress? onProgress,
  }) async {
    operation.checkActive();
    if (!useLocal && configured.contains('!')) {
      throw SyncException(l10n.sync.cloudOptions);
    }
    final dek = await SyncKeyManager.loadDek();
    final _NewKey? key;
    if (useLocal) {
      if (dek == null) throw SyncException(l10n.sync.errKeyfileNoLocalCache);
      final local = SyncKeyManager.localEnvelope(
        await SyncKeyManager.keyId(dek),
      );
      if (local == null && passphrase == null) {
        throw SyncException(l10n.sync.errKeyfileNoLocalCache);
      }
      key = (
        dek: dek,
        keyfile:
            local ??
            await SyncKeyManager.wrapDek(dek: dek, passphrase: passphrase!),
      );
    } else {
      key = passphrase == null ? null : await _newKey(passphrase);
    }
    return IncrementalSyncEngine.runExclusive(
      () => RemoteLease.protect(backend, () async {
        try {
          final initial = await backend.listObjects();
          final cloud = await CloudStateClassifier.read(backend);
          if (!target.sameSnapshot(cloud)) {
            throw SyncException(l10n.sync.errManifestRace, kind: .manifestRace);
          }
          if (cloud.kind == .update || cloud.kind == .recovery) {
            throw SyncException(cloud.message);
          }
          final op = uuidV7();
          Future<void> verify() async {
            final current = await CloudStateClassifier.read(backend);
            RemoteLease.check();
            if (current.kind != .wipe || current.opId != op) {
              throw SyncException(l10n.sync.errManifestRace);
            }
          }

          Future<void> record(int n) async {
            RemoteLease.check();
            await backend.writeObject(
              SyncKeys.manifestPath,
              utf8.encode(
                jsonEncode({
                  'version': 5,
                  'state': {'kind': 'wipe', 'opId': op, 'remaining': n},
                }),
              ),
            );
            await verify();
          }

          final objects = initial.where(deletableAppObject).toList();
          if (!listEquals(
            cloud.baseline,
            await backend.readObject(SyncKeys.manifestPath),
          )) {
            throw SyncException(l10n.sync.errManifestRace);
          }
          await record(objects.length);
          await SyncKeyManager.replaceKeys(
            backend,
            cloud.keys,
            SyncKeyfile.sentinel,
          );
          final report = await _wipe(backend, objects, verify, onProgress);
          await verify();
          if (report.failed > 0) {
            await record(report.failed);
            return report;
          }
          await _reseed(backend, key, configured, verify);
          return report;
        } on SyncKeyConflictException {
          SyncKeyManager.markKeyConflict(backend.persistentBackendId);
          rethrow;
        }
      }, logger: logger),
    );
  }

  static Future<_NewKey> _newKey(String passphrase) async {
    final dek = SyncKeyManager.generateDek();
    return (
      dek: dek,
      keyfile: await SyncKeyManager.wrapDek(dek: dek, passphrase: passphrase),
    );
  }

  static Future<RemoteWipeReport> _wipe(
    IRemoteSyncBackend backend,
    List<String> rest,
    Future<void> Function() verify,
    ReCipherProgress? onProgress,
  ) async {
    final total = rest.length;
    var done = 0;
    final pool = Pool(IncrementalSyncEngine.resolveConcurrency());
    Future<List<String>> deleteAll(List<String> keys) async {
      await verify();
      final failed = <String>[];
      await Future.wait(
        keys.map(
          (key) => pool.withResource(() async {
            try {
              RemoteLease.check();
              await backend.deleteObject(key);
              onProgress?.call(++done, total, key);
            } catch (_) {
              failed.add(key);
            }
          }),
        ),
      );
      return failed;
    }

    for (var attempt = 0; attempt < 3 && rest.isNotEmpty; attempt++) {
      rest = await deleteAll(rest);
    }
    final failed = (await backend.listObjects()).where(deletableAppObject);
    await pool.close();
    return RemoteWipeReport(
      deleted: total - failed.length,
      failed: failed.length,
    );
  }

  static Future<void> _reseed(
    IRemoteSyncBackend backend,
    _NewKey? key,
    Set<String> configured,
    Future<void> Function() verify,
  ) async {
    if (key != null) {
      await SyncKeyManager.replaceKeys(
        backend,
        SyncKeyfile.sentinel,
        key.keyfile.toBytes(),
      );
    }
    final id = backend.persistentBackendId;
    if (key == null) {
      await SyncKeyManager.clearDek();
    } else {
      await SyncKeyManager.installKey(
        dek: key.dek,
        keyfile: key.keyfile,
        backendId: id,
        configured: configured,
      );
    }
    if (id != null) await SyncKeyManager.clearPendingUpload(id);
    SyncKeyManager.markForceMediaReupload(id);
    final bytes = await SyncCipher.withKey(key?.dek).encode(
      SyncKeys.manifestPath,
      SyncManifest.empty().withWriteToken(uuidV7()).toJson(),
    );
    await verify();
    await backend.writeObject(SyncKeys.manifestPath, bytes);
    if (!listEquals(bytes, await backend.readObject(SyncKeys.manifestPath))) {
      throw SyncException(l10n.sync.errManifestRace);
    }
    if (id != null) SyncKeyManager.setConversion(id, false);
  }
}
