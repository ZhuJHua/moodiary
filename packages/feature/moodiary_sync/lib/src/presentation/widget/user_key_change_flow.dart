import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals, visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_sync/src/application/re_cipher.dart';
import 'package:moodiary_sync/src/application/remote_wipe.dart';
import 'package:moodiary_sync/src/application/user_key_controller.dart';
import 'package:moodiary_sync/src/data/codec.dart';
import 'package:moodiary_sync/src/data/model/manifest.dart';
import 'package:moodiary_sync/src/data/remote_lease.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';
import 'package:moodiary_sync/src/data/sync_key_manager.dart';
import 'package:moodiary_sync/src/data/sync_keyfile.dart';

import '../../application/sync_operation_guard.dart';
import '../../data/sync_logger.dart';

Future<bool> applyUserKeyChange({
  required BuildContext context,
  required WidgetRef ref,
  required String? newKey,
  required IRemoteSyncBackend backend,
}) async {
  final result = await ref.read(syncOperationGuardProvider).tryWithOperation((
    operation,
  ) async {
    if (!identical(ref.read(activeSyncBackendProvider), backend)) {
      return false;
    }
    return _changeKey(context, ref, operation, backend, newKey);
  });
  if (result == null) {
    if (context.mounted) toast.info(message: l10n.sync.statusRunning);
    return false;
  }
  return result;
}

Future<bool> _changeKey(
  BuildContext context,
  WidgetRef ref,
  SyncOperation operation,
  IRemoteSyncBackend backend,
  String? newKey,
) async {
  final logger = ref.read(syncLoggerProvider);
  final configured = await ref.read(configuredCloudBackendIdsProvider.future);
  final dek = await SyncKeyManager.loadDek();
  final target = (newKey == null || newKey.trim().isEmpty)
      ? null
      : newKey.trim();

  if (dek == null && target == null) return true;

  final backendReady = await backend.isReady();

  if (dek != null && target != null) {
    final keyfile = await SyncKeyManager.wrapDek(dek: dek, passphrase: target);
    SyncKeyManager.cacheKeyfile(keyfile);
    await SyncKeyManager.markPendingUpload(configured);
    if (backendReady) {
      final check = await SyncKeyManager.checkRemoteKeyfile(backend);
      if (check == .conflict) {
        SyncKeyManager.markKeyConflict(backend.persistentBackendId);
        if (context.mounted) {
          toast.error(message: l10n.sync.keyChangedLocalOnly);
        }
        return true;
      }
      if (check == .safe) {
        try {
          await SyncKeyManager.writeRemoteKeyfile(backend, keyfile);
          final id = backend.persistentBackendId;
          if (id != null) await SyncKeyManager.clearPendingUpload(id);
        } catch (_) {}
      }
    }
    if (context.mounted) {
      toast.success(message: l10n.sync.keyChanged);
    }
    return true;
  }

  if (dek == null && target != null) {
    SyncKeyfile? remoteKeyfile;
    Uint8List? remoteManifest;
    if (backendReady) {
      try {
        remoteKeyfile = await SyncKeyManager.readRemoteKeyfile(backend);
        remoteManifest = await backend.readObject(SyncKeys.manifestPath);
      } catch (e) {
        if (context.mounted) {
          toast.error(message: l10n.sync.keyRemoteProbeFailed(error: '$e'));
        }
        return false;
      }
    }

    final remoteIsPlaintext =
        remoteManifest != null &&
        remoteManifest.isNotEmpty &&
        !SyncCipher.isCipherText(remoteManifest);
    var staleEnvelope = false;
    if (remoteKeyfile != null && remoteIsPlaintext) {
      remoteKeyfile = null;
      staleEnvelope = true;
    }

    if (remoteKeyfile != null) {
      if (!context.mounted) return false;
      final outcome = await _adoptRemoteKey(
        context: context,
        ref: ref,
        backend: backend,
        configured: configured,
        keyfile: remoteKeyfile,
        passphrase: target,
      );
      switch (outcome) {
        case .unlocked:
          return true;
        case .cancelled:
          return false;
        case .reset:
          if (!context.mounted) return false;
          return resetRemote(
            context: context,
            ref: ref,
            backend: backend,
            operation: operation,
            passphrase: target,
          );
      }
    }

    final hasRemote =
        backendReady &&
        remoteKeyfile == null &&
        remoteManifest != null &&
        remoteManifest.isNotEmpty;

    if (hasRemote) {
      if (!context.mounted) return false;
      final confirmed = await MAlert.confirm(
        context,
        title: l10n.sync.keyEncryptCloudTitle,
        message: l10n.sync.keyEncryptCloudMessage,
        confirmLabel: l10n.sync.keyContinue,
        barrierDismissible: false,
      );
      if (!confirmed) return false;
    }

    final newDek = SyncKeyManager.generateDek();
    final keyfile = await SyncKeyManager.wrapDek(
      dek: newDek,
      passphrase: target,
    );
    if (backendReady) {
      final remote = backend;
      try {
        await RemoteLease.protect(remote, () async {
          if (!await SyncKeyManager.claimRemoteKeyfile(
            remote,
            keyfile,
            replaceStale: staleEnvelope,
          )) {
            throw SyncKeyConflictException(l10n.sync.errKeyConflict);
          }
        }, logger: logger);
      } catch (e) {
        if (context.mounted) {
          toast.error(message: l10n.sync.keyWriteFailed(error: '$e'));
        }
        return false;
      }
    }
    await SyncKeyManager.installKey(
      dek: newDek,
      keyfile: keyfile,
      backendId: backendReady ? backend.persistentBackendId : null,
      configured: configured,
    );
    if (context.mounted) ref.invalidate(syncDekControllerProvider);

    if (hasRemote) {
      if (!context.mounted) return false;
      return _encryptCloud(context, operation, logger, backend, newDek);
    } else if (context.mounted) {
      toast.success(message: l10n.sync.keyEncryptionOn);
    }
    return true;
  }

  if (!context.mounted) return false;
  final confirmed = await MAlert.confirm(
    context,
    title: l10n.sync.keyDecryptTitle,
    message: l10n.sync.keyDecryptMessage,
    confirmLabel: l10n.sync.keyContinue,
    barrierDismissible: false,
  );
  if (!confirmed || !context.mounted) return false;
  if (!await AppAuth.verify(context, .syncKeyDisable)) return false;

  if (backendReady) {
    if (!context.mounted) return false;
    final report = await _runWithProgress(
      context,
      operation,
      logger,
      backend: backend,
      from: .withKey(dek),
      to: .plaintext,
    );
    if (report == null) {
      final stillHasRemote = await _remoteExists(backend);
      if (stillHasRemote) return false;
      SyncKeyManager.markForceMediaReupload(backend.persistentBackendId);
    } else if (report.failed > 0) {
      if (context.mounted) {
        toast.error(
          message: l10n.sync.keyDecryptPartial(failed: report.failed),
        );
      }
      return false;
    }
    try {
      await SyncKeyManager.deleteRemoteKeyfile(backend);
    } catch (_) {}
  }
  await SyncKeyManager.clearDek();
  if (context.mounted) ref.invalidate(syncDekControllerProvider);
  if (context.mounted) toast.success(message: l10n.sync.keyEncryptionOff);
  return true;
}

Future<bool> _encryptCloud(
  BuildContext? context,
  SyncOperation operation,
  SyncLogger logger,
  IRemoteSyncBackend backend,
  List<int> dek, {
  bool Function()? canPrompt,
}) async {
  bool visible() => (context?.mounted ?? false) && (canPrompt?.call() ?? true);
  final cipher = SyncCipher.withKey(dek);
  final ReCipherReport? report;
  if (context != null && visible()) {
    report = await _runWithProgress(
      context,
      operation,
      logger,
      backend: backend,
      from: .plaintext,
      to: cipher,
      finishIfDismissed: true,
    );
  } else {
    try {
      report = await CloudReCipher(
        backend,
        logger,
      ).run(operation, from: .plaintext, to: cipher);
    } catch (_) {
      return false;
    }
  }
  if (report == null) return false;
  if (report.failed > 0) {
    if (visible()) {
      toast.error(message: l10n.sync.keyEncryptPartial(failed: report.failed));
    }
    return false;
  }
  if (visible()) {
    toast.success(message: l10n.sync.keyCloudEncrypted(report: report));
  }
  return true;
}

enum _DecryptedChoice { turnOff, encrypt }

Future<bool> resolveDecryptedRemote({
  bool Function()? canPrompt,
  required SyncOperation operation,
  required BuildContext context,
  required WidgetRef ref,
  required IRemoteSyncBackend backend,
}) async {
  final logger = ref.read(syncLoggerProvider);
  final id = backend.persistentBackendId;
  final keyfile = SyncKeyManager.cachedKeyfile();
  final dek = await SyncKeyManager.loadDek();
  final remoteKeyfile = await SyncKeyManager.readRemoteKeyfile(backend);
  final remoteClaimed =
      remoteKeyfile != null &&
      keyfile != null &&
      keyfile.saltB64 == remoteKeyfile.saltB64 &&
      keyfile.wrappedDekB64 == remoteKeyfile.wrappedDekB64;
  if (!context.mounted || canPrompt?.call() == false) return false;
  final choice = await MAlert.show<_DecryptedChoice>(
    context,
    title: l10n.sync.keyRemoteDecryptedTitle,
    message: l10n.sync.keyRemoteDecryptedMessage,
    icon: LucideIcons.lockKeyholeOpen,
    actionsLayout: .vertical,
    actions: [
      if (keyfile != null && dek != null)
        MAction(
          label: l10n.sync.keyRemoteDecryptedEncrypt,
          role: .confirm,
          value: .encrypt,
          isPrimary: true,
        ),
      if (!remoteClaimed)
        MAction(
          label: l10n.sync.keyRemoteDecryptedTurnOff,
          value: .turnOff,
          isDestructive: true,
        ),
      MAction(label: l10n.sync.keyNotNow, role: .cancel),
    ],
  );
  SyncKeyManager.markKeyConflict(id);
  if (!context.mounted || canPrompt?.call() == false) return false;
  switch (choice) {
    case null:
      return false;
    case .turnOff:
      if (!await AppAuth.verify(context, .syncKeyDisable)) return false;
      await SyncKeyManager.clearDek();
      if (context.mounted) ref.invalidate(syncDekControllerProvider);
      toast.success(message: l10n.sync.keyEncryptionOff);
      return true;
    case .encrypt:
      final entered = await MAlert.prompt(
        context,
        title: l10n.sync.keyRemoteDecryptedEncrypt,
        hintText: l10n.sync.keyGuardHint,
        confirmLabel: l10n.sync.keyContinue,
        obscureText: true,
        barrierDismissible: false,
        validator: (value) => value.isEmpty ? l10n.sync.keyNeedPassword : null,
        onSubmit: (passphrase) async {
          try {
            final unwrapped = await SyncKeyManager.unwrapDek(
              keyfile: keyfile!,
              passphrase: passphrase,
            );
            return listEquals(unwrapped, dek) ? null : l10n.sync.keyGuardWrong;
          } catch (_) {
            return l10n.sync.keyGuardWrong;
          }
        },
      );
      if (entered == null || !context.mounted || canPrompt?.call() == false) {
        return false;
      }
      try {
        final claimed = await RemoteLease.protect(backend, () async {
          if (!context.mounted || canPrompt?.call() == false) return false;
          if (remoteClaimed) {
            final current = await SyncKeyManager.readRemoteKeyfile(backend);
            if (current == null ||
                current.saltB64 != keyfile.saltB64 ||
                current.wrappedDekB64 != keyfile.wrappedDekB64) {
              throw SyncKeyConflictException(l10n.sync.errKeyConflict);
            }
          } else if (!await SyncKeyManager.claimRemoteKeyfile(
            backend,
            keyfile!,
          )) {
            throw SyncKeyConflictException(l10n.sync.errKeyConflict);
          }
          return true;
        }, logger: logger);
        if (!claimed) return false;
      } catch (e) {
        if (context.mounted && canPrompt?.call() != false) {
          toast.error(message: l10n.sync.keyWriteFailed(error: '$e'));
        }
        return false;
      }
      final converted = await _encryptCloud(
        context.mounted ? context : null,
        operation,
        logger,
        backend,
        dek!,
        canPrompt: canPrompt,
      );
      if (!converted) return false;
      if (id != null) await SyncKeyManager.clearPendingUpload(id);
      SyncKeyManager.clearKeyConflict(id);
      return true;
  }
}

enum _AdoptOutcome { unlocked, cancelled, reset }

Future<_AdoptOutcome> _adoptRemoteKey({
  required Set<String> configured,
  required BuildContext context,
  required WidgetRef ref,
  required IRemoteSyncBackend backend,
  required SyncKeyfile keyfile,
  required String passphrase,
}) async {
  List<int>? unwrapped;
  try {
    unwrapped = await SyncKeyManager.unwrapDek(
      keyfile: keyfile,
      passphrase: passphrase,
    );
  } catch (_) {
    unwrapped = null;
  }

  if (unwrapped != null) {
    Uint8List? manifestBytes;
    try {
      manifestBytes = await backend.readObject(SyncKeys.manifestPath);
    } catch (e) {
      if (context.mounted) {
        toast.error(message: l10n.sync.keyRemoteProbeFailed(error: '$e'));
      }
      return .cancelled;
    }
    var usable = true;
    if (manifestBytes != null && SyncCipher.isCipherText(manifestBytes)) {
      try {
        await SyncCipher.withKey(unwrapped).decode(manifestBytes);
      } catch (_) {
        usable = false;
      }
    }
    if (usable) {
      await SyncKeyManager.installKey(
        dek: unwrapped,
        keyfile: keyfile,
        backendId: backend.persistentBackendId,
        configured: configured,
      );
      if (context.mounted) ref.invalidate(syncDekControllerProvider);
      if (context.mounted) toast.success(message: l10n.sync.keyUnlocked);
      return .unlocked;
    }
  }

  if (!context.mounted) return .cancelled;
  final wantsReset = await MAlert.confirm(
    context,
    title: l10n.sync.keyRemoteMismatchTitle,
    message: l10n.sync.keyRemoteMismatchMessage,
    confirmLabel: l10n.sync.keyResetAction,
    barrierDismissible: false,
  );
  if (!wantsReset || !context.mounted) return .cancelled;
  return await confirmRemoteReset(context) ? .reset : .cancelled;
}

Future<bool> confirmRemoteReset(BuildContext context) {
  return MAlert.confirm(
    context,
    title: l10n.sync.keyResetTitle,
    message: l10n.sync.keyResetMessage,
    icon: LucideIcons.rotateCcw,
    isDestructive: true,
    confirmLabel: l10n.sync.keyResetConfirm,
    barrierDismissible: false,
  );
}

Future<bool> resetRemote({
  bool Function()? canPrompt,
  required SyncOperation operation,
  required BuildContext context,
  required WidgetRef ref,
  required IRemoteSyncBackend backend,
  required String? passphrase,
}) async {
  if (!await AppAuth.verify(context, .syncCloudReset) || !context.mounted) {
    return false;
  }
  final logger = ref.read(syncLoggerProvider);
  final configured = await ref.read(configuredCloudBackendIdsProvider.future);
  if (!context.mounted || canPrompt?.call() == false) return false;
  final result = await showKeyProgress<RemoteWipeReport>(
    context,
    title: l10n.sync.keyWiping,
    start: (onProgress) => RemoteWipe.run(
      backend,
      logger: logger,
      operation: operation,
      passphrase: passphrase,
      configured: configured,
      onProgress: onProgress,
    ),
  );
  if (context.mounted) ref.invalidate(syncDekControllerProvider);
  final report = result?.value;
  if (report == null) {
    toast.error(message: l10n.sync.keyWipeFailed(error: '${result?.error}'));
    return false;
  }
  if (report.failed > 0) {
    toast.error(message: l10n.sync.keyWipePartial(failed: report.failed));
  } else {
    toast.success(message: l10n.sync.keyWiped(count: report.deleted));
  }
  return true;
}

Future<bool> _remoteExists(IRemoteSyncBackend backend) async {
  try {
    return await backend.readObject(SyncKeys.manifestPath) != null;
  } catch (_) {
    return true;
  }
}

Future<ReCipherReport?> _runWithProgress(
  BuildContext context,
  SyncOperation operation,
  SyncLogger logger, {
  required IRemoteSyncBackend backend,
  required SyncCipher from,
  required SyncCipher to,
  bool finishIfDismissed = false,
}) async {
  final result = await showKeyProgress<ReCipherReport?>(
    context,
    title: l10n.sync.keyProcessing,
    finishIfDismissed: finishIfDismissed,
    start: (onProgress) => CloudReCipher(
      backend,
      logger,
    ).run(operation, from: from, to: to, onProgress: onProgress),
  );

  if (result == null) return null;
  if (result.error != null) {
    if (context.mounted) {
      toast.error(
        message: l10n.sync.keyReCipherFailed(error: '${result.error}'),
      );
    }
    return null;
  }
  if (result.value == null) {
    if (context.mounted) toast.info(message: l10n.sync.keyRemoteEmpty);
  }
  return result.value;
}

@visibleForTesting
Future<({T? value, String? error})?> showKeyProgress<T>(
  BuildContext context, {
  required String title,
  required Future<T> Function(ReCipherProgress onProgress) start,
  bool finishIfDismissed = false,
}) async {
  Future<({T? value, String? error})> run(ReCipherProgress progress) async {
    try {
      return (value: await start(progress), error: null);
    } catch (error) {
      return (
        value: null,
        error: error is SyncException ? error.message : error.toString(),
      );
    }
  }

  Future<({T? value, String? error})>? work;
  late final MProgressHandle<({T? value, String? error})> handle;
  handle = MAlert.progress(
    context,
    title: title,
    label: '0 / ? · ${l10n.sync.keyPreparing}',
    onShown: () {
      work = run(
        (done, total, label) => handle.update(
          value: total == 0 ? null : done / total,
          label: '$done / ${total == 0 ? '?' : total} · $label',
        ),
      );
      unawaited(work!.then(handle.close));
    },
  );
  final result = await handle.result;
  if (result != null) return result;
  if (work != null) return await work;
  if (finishIfDismissed) return run((_, _, _) {});
  return null;
}
