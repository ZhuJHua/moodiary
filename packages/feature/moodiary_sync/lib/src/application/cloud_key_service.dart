import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../data/cloud_state.dart';
import '../data/codec.dart';
import '../data/impl/local_archive.dart';
import '../data/remote_keyfile.dart';
import '../data/remote_lease.dart';
import '../data/sync.dart';
import '../data/sync_key_manager.dart';
import '../data/sync_keyfile.dart';
import '../data/sync_logger.dart';
import 're_cipher.dart';
import 'remote_wipe.dart';
import 'sync_operation_guard.dart';

enum CloudAction {
  unlock,
  upgrade,
  enable,
  disable,
  turnOffLocal,
  reset,
  publishWrapper,
}

enum ResetKey { keep, rotate, plain }

enum UnlockResult { installed, wrongPassword, conflict }

List<ResetKey> resetKeys({required bool hasDek}) => [
  if (hasDek) .keep,
  .rotate,
  .plain,
];

Set<CloudAction> actionsFor(CloudState s, {required bool hasDek}) {
  const unlock = <CloudAction>{.unlock, .reset};
  const reset = <CloudAction>{.reset};
  return switch (s.kind) {
    .empty || .plain || .encrypted =>
      hasDek && s.needsLocalPassword ? const {.publishWrapper} : const {},
    .locked => hasDek ? const {} : unlock,
    .missingKey => hasDek ? const {} : reset,
    .conflict => hasDek ? unlock : const {.unlock},
    .downgrade => hasDek ? const {.enable, .turnOffLocal} : const {},
    .ambiguous => hasDek ? const {.enable, .disable} : unlock,
    .enable => hasDek ? const {.enable} : unlock,
    .disable => hasDek ? const {.disable} : unlock,
    .legacy || .upgrade =>
      hasDek
          ? const {.upgrade}
          : s.envelope?.version == 1
          ? unlock
          : reset,
    .wipe || .lostIndex || .invalidState || .corrupt => reset,
    .recovery || .update => const {},
  };
}

enum CloudPassword { none, cloud, newPassword }

enum CloudConfirmation { none, intro, confirm }

typedef CloudRequirements = ({
  CloudPassword password,
  CloudConfirmation confirm,
  bool appAuth,
  bool destructive,
});

CloudRequirements requirementsFor(
  CloudAction action, {
  required bool hasDek,
  bool needsPassword = false,
  ResetKey? resetKey,
}) {
  final destructive = switch (action) {
    .disable || .turnOffLocal || .reset => true,
    _ => false,
  };
  final password = switch (action) {
    .unlock => CloudPassword.cloud,
    .enable when !hasDek => CloudPassword.newPassword,
    .upgrade when needsPassword => CloudPassword.newPassword,
    .reset when resetKey == .rotate || resetKey == .keep && needsPassword =>
      CloudPassword.newPassword,
    .publishWrapper => CloudPassword.newPassword,
    _ => CloudPassword.none,
  };
  return (
    password: password,
    confirm: switch (action) {
      .upgrade => CloudConfirmation.intro,
      .unlock || .publishWrapper => CloudConfirmation.none,
      _ => CloudConfirmation.confirm,
    },
    appAuth: destructive,
    destructive: destructive,
  );
}

Future<List<int>> _localDek() async =>
    await SyncKeyManager.loadDek() ??
    (throw SyncException(l10n.sync.errKeyfileNoLocalCache));

Future<bool> upgradeNeedsPassword(CloudState state) async {
  final keyId = await SyncKeyManager.keyId(await _localDek());
  return SyncKeyManager.localEnvelope(keyId, legacy: state) == null;
}

Future<bool> resetKeepNeedsPassword(CloudState state) =>
    upgradeNeedsPassword(state);

class CloudKeyService {
  CloudKeyService(
    this.backend,
    this.operation,
    this.logger, {
    required this.configured,
    required this.readStores,
  });

  final IRemoteSyncBackend backend;
  final SyncOperation operation;
  final SyncLogger logger;
  final Set<String> configured;
  final ArchiveStores Function() readStores;

  Future<CloudState> read() => CloudStateClassifier.read(backend);

  Future<UnlockResult> unlock(CloudState observed, String password) async {
    operation.checkActive();
    final file = observed.envelope;
    if (file == null || file.plaintext || file.needsRecovery) {
      throw SyncException(observed.message);
    }
    final List<int> dek;
    try {
      dek = await SyncKeyManager.unwrapDek(keyfile: file, passphrase: password);
    } on SyncKeyConflictException {
      return .conflict;
    } on SyncException {
      return .wrongPassword;
    }
    final current = await CloudStateClassifier.read(
      backend,
      cipher: SyncCipher.withKey(dek),
      verified: file,
    );
    if (!observed.sameKeys(current)) throw CloudChangedException();
    if (!current.ready &&
        !const {
          CloudKind.legacy,
          CloudKind.ambiguous,
          CloudKind.upgrade,
          CloudKind.enable,
          CloudKind.disable,
        }.contains(current.kind)) {
      return .conflict;
    }
    operation.checkActive();
    await SyncKeyManager.installKey(
      dek: dek,
      keyfile: file,
      backendId: backend.persistentBackendId,
      configured: configured,
    );
    return .installed;
  }

  CloudConversion? _conversion;
  void pause() => _conversion?.cancellation.requestStop();

  Future<ReCipherReport> upgrade(
    CloudState observed, {
    String? password,
    ReCipherProgress? progress,
  }) => _convert(observed, .upgrade, password, progress);

  Future<ReCipherReport> enable(
    CloudState observed, {
    String? password,
    ReCipherProgress? progress,
  }) => _convert(observed, .enable, password, progress);

  Future<ReCipherReport> disable(
    CloudState observed, {
    ReCipherProgress? progress,
  }) => _convert(observed, .disable, null, progress);

  Future<ReCipherReport> _convert(
    CloudState observed,
    CloudAction action,
    String? password,
    ReCipherProgress? progress,
  ) async {
    operation.checkActive();
    final disable = action == .disable;
    if (disable && configured.contains('!')) {
      throw SyncException(l10n.sync.cloudOptions);
    }
    final conversion = _conversion = CloudConversion(
      backend,
      logger,
      stores: readStores(),
    );
    final local = await SyncKeyManager.loadDek();
    if (local == null && action != .enable) {
      throw SyncException(l10n.sync.errKeyfileNoLocalCache);
    }
    final dek = local ?? SyncKeyManager.generateDek();
    final cipher = SyncCipher.withKey(dek);
    final upgrade = observed.kind == .legacy || observed.kind == .upgrade;
    if (upgrade != (action == .upgrade)) throw SyncException(observed.message);
    SyncKeyfile? candidate;
    if (!disable) {
      final keyId = await SyncKeyManager.keyId(dek);
      if ((upgrade || observed.envelope?.keyId != keyId) &&
          SyncKeyManager.localEnvelope(keyId, legacy: observed) == null) {
        candidate = await _wrap(dek, password);
        if (observed.envelope?.keyId == keyId) {
          candidate = observed.envelope!.replacePassword(candidate);
        }
      }
    }
    final report = await conversion.run(
      operation,
      from: disable ? cipher : SyncCipher.plaintext,
      to: disable ? SyncCipher.plaintext : cipher,
      candidate: candidate,
      expected: observed,
      configured: configured,
      onProgress: progress,
    );
    return report!;
  }

  Future<void> turnOffLocal(CloudState observed) async {
    operation.checkActive();
    observed.requireUnchanged(await read());
    if (observed.kind != .downgrade) throw SyncException(observed.message);
    if (configured.contains('!')) throw SyncException(l10n.sync.cloudOptions);
    await SyncKeyManager.clearDek();
  }

  Future<RemoteWipeReport> reset(
    CloudState observed,
    ResetKey key, {
    String? password,
    ReCipherProgress? progress,
  }) async {
    if (key == .rotate && password == null || key != .plain && password == '') {
      throw SyncException(l10n.sync.keyNeedPassword);
    }
    return RemoteWipe.run(
      backend,
      operation: operation,
      target: observed,
      logger: logger,
      passphrase: key == .plain ? null : password,
      useLocal: key == .keep,
      configured: configured,
      onProgress: progress,
    );
  }

  Future<SyncKeyfile> _wrap(List<int> dek, String? password) {
    if (password == null || password.isEmpty) {
      throw SyncException(l10n.sync.keyNeedPassword);
    }
    return SyncKeyManager.wrapDek(dek: dek, passphrase: password);
  }

  Future<void> publishWrapper(CloudState observed, String password) {
    operation.checkActive();
    return RemoteLease.protect(backend, () async {
      final current = await read();
      observed.requireUnchanged(current);
      if (!current.ready || !current.needsLocalPassword) {
        throw SyncException(current.message);
      }
      final file = await _wrap(await _localDek(), password);
      await publishEnvelope(backend, current, file);
      SyncKeyManager.cacheKeyfile(file);
      if (backend.persistentBackendId case final id?) {
        SyncKeyManager.clearPendingUpload(id);
      }
    }, logger: logger);
  }

  Future<void> changePassword(String password, {CloudState? observed}) async {
    operation.checkActive();
    final before = observed ?? await read();
    await RemoteLease.protect(backend, () async {
      final current = await read();
      before.requireUnchanged(current);
      final file = current.envelope;
      if (current.kind != .encrypted || file?.keyId == null) {
        throw SyncException(current.message);
      }
      final fresh = await _wrap(await _localDek(), password);
      final merged = file!.replacePassword(fresh);
      await replaceKeys(backend, current.keys, merged.toBytes());
      SyncKeyManager.cacheKeyfile(merged);
      SyncKeyManager.setPendingUploads(
        configured.where(
          (id) => id != backend.persistentBackendId && id != '!',
        ),
      );
    }, logger: logger);
  }
}
