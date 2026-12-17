import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:moodiary_i18n/moodiary_i18n.dart';

import 'cloud_state.dart';
import 'model/manifest.dart';
import 'remote_lease.dart';
import 'sync.dart';
import 'sync_keyfile.dart';

Future<void> publishEnvelope(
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
}

Future<bool> claimRemoteKeyfile(
  RemoteObjectStore backend,
  SyncKeyfile keyfile,
) async {
  final existing = await backend.readObject(SyncKeys.keysPath);
  if (existing != null) {
    return false;
  }
  final bytes = keyfile.toBytes();
  RemoteLease.check();
  final result = await backend.tryCreateExclusive(SyncKeys.keysPath, bytes);
  if (result == ExclusiveCreate.exists) return false;
  if (result == ExclusiveCreate.created) {
    return listEquals(bytes, await backend.readObject(SyncKeys.keysPath));
  }
  await replaceKeys(backend, null, bytes);
  return true;
}

Future<void> replaceKeys(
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
