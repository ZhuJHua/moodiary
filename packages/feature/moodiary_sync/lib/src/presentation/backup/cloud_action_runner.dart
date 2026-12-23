import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../../application/cloud_key_service.dart';
import '../../application/re_cipher.dart';
import '../../application/sync_operation_guard.dart';
import '../../application/sync_stats_controller.dart';
import '../../application/user_key_controller.dart';
import '../../data/cloud_state.dart';
import '../../data/sync.dart';
import '../../data/sync_data_providers.dart';
import '../../data/sync_key_manager.dart';
import 'user_key_change_flow.dart';

Future<bool> _withService(
  BuildContext context,
  WidgetRef ref,
  Future<bool> Function(CloudKeyService) run, {
  SyncOperation? operation,
}) async {
  final guard = ref.read(syncOperationGuardProvider);
  final active = operation ?? guard.tryAcquire();
  if (active == null) {
    toast.info(message: l10n.sync.statusRunning);
    return false;
  }
  active.checkActive(guard);
  try {
    final service = CloudKeyService(
      ref.read(activeSyncBackendProvider),
      active,
      ref.read(syncLoggerProvider),
      configured: await ref.read(configuredCloudBackendIdsProvider.future),
    );
    return context.mounted && await run(service);
  } on CloudChangedException {
    toast.info(message: l10n.sync.cloudChanged);
  } on SyncException catch (error) {
    toast.error(message: error.message);
  } catch (error) {
    toast.error(message: l10n.sync.keyWriteFailed(error: '$error'));
  } finally {
    if (operation == null) active.release();
    if (context.mounted) {
      ref.invalidate(cloudStatusProvider);
      ref.invalidate(syncStatsProvider);
    }
  }
  return false;
}

Future<bool> changeCloudPassword(
  BuildContext context,
  WidgetRef ref,
  CloudState state,
) => _withService(context, ref, (service) async {
  if (!await AppAuth.verify(context, .syncKeyChange) || !context.mounted) {
    return false;
  }
  final password = await promptLocalPassword(context, change: true);
  if (password == null || !context.mounted) return false;
  await service.changePassword(password, observed: state);
  toast.success(message: l10n.sync.keyChanged);
  return true;
});

Future<bool> runCloudAction(
  BuildContext context,
  WidgetRef ref,
  CloudState state,
  CloudAction action, {
  SyncOperation? operation,
  bool Function()? canPrompt,
}) => _withService(
  context,
  ref,
  (service) => _run(
    context,
    service,
    state,
    action,
    canPrompt: canPrompt,
    manual: operation != null,
  ),
  operation: operation,
);

Future<bool> _run(
  BuildContext context,
  CloudKeyService service,
  CloudState state,
  CloudAction action, {
  bool Function()? canPrompt,
  bool manual = false,
}) async {
  final hasDek = await SyncKeyManager.loadDek() != null;
  if (!context.mounted || canPrompt?.call() == false) return false;
  CloudResetChoice? reset;
  if (action == .reset) {
    final keepNeedsPassword = hasDek && await resetKeepNeedsPassword(state);
    if (!context.mounted) return false;
    reset = await promptCloudReset(
      context,
      hasDek: hasDek,
      keepNeedsPassword: keepNeedsPassword,
      warnRotation: service.configured.length > 1,
    );
    if (reset == null) return false;
  }
  final requirements = requirementsFor(
    action,
    hasDek: hasDek,
    resetKey: reset?.key,
    needsPassword: action == .upgrade && await upgradeNeedsPassword(state),
  );
  if (!context.mounted) return false;
  if (reset == null &&
      requirements.confirm != .none &&
      !await _confirm(context, state, action, requirements)) {
    return false;
  }
  if (!context.mounted) return false;
  if (requirements.appAuth &&
      !await AppAuth.verify(
        context,
        action == .reset ? .syncCloudReset : .syncKeyDisable,
      )) {
    return false;
  }
  if (!context.mounted) return false;

  String? password = reset?.password;
  final missingWrapper =
      action == .enable &&
      hasDek &&
      state.envelope?.keyId == null &&
      await upgradeNeedsPassword(state);
  if (!context.mounted) return false;
  if (reset == null &&
      (requirements.password == .newPassword || missingWrapper)) {
    password = await promptLocalPassword(context);
    if (password == null) return false;
  }
  if (!context.mounted || canPrompt?.call() == false) return false;
  switch (action) {
    case .unlock:
      switch (await _promptUnlock(context, service, state, hasDek)) {
        case .installed:
          toast.success(message: l10n.sync.keyConfigured);
        case null || .wrongPassword:
          return false;
        case .conflict:
          final current = await service.read();
          if (!context.mounted) return false;
          final actions = actionsFor(current, hasDek: hasDek);
          if (!actions.contains(CloudAction.unlock)) {
            throw CloudChangedException();
          }
          final next = await MAlert.show<CloudAction>(
            context,
            title: l10n.sync.errKeyConflict,
            showCloseButton: true,
            actions: [
              MAction(label: l10n.sync.cloudAdopt, value: .unlock),
              if (actions.contains(CloudAction.reset))
                MAction(
                  label: l10n.sync.keyResetAction,
                  value: .reset,
                  isDestructive: true,
                ),
            ],
          );
          if (next == null || !context.mounted) return false;
          return _run(context, service, current, next);
      }
    case .turnOffLocal:
      await service.turnOffLocal(state);
      toast.success(message: l10n.sync.keyEncryptionOff);
    case .publishWrapper:
      await service.publishWrapper(state, password!);
      if (!manual) toast.success(message: l10n.sync.keySaved);
    case .reset:
      final report = await showKeyProgress(
        context,
        title: l10n.sync.keyWiping,
        start: (progress) => service.reset(
          state,
          reset!.key,
          password: password,
          progress: progress,
        ),
      );
      if (report == null) return false;
      if (report.failed > 0) {
        toast.error(message: l10n.sync.keyWipePartial(failed: report.failed));
        return false;
      }
      toast.success(message: l10n.sync.keyWiped(count: report.deleted));
    case .upgrade || .enable || .disable:
      final report = await showKeyProgress<ReCipherReport>(
        context,
        title: l10n.sync.keyProcessing,
        onPause: service.pause,
        start: (progress) => switch (action) {
          .upgrade => service.upgrade(
            state,
            password: password,
            progress: progress,
          ),
          .disable => service.disable(state, progress: progress),
          _ => service.enable(state, password: password, progress: progress),
        },
      );
      if (report == null) return false;
      if (report.failed > 0) {
        final current = await service.read();
        if (!context.mounted) return false;
        if (!actionsFor(current, hasDek: true).contains(action)) {
          throw CloudChangedException();
        }
        final next = await MAlert.show<CloudAction>(
          context,
          icon: LucideIcons.triangleAlert,
          title: switch (action) {
            .upgrade => l10n.sync.cloudUpgradeTitle,
            .disable => l10n.sync.cloudDisableTitle,
            _ => l10n.sync.cloudEnableTitle,
          },
          message: l10n.sync.cloudPartial(failed: report.failed),
          actions: [
            MAction(label: l10n.sync.cloudLater, role: .cancel),
            MAction(label: l10n.common.retry, value: action, isPrimary: true),
          ],
        );
        if (next == null || !context.mounted) return false;
        return _run(context, service, current, next);
      }
      final message = switch (action) {
        .upgrade => l10n.sync.cloudDone,
        .disable => l10n.sync.keyEncryptionOff,
        _ => l10n.sync.keyEncryptionOn,
      };
      if (report.cleanupIncomplete) {
        toast.info(message: '$message · ${l10n.sync.cloudCleanup}');
      } else {
        toast.success(message: message);
      }
  }
  return true;
}

Future<bool> _confirm(
  BuildContext context,
  CloudState state,
  CloudAction action,
  CloudRequirements requirements,
) {
  if (requirements.confirm == .intro) {
    if (state.kind != .legacy) return Future.value(true);
    final manifest = state.manifest!;
    final count =
        manifest.entries.values.where((entry) => !entry.deleted).length +
        manifest.referencedMedia().length;
    return MAlert.confirm(
      context,
      icon: LucideIcons.shieldCheck,
      title: l10n.sync.cloudUpgradeIntro,
      message:
          '${l10n.sync.cloudGuide(count: count)}\n\n${l10n.sync.cloudOther}',
      confirmLabel: l10n.sync.cloudStart,
      cancelLabel: l10n.sync.cloudLater,
    );
  }
  final (icon, title, message) = switch (action) {
    .enable => (
      LucideIcons.lock,
      l10n.sync.keyEncryptCloudTitle,
      l10n.sync.keyEncryptCloudMessage,
    ),
    .disable => (
      LucideIcons.shieldOff,
      l10n.sync.keyDecryptTitle,
      l10n.sync.keyDecryptMessage,
    ),
    .turnOffLocal => (
      null,
      l10n.sync.keyRemoteDecryptedTurnOff,
      l10n.sync.keyLocalOffMessage,
    ),
    _ => throw StateError(action.name),
  };
  return MAlert.confirm(
    context,
    icon: icon,
    title: title,
    message: message,
    isDestructive: requirements.destructive,
    confirmLabel: l10n.sync.keyContinue,
  );
}

Future<UnlockResult?> _promptUnlock(
  BuildContext context,
  CloudKeyService service,
  CloudState state,
  bool hasDek,
) async {
  late AsyncValue<UnlockResult> result;
  final submitted = await MAlert.prompt(
    context,
    icon: LucideIcons.lock,
    title: l10n.sync.keyGuardTitle,
    message: hasDek
        ? l10n.sync.keyGuardMessageMismatch
        : l10n.sync.keyGuardMessage,
    hintText: l10n.sync.keyGuardHint,
    confirmLabel: l10n.sync.keyGuardConfirm,
    obscureText: true,
    validator: (v) => v.isEmpty ? l10n.sync.keyNeedPassword : null,
    onSubmit: (password) async {
      result = await AsyncValue.guard(() => service.unlock(state, password));
      return result.value == .wrongPassword
          ? l10n.sync.errWrongKeyPassword
          : null;
    },
  );
  if (submitted == null) return null;
  if (result.hasError) {
    Error.throwWithStackTrace(result.error!, result.stackTrace!);
  }
  return result.value;
}
