import 'dart:convert';
import 'dart:typed_data';

import 'package:fast_crypto/fast_crypto.dart';
import 'package:flutter/foundation.dart' show internal, listEquals;
import 'package:moodiary_i18n/moodiary_i18n.dart';

import 'codec.dart';
import 'model/manifest.dart';
import 'sync.dart';
import 'sync_key_manager.dart';
import 'sync_keyfile.dart';

@internal
class CloudChangedException extends SyncException {
  CloudChangedException() : super(l10n.sync.cloudChanged, kind: .manifestRace);
}

enum CloudKind {
  empty,
  plain,
  encrypted,
  locked,
  missingKey,
  conflict,
  downgrade,
  ambiguous,
  legacy,
  upgrade,
  enable,
  disable,
  wipe,
  lostIndex,
  invalidState,
  corrupt,
  update,
  recovery,
}

class CloudState {
  final CloudKind kind;
  final Uint8List? baseline, keys;
  final SyncKeyfile? envelope;
  final SyncManifest? manifest;
  final String? opId;
  final int remaining;
  final bool needsLocalPassword;
  const CloudState(
    this.kind,
    this.baseline,
    this.keys,
    this.envelope, {
    this.manifest,
    this.opId,
    this.remaining = 0,
    this.needsLocalPassword = false,
  });
  bool sameKeys(CloudState other) => listEquals(keys, other.keys);
  bool sameSnapshot(CloudState other) =>
      listEquals(baseline, other.baseline) && sameKeys(other);

  void requireUnchanged(CloudState current) {
    if (kind != current.kind || !sameSnapshot(current)) {
      throw CloudChangedException();
    }
  }

  bool get ready => const {
    CloudKind.plain,
    CloudKind.encrypted,
    CloudKind.empty,
  }.contains(kind);
  String get encryptionLabel => switch (kind) {
    CloudKind.encrypted => l10n.sync.encrypted,
    CloudKind.plain => l10n.sync.notEncrypted,
    CloudKind.empty => l10n.sync.cloudUnknown,
    _ => message,
  };
  String get message => switch (kind) {
    CloudKind.update => l10n.sync.cloudUpdate,
    CloudKind.recovery => l10n.sync.cloudRecovery,
    CloudKind.legacy => l10n.sync.cloudLegacy,
    CloudKind.upgrade => l10n.sync.cloudUpgrade,
    CloudKind.wipe => l10n.sync.cloudWipe(count: remaining),
    CloudKind.lostIndex => l10n.sync.cloudMissing,
    CloudKind.invalidState => l10n.sync.cloudInvalid,
    CloudKind.corrupt => l10n.sync.errManifestCorrupt,
    CloudKind.downgrade => l10n.sync.keyRemoteDecryptedTitle,
    CloudKind.conflict => l10n.sync.errKeyConflict,
    CloudKind.missingKey => l10n.sync.keyMissingTitle,
    CloudKind.locked => l10n.sync.keyGuardTitle,
    CloudKind.enable => l10n.sync.cloudEnable,
    CloudKind.disable => l10n.sync.cloudDisable,
    _ => l10n.sync.cloudAmbiguous,
  };
  void requireReady() {
    if (ready) return;
    if (kind == .conflict || kind == .downgrade) {
      throw SyncKeyConflictException(message);
    }
    throw SyncException(
      message,
      kind: kind == .corrupt
          ? SyncErrorKind.manifestCorrupt
          : SyncErrorKind.unknown,
    );
  }
}

@internal
bool ambiguousObjectPath(String key) => key.contains(RegExp(r'[%?#\\]'));

@internal
bool deletableAppObject(String key) =>
    _appObject(key) && !ambiguousObjectPath(key);

bool _appObject(String key) =>
    RegExp(r'^(diary|category|tag|place|mediainfo|media)/').hasMatch(key) &&
    !key.contains('\\') &&
    !key.split('/').any((p) => p == '.' || p == '..');

@internal
abstract final class CloudStateClassifier {
  static const statePath = 'manifest.json#state';
  static Future<Uint8List> source(
    SyncCipher cipher,
    String path,
    Uint8List bytes,
  ) async {
    if (SyncCipher.isV1(bytes)) {
      return Uint8List.fromList(
        await SyncKeyManager.openLegacy(
          cipher.aesKey!,
          Uint8List.sublistView(bytes, SyncCipher.magic.length),
        ),
      );
    }
    return SyncCipher.isV2(bytes) ? cipher.decryptBytes(path, bytes) : bytes;
  }

  static Future<CloudState> read(
    RemoteObjectStore backend, {
    SyncCipher? cipher,
    IRemoteSyncBackend? listing,
    SyncKeyfile? verified,
    Duration? timeout,
  }) async {
    final read = backend.readObject(SyncKeys.manifestPath);
    final bytes = await (timeout == null ? read : read.timeout(timeout));
    final keys = await backend.readObject(SyncKeys.keysPath);
    SyncKeyfile? file;
    String? keyId;
    var verifiedV1 = false;
    CloudState result(
      CloudKind kind, {
      SyncManifest? manifest,
      String? opId,
      int remaining = 0,
    }) => CloudState(
      kind,
      bytes,
      keys,
      file,
      manifest: manifest,
      opId: opId,
      remaining: remaining,
      needsLocalPassword:
          (kind == .empty || kind == .encrypted) &&
          keyId != null &&
          file?.keyId == null &&
          !verifiedV1 &&
          SyncKeyManager.localEnvelope(keyId) == null,
    );
    if (keys != null) {
      try {
        file = SyncKeyfile.fromBytes(keys);
      } on UnsupportedCloudVersion {
        return result(.update);
      } on SyncException {
        file = null;
      }
    }
    final local = cipher ?? await SyncCipher.current();
    final dek = local.aesKey;
    verifiedV1 =
        dek != null &&
        file?.version == 1 &&
        listEquals(keys, SyncKeyManager.cachedKeyfile()?.toBytes());
    final encrypted = file != null && !file.plaintext;
    final locked = file?.needsRecovery == true
        ? CloudKind.recovery
        : encrypted
        ? CloudKind.locked
        : CloudKind.missingKey;
    keyId = dek != null ? await SyncKeyManager.keyId(dek) : null;
    final matches =
        encrypted &&
        keyId != null &&
        (file.version == 2
            ? file.keyId == keyId
            : verifiedV1 ||
                  listEquals(keys, verified?.toBytes()) ||
                  (SyncKeyManager.localEnvelope(keyId)?.passwords.any(
                        (password) =>
                            password.saltB64 == file!.saltB64 &&
                            password.wrappedDekB64 == file.wrappedDekB64 &&
                            password.kdfMemoryKiB == file.kdfMemoryKiB &&
                            password.kdfIterations == file.kdfIterations &&
                            password.kdfParallelism == file.kdfParallelism,
                      ) ??
                      false));
    if (bytes == null) {
      if (encrypted && !matches) {
        return result(dek == null ? locked : CloudKind.conflict);
      }
      final store = listing ?? (backend is IRemoteSyncBackend ? backend : null);
      if (store != null) {
        try {
          if ((await store.listObjects()).any(_appObject)) {
            return result(.lostIndex);
          }
        } on Exception {
          /* Listing is optional for initialization. */
        }
      }
      return result(.empty);
    }
    final v1 = SyncCipher.isV1(bytes), v2 = SyncCipher.isV2(bytes);
    if (v2 && bytes.length < 75 || v1 && bytes.length < 38) {
      return result(.corrupt);
    }
    if ((v1 || v2) && dek == null) {
      if (v2 && (bytes[26] < 12 || bytes[26] > 20)) return result(.corrupt);
      return result(locked);
    }
    final Uint8List raw;
    try {
      raw = await source(local, SyncKeys.manifestPath, bytes);
    } on CryptoError catch (e) {
      if (e.kind == .io || e.kind == .invalidInput) rethrow;
      // V1 frames carry no key id, so a failed tag usually means another key.
      return result(
        e.kind == .keyIdMismatch || v1 && e.kind == .authFailed
            ? CloudKind.conflict
            : CloudKind.corrupt,
      );
    } catch (_) {
      return result(v1 ? CloudKind.conflict : CloudKind.corrupt);
    }
    final JsonMap json;
    try {
      json = jsonDecode(utf8.decode(raw)) as JsonMap;
    } catch (_) {
      return result(.corrupt);
    }
    final version = json['version'];
    if (version is! int || version < 1) return result(.corrupt);
    if (version > 5) return result(.update);
    if (json.containsKey('state')) {
      final st = json['state'];
      if (version != 5 || v1 || v2 || st is! JsonMap) {
        return result(.invalidState);
      }
      final kind = switch (st['kind']) {
        'upgrade' => CloudKind.upgrade,
        'enable' => CloudKind.enable,
        'disable' => CloudKind.disable,
        'wipe' => CloudKind.wipe,
        _ => CloudKind.update,
      };
      if (kind == .update) return result(.update);
      final op = st['opId'];
      if (op is! String || op.isEmpty) return result(.invalidState);
      if (kind == .wipe) {
        return result(
          kind,
          opId: op,
          remaining: st['remaining'] is int ? st['remaining'] as int : 0,
        );
      }
      if (dek == null) return result(locked);
      try {
        final sealed = await local.decode(
          statePath,
          base64Decode(json['sealed'] as String),
        ) as JsonMap;
        if (sealed['opId'] != op || sealed['kind'] != kind.name) {
          return result(.invalidState);
        }
        final inner = SyncManifest.fromJson({
          'version': 5,
          'entries': sealed['inner'],
          ...?(sealed['extra'] as JsonMap?),
        });
        return result(kind, manifest: inner, opId: op);
      } on CryptoError catch (e) {
        if (e.kind == .io) rethrow;
        if (e.kind == .keyIdMismatch) return result(.conflict);
        return result(.invalidState);
      } catch (_) {
        return result(.invalidState);
      }
    }
    final SyncManifest manifest;
    try {
      manifest = SyncManifest.fromJson(json);
    } on SyncException {
      return result(.corrupt);
    }
    if (v1) {
      return result(
        version <= 4 ? CloudKind.legacy : CloudKind.corrupt,
        manifest: manifest,
      );
    }
    if (v2) {
      if (version != 5) return result(.corrupt);
      if (encrypted && !matches) return result(.conflict);
      return result(.encrypted, manifest: manifest);
    }
    if (encrypted) {
      return result(
        dek == null
            ? locked
            : matches
            ? CloudKind.ambiguous
            : CloudKind.conflict,
        manifest: manifest,
      );
    }
    return result(
      dek == null ? CloudKind.plain : CloudKind.downgrade,
      manifest: manifest,
    );
  }
}
