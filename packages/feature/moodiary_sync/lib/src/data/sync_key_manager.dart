import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:fast_crypto/fast_crypto.dart' as crypto;
import 'package:flutter/foundation.dart' show listEquals, visibleForTesting;
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/src/data/codec.dart';
import 'package:moodiary_sync/src/data/model/manifest.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_keyfile.dart';

import 'cloud_state.dart';
import 'remote_lease.dart';

enum RemoteKeyStatus { plaintext, unlocked, locked, keyfileMissing, unknown }

typedef DeriveKeyFn = Future<List<int>> Function({
  required String salt,
  required String passphrase,
  required int mCostKib,
  required int tCost,
  required int pCost,
});

typedef AeadFn = Future<List<int>> Function({
  required List<int> key,
  required List<int> data,
});

class SyncKeyManager {
  SyncKeyManager._();

  @visibleForTesting
  static var keyIdBytes = crypto.SyncFrame.keyId;
  static Future<String> keyId(List<int> dek) async =>
      base64Encode(await keyIdBytes(dek));
  static const int kdfMemoryKiB = 64 * 1024;
  static const int kdfIterations = 3;
  static const int kdfParallelism = 4;

  @visibleForTesting
  static DeriveKeyFn deriveKey = _rustDeriveKey;
  @visibleForTesting
  static AeadFn aeadEncrypt = _rustEncrypt;
  @visibleForTesting
  static AeadFn aeadDecrypt = _rustDecrypt;

  static Future<List<int>> _rustDeriveKey({
    required String salt,
    required String passphrase,
    required int mCostKib,
    required int tCost,
    required int pCost,
  }) => crypto.Aes.deriveKey(
    salt: salt,
    userKey: passphrase,
    mCostKib: mCostKib,
    tCost: tCost,
    pCost: pCost,
  );

  static Future<List<int>> _rustEncrypt({
    required List<int> key,
    required List<int> data,
  }) => crypto.Aes.encrypt(key: key, data: data);

  static Future<List<int>> openLegacy(List<int> dek, Uint8List bytes) =>
      aeadDecrypt(key: dek, data: bytes);
  static Future<List<int>> _rustDecrypt({
    required List<int> key,
    required List<int> data,
  }) => crypto.Aes.decrypt(key: key, encryptedData: data);

  static final Random _rng = .secure();

  static Uint8List _randomBytes(int n) =>
      .fromList(.generate(n, (_) => _rng.nextInt(256)));

  static List<int> generateDek() => _randomBytes(32);

  static Future<SyncKeyfile> wrapDek({
    required List<int> dek,
    required String passphrase,
  }) async {
    final saltB64 = base64Encode(_randomBytes(16));
    final kek = await deriveKey(
      salt: saltB64,
      passphrase: passphrase,
      mCostKib: kdfMemoryKiB,
      tCost: kdfIterations,
      pCost: kdfParallelism,
    );
    final wrapped = await aeadEncrypt(key: kek, data: dek);
    return SyncKeyfile(
      kdfMemoryKiB: kdfMemoryKiB,
      kdfIterations: kdfIterations,
      kdfParallelism: kdfParallelism,
      saltB64: saltB64,
      wrappedDekB64: base64Encode(wrapped),
    ).upgrade(await keyId(dek));
  }

  static Future<List<int>> unwrapDek({
    required SyncKeyfile keyfile,
    required String passphrase,
  }) async {
    if (keyfile.version == 2) {
      for (final wrapper in keyfile.passwords) {
        final List<int> dek;
        try {
          dek = await unwrapDek(keyfile: wrapper, passphrase: passphrase);
        } on SyncException {
          continue;
        }
        if (await keyId(dek) != keyfile.keyId) {
          throw SyncKeyConflictException(l10n.sync.errKeyConflict);
        }
        return dek;
      }
      throw SyncException(
        keyfile.passwords.isEmpty
            ? l10n.sync.cloudRecovery
            : l10n.sync.errWrongKeyPassword,
      );
    }
    SyncKeyfile.fromJson({...keyfile.toJson(), 'version': 1});
    final List<int> kek;
    try {
      kek = await deriveKey(
        salt: keyfile.saltB64,
        passphrase: passphrase,
        mCostKib: keyfile.kdfMemoryKiB,
        tCost: keyfile.kdfIterations,
        pCost: keyfile.kdfParallelism,
      );
    } catch (e) {
      throw SyncException(l10n.sync.errKdf(error: '$e'));
    }
    try {
      return await aeadDecrypt(
        key: kek,
        data: base64Decode(keyfile.wrappedDekB64),
      );
    } catch (_) {
      throw SyncException(l10n.sync.errWrongKeyPassword);
    }
  }

  static List<int>? _dekCache;
  static bool _dekLoaded = false;

  static Future<List<int>?> loadDek() async {
    if (_dekLoaded) return _dekCache;
    final raw = await MoodiarySecureKVs.syncDek.get();
    _dekCache = (raw == null || raw.isEmpty) ? null : base64Decode(raw);
    _dekLoaded = true;
    return _dekCache;
  }

  static Future<void> storeDek(List<int> dek) async {
    await MoodiarySecureKVs.syncDek.set(base64Encode(dek));
    _dekCache = dek;
    _dekLoaded = true;
  }

  static Future<void> installKey({
    required List<int> dek,
    required SyncKeyfile keyfile,
    required String? backendId,
    required Set<String> configured,
  }) async {
    final previous = await loadDek();
    if (configured.contains('!') &&
        previous != null &&
        !listEquals(previous, dek)) {
      throw SyncException(l10n.sync.cloudOptions);
    }
    MoodiaryKVs.syncKeyfileCache.set('');
    await storeDek(dek);
    cacheKeyfile(keyfile);
    if (previous != null && !listEquals(previous, dek)) {
      markForceMediaReupload(backendId);
    }
    if (!listEquals(previous, dek)) {
      MoodiaryKVs.syncKeyfilePendingBackends.set([]);
      MoodiaryKVs.syncPasswordConflicts.set([]);
      MoodiaryKVs.syncPendingDigests.set([]);
    }

    clearKeyConflict(backendId);
  }

  static Future<void> clearDek() async {
    await MoodiarySecureKVs.syncDek.remove();
    _dekCache = null;
    _dekLoaded = true;
    MoodiaryKVs.syncConversions.set([]);
    MoodiaryKVs.syncPasswordConflicts.set([]);
    MoodiaryKVs.syncPendingDigests.set([]);
    MoodiaryKVs.syncKeyfileCache.set('');
    MoodiaryKVs.syncKeyfilePendingBackends.set(const <String>[]);
    MoodiaryKVs.syncKeyConflictBackends.set(const <String>[]);
  }

  static Future<SyncCipher> currentCipher() async => .withKey(await loadDek());

  @visibleForTesting
  static void resetForTest() {
    _dekCache = null;
    _dekLoaded = false;
    keyIdBytes = crypto.SyncFrame.keyId;
    deriveKey = _rustDeriveKey;
    aeadEncrypt = _rustEncrypt;
    aeadDecrypt = _rustDecrypt;
  }

  static SyncKeyfile? cachedKeyfile() {
    final raw = MoodiaryKVs.syncKeyfileCache.get();
    if (raw == null || raw.isEmpty) return null;
    try {
      return .fromBytes(.fromList(utf8.encode(raw)));
    } catch (_) {
      return null;
    }
  }

  static SyncKeyfile? localEnvelope(String keyId, {CloudState? legacy}) {
    final cached = cachedKeyfile();
    if (cached == null) return null;
    if (cached.keyId == keyId) return cached;
    if (cached.version == 1 &&
        legacy?.kind == CloudKind.legacy &&
        listEquals(cached.toBytes(), legacy?.keys)) {
      return cached.upgrade(keyId);
    }
    return null;
  }

  static void cacheKeyfile(SyncKeyfile keyfile) =>
      MoodiaryKVs.syncKeyfileCache.set(utf8.decode(keyfile.toBytes()));

  static List<String> pendingUploadBackends() =>
      MoodiaryKVs.syncKeyfilePendingBackends.get() ?? const <String>[];

  static List<String> keyConflictBackends() =>
      MoodiaryKVs.syncKeyConflictBackends.get() ?? const <String>[];

  static bool hasKeyConflict(String? backendId) =>
      backendId != null && keyConflictBackends().contains(backendId);

  static void markKeyConflict(String? backendId) {
    if (backendId == null) return;
    final merged = {...keyConflictBackends(), backendId};
    MoodiaryKVs.syncKeyConflictBackends.set(merged.toList());
  }

  static void clearKeyConflict(String? backendId) {
    if (backendId == null) return;
    if (!hasKeyConflict(backendId)) return;
    final rest = keyConflictBackends().where((b) => b != backendId).toList();
    MoodiaryKVs.syncKeyConflictBackends.set(rest);
  }

  static bool hasForceMediaReupload(String? backendId) =>
      backendId != null &&
      (MoodiaryKVs.syncForceMediaReuploadBackends.get() ?? const <String>[])
          .contains(backendId);

  static void markForceMediaReupload(String? backendId) {
    if (backendId == null) return;
    final merged = {
      ...MoodiaryKVs.syncForceMediaReuploadBackends.get() ?? const <String>[],
      backendId,
    };
    MoodiaryKVs.syncForceMediaReuploadBackends.set(merged.toList());
  }

  static void clearForceMediaReupload(String? backendId) {
    if (backendId == null) return;
    final rest =
        (MoodiaryKVs.syncForceMediaReuploadBackends.get() ?? const <String>[])
            .where((b) => b != backendId)
            .toList();
    MoodiaryKVs.syncForceMediaReuploadBackends.set(rest);
  }

  static Future<void> clearPendingUpload(String backendId) async {
    final rest = pendingUploadBackends().where((b) => b != backendId).toList();
    MoodiaryKVs.syncKeyfilePendingBackends.set(rest);
    MoodiaryKVs.syncPendingDigests.set(
      [...?MoodiaryKVs.syncPendingDigests.get()]
        ..removeWhere((e) => e.startsWith('$backendId=')),
    );
    MoodiaryKVs.syncPasswordConflicts.set(
      [...?MoodiaryKVs.syncPasswordConflicts.get()]..remove(backendId),
    );
  }

  static Future<SyncKeyfile?> readRemoteKeyfile(
    RemoteObjectStore backend,
  ) async {
    final bytes = await backend.readObject(SyncKeys.keysPath);
    if (bytes == null) return null;
    return .fromBytes(bytes);
  }

  static Future<void> publishEnvelope(
    RemoteObjectStore backend,
    CloudState state,
    SyncKeyfile file,
  ) async {
    if (!listEquals(
      await backend.readObject(SyncKeys.manifestPath),
      state.baseline,
    )) {
      throw SyncException(l10n.sync.errManifestRace, kind: .manifestRace);
    }
    if (state.keys == null) {
      if (!await claimRemoteKeyfile(backend, file)) {
        throw SyncKeyConflictException(l10n.sync.errKeyConflict);
      }
    } else {
      await replaceKeys(backend, state.keys, file.toBytes());
    }
    cacheKeyfile(file);
  }

  static Future<bool> claimRemoteKeyfile(
    RemoteObjectStore backend,
    SyncKeyfile keyfile,
  ) async {
    final existing = await backend.readObject(SyncKeys.keysPath);
    if (existing != null && !SyncKeyfile.fromBytes(existing).plaintext) {
      return false;
    }
    final bytes = keyfile.toBytes();
    if (existing == null) {
      RemoteLease.check();
      final result = await backend.tryCreateExclusive(SyncKeys.keysPath, bytes);
      if (result == ExclusiveCreate.exists) return false;
      if (result == ExclusiveCreate.created) {
        return listEquals(bytes, await backend.readObject(SyncKeys.keysPath));
      }
    }
    await replaceKeys(backend, existing, bytes);
    return true;
  }

  static Future<void> replaceKeys(
    RemoteObjectStore backend,
    Uint8List? baseline,
    Uint8List bytes,
  ) async {
    if (!listEquals(baseline, await backend.readObject(SyncKeys.keysPath))) {
      throw SyncKeyConflictException(l10n.sync.errKeyConflict);
    }
    RemoteLease.check();
    await backend.writeObject(SyncKeys.keysPath, bytes);
    if (!listEquals(bytes, await backend.readObject(SyncKeys.keysPath))) {
      throw SyncKeyConflictException(l10n.sync.errKeyConflict);
    }
  }

  static void migrate(String slot, String? id) {
    for (final key in [
      MoodiaryKVs.syncForceMediaReuploadBackends,
      MoodiaryKVs.syncKeyConflictBackends,
      MoodiaryKVs.syncKeyfilePendingBackends,
      MoodiaryKVs.syncConversions,
    ]) {
      final values = {...?key.get()};
      if (values.remove(slot)) {
        if (id != null) values.add(id);
        key.set(values.toList());
      }
    }
  }

  static void setConversion(String id, bool active) {
    final values = {...?MoodiaryKVs.syncConversions.get()};
    final changed = active ? values.add(id) : values.remove(id);
    if (changed) MoodiaryKVs.syncConversions.set(values.toList());
  }

  static String? _digest(List<String>? entries, String id) =>
      entries?.where((s) => s.startsWith('$id=')).firstOrNull?.split('=').last;
  static void remember(String? id, Uint8List? raw) {
    if (id == null || raw == null) return;
    final entries = [...?MoodiaryKVs.syncKeyDigests.get()]
      ..removeWhere((s) => s.startsWith('$id='));
    MoodiaryKVs.syncKeyDigests.set([...entries, '$id=${sha256.convert(raw)}']);
  }

  static Future<void> changePassword(
    RemoteObjectStore backend,
    String passphrase,
    Set<String> configured,
  ) async {
    final state = await CloudStateClassifier.read(backend);
    if (state.kind != CloudKind.encrypted || state.envelope?.keyId == null) {
      throw SyncException(state.message);
    }
    final dek = (await loadDek())!;
    final fresh = await wrapDek(dek: dek, passphrase: passphrase);
    final merged = state.envelope!.replacePassword(fresh);
    final id = backend.persistentBackendId;
    await replaceKeys(backend, state.keys, merged.toBytes());
    cacheKeyfile(merged);
    remember(id, merged.toBytes());
    final others = configured.where((v) => v != id && v != '!');
    MoodiaryKVs.syncPasswordConflicts.set([]);
    MoodiaryKVs.syncPendingDigests.set([
      for (final target in others)
        '$target=${_digest(MoodiaryKVs.syncKeyDigests.get(), target) ?? ''}:${base64Encode(fresh.toBytes())}',
    ]);
    MoodiaryKVs.syncKeyfilePendingBackends.set(others.toList());
  }

  static Future<void> uploadPendingKeyfile(
    RemoteObjectStore backend, {
    bool? overwrite,
  }) async {
    final id = backend.persistentBackendId;
    if (id == null || !pendingUploadBackends().contains(id)) return;
    final state = await CloudStateClassifier.read(backend);
    final remote = state.envelope;
    if (state.kind == CloudKind.conflict) {
      throw SyncKeyConflictException(state.message);
    }
    if (state.kind != CloudKind.encrypted || remote?.keyId == null) return;
    final prefix = '$id=';
    final pending = MoodiaryKVs.syncPendingDigests
        .get()
        ?.where((value) => value.startsWith(prefix))
        .firstOrNull
        ?.substring(prefix.length)
        .split(':');
    if (pending == null || pending.length != 2) {
      await clearPendingUpload(id);
      return;
    }
    if (overwrite == null &&
        pending.first != sha256.convert(state.keys!).toString()) {
      MoodiaryKVs.syncPasswordConflicts.set(
        {...?MoodiaryKVs.syncPasswordConflicts.get(), id}.toList(),
      );
      return;
    }
    if (overwrite != false) {
      final intended = SyncKeyfile.fromBytes(base64Decode(pending.last));
      final next = remote!.replacePassword(intended);
      await replaceKeys(backend, state.keys, next.toBytes());
      remember(id, next.toBytes());
    } else {
      remember(id, state.keys);
    }
    await clearPendingUpload(id);
  }

  static Future<RemoteKeyStatus> probeRemote(RemoteObjectStore backend) async {
    try {
      return switch ((await CloudStateClassifier.read(backend)).kind) {
        CloudKind.plain || CloudKind.empty => RemoteKeyStatus.plaintext,
        CloudKind.encrypted => RemoteKeyStatus.unlocked,
        CloudKind.missingKey => RemoteKeyStatus.keyfileMissing,
        CloudKind.locked || CloudKind.conflict => RemoteKeyStatus.locked,
        _ => RemoteKeyStatus.unknown,
      };
    } catch (_) {
      return .unknown;
    }
  }
}
