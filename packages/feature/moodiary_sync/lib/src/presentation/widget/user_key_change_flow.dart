import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_sync/src/application/re_cipher.dart';
import 'package:moodiary_sync/src/application/remote_wipe.dart';
import 'package:moodiary_sync/src/application/user_key_controller.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';
import 'package:moodiary_sync/src/data/sync_key_manager.dart';

import '../../application/cloud_key_service.dart';
import '../../application/sync_operation_guard.dart';
import '../../data/cloud_state.dart';
import 'user_key_tile.dart';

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

  try {
    if (!backendReady) throw backend.notReadyError;
    if (configured.contains('!') && target == null) {
      throw SyncException(l10n.sync.cloudOptions);
    }
    final service = CloudKeyService(
      backend,
      operation,
      logger,
      configured: configured,
    );
    final cloud = await service.read();
    cloud.requireReady();
    if (dek != null && target != null) {
      await service.changePassword(target, observed: cloud);
      if (context.mounted) toast.success(message: l10n.sync.keyChanged);
      return true;
    }
    if (!context.mounted) return false;
    if (dek == null) {
      if (!await MAlert.confirm(
        context,
        title: l10n.sync.keyEncryptCloudTitle,
        message: l10n.sync.keyEncryptCloudMessage,
        confirmLabel: l10n.sync.keyContinue,
      )) {
        return false;
      }
    } else {
      if (!await confirmDisable(context)) return false;
    }
    if (!context.mounted) return false;
    return await convertCloud(
      context,
      ref,
      service,
      disable: target == null,
      observed: cloud,
      password: target,
    );
  } on SyncException catch (e) {
    if (context.mounted) toast.error(message: e.message);
    return false;
  }
}

Future<bool> confirmDisable(BuildContext context) async {
  if (!await MAlert.confirm(
        context,
        title: l10n.sync.keyDecryptTitle,
        message: l10n.sync.keyDecryptMessage,
        confirmLabel: l10n.sync.keyContinue,
      ) ||
      !context.mounted) {
    return false;
  }
  return AppAuth.verify(context, .syncKeyDisable);
}

Future<bool> convertCloud(
  BuildContext context,
  WidgetRef ref,
  CloudKeyService service, {
  bool disable = false,
  bool upgrade = false,
  required CloudState observed,
  VoidCallback? onCleanupIncomplete,
  String? password,
}) async {
  if (!disable &&
      password == null &&
      (upgrade || observed.envelope?.keyId == null) &&
      await upgradeNeedsPassword(observed)) {
    if (!context.mounted) return false;
    password = await promptLocalPassword(context);
    if (password == null) return false;
  }
  if (!context.mounted) return false;
  var paused = false;
  final result = await showKeyProgress<ReCipherReport>(
    context,
    title: l10n.sync.keyProcessing,
    onPause: () {
      paused = true;
      service.pause();
    },
    start: (progress) => disable
        ? service.disable(observed, progress: progress)
        : upgrade
        ? service.upgrade(observed, password: password, progress: progress)
        : service.enable(observed, password: password, progress: progress),
  );
  if (!context.mounted) return false;
  ref.invalidate(cloudStatusProvider);
  if (paused) return false;
  final report = result?.value;
  if (report == null) {
    toast.error(
      message: l10n.sync.keyReCipherFailed(
        error: result?.error ?? l10n.sync.warnStopped,
      ),
    );
    return false;
  }
  if (report.failed > 0) {
    final title = disable
        ? l10n.sync.keyDecryptPartial(failed: report.failed)
        : l10n.sync.keyEncryptPartial(failed: report.failed);
    final target = await service.read();
    if (!context.mounted) return false;
    if (target.kind == .enable ||
        target.kind == .disable ||
        target.kind == .upgrade) {
      await offerCloudReset(
        context: context,
        ref: ref,
        operation: service.operation,
        backend: service.backend,
        target: target,
        title: title,
      );
    } else {
      toast.error(message: title);
    }
    return false;
  }
  final completed = upgrade
      ? l10n.sync.cloudDone
      : disable
      ? l10n.sync.keyEncryptionOff
      : l10n.sync.keyEncryptionOn;
  if (report.cleanupIncomplete && onCleanupIncomplete != null) {
    onCleanupIncomplete();
  } else if (report.cleanupIncomplete) {
    toast.info(message: '$completed · ${l10n.sync.cloudCleanup}');
  } else {
    toast.success(message: completed);
  }
  return true;
}

Future<bool> offerUpgrade(
  BuildContext context,
  WidgetRef ref,
  CloudKeyService service,
  CloudState cloud, {
  VoidCallback? onCleanupIncomplete,
}) async {
  if (cloud.kind == CloudKind.legacy) {
    final mf = cloud.manifest!;
    final count =
        mf.entries.values.where((e) => !e.deleted).length +
        mf.referencedMedia().length;
    if (!await MAlert.confirm(
      context,
      title: cloud.message,
      message: '${l10n.sync.cloudGuide(count: count)}\n${l10n.sync.cloudOther}',
      confirmLabel: l10n.sync.cloudStart,
      cancelLabel: l10n.sync.cloudLater,
    )) {
      return false;
    }
  }
  if (!context.mounted) return false;
  return convertCloud(
    context,
    ref,
    service,
    upgrade: true,
    observed: cloud,
    onCleanupIncomplete: onCleanupIncomplete,
  );
}

Future<String?> promptLocalPassword(BuildContext context) async {
  final value = await MAlert.prompt(
    context,
    title: l10n.sync.cloudWrap,
    obscureText: true,
    validator: (v) => v.trim().isEmpty ? l10n.sync.keyNeedPassword : null,
  );
  return value?.trim();
}

Future<bool> confirmRemoteReset(BuildContext context, {String? title}) {
  return MAlert.confirm(
    context,
    title: title ?? l10n.sync.keyResetTitle,
    message: l10n.sync.keyResetMessage,
    icon: LucideIcons.rotateCcw,
    isDestructive: true,
    confirmLabel: l10n.sync.keyResetConfirm,
    barrierDismissible: false,
  );
}

Future<bool> resetRemote({
  required CloudState target,
  bool Function()? canPrompt,
  required SyncOperation operation,
  required BuildContext context,
  required WidgetRef ref,
  required IRemoteSyncBackend backend,
  required String? passphrase,
  bool useLocal = false,
}) async {
  if (!await AppAuth.verify(context, .syncCloudReset) || !context.mounted) {
    return false;
  }
  if (useLocal && await resetKeepNeedsPassword(target)) {
    if (!context.mounted) return false;
    passphrase = await promptLocalPassword(context);
    if (passphrase == null) return false;
  }
  if (!context.mounted || canPrompt?.call() == false) return false;
  final logger = ref.read(syncLoggerProvider);
  final configured = await ref.read(configuredCloudBackendIdsProvider.future);
  if (!context.mounted || canPrompt?.call() == false) return false;
  final service = CloudKeyService(
    backend,
    operation,
    logger,
    configured: configured,
  );
  final result = await showKeyProgress<RemoteWipeReport>(
    context,
    title: l10n.sync.keyWiping,
    start: (onProgress) => service.reset(
      target,
      useLocal
          ? .keep
          : passphrase == null
          ? .plain
          : .rotate,
      password: passphrase,
      progress: onProgress,
    ),
  );
  if (context.mounted) ref.invalidate(cloudStatusProvider);
  final report = result?.value;
  if (report == null) {
    toast.error(message: l10n.sync.keyWipeFailed(error: '${result?.error}'));
    return false;
  }
  if (report.failed > 0) {
    toast.error(message: l10n.sync.keyWipePartial(failed: report.failed));
    return false;
  } else {
    toast.success(message: l10n.sync.keyWiped(count: report.deleted));
  }
  return true;
}

@visibleForTesting
Future<({T? value, String? error})?> showKeyProgress<T>(
  BuildContext context, {
  required String title,
  required Future<T> Function(ReCipherProgress onProgress) start,
  bool finishIfDismissed = false,
  void Function()? onPause,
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
    pauseLabel: onPause == null ? null : l10n.sync.cloudPause,
    onPause: onPause,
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
