import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../../application/cloud_key_service.dart';
import '../../application/re_cipher.dart';
import '../../application/sync_operation_guard.dart';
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
    toast.info(message: context.l10n.sync.statusRunning);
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
    if (context.mounted) ref.invalidate(cloudStatusProvider);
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
  ResetKey? resetKey,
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
    resetKey: resetKey,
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
  ResetKey? resetKey,
  bool Function()? canPrompt,
  bool manual = false,
}) async {
  final hasDek = await SyncKeyManager.loadDek() != null;
  if (!context.mounted || canPrompt?.call() == false) return false;
  if (action == .reset && resetKey == null) {
    resetKey = await _chooseResetKey(context, hasDek);
    if (resetKey == null) return false;
  }
  final needsPassword = switch (action) {
    .upgrade => await upgradeNeedsPassword(state),
    .reset when resetKey == .keep => await resetKeepNeedsPassword(state),
    _ => false,
  };
  final requirements = requirementsFor(
    action,
    hasDek: hasDek,
    resetKey: resetKey,
    needsPassword: needsPassword,
  );
  if (!context.mounted) return false;
  if (requirements.confirm != .none &&
      !await _confirm(
        context,
        state,
        action,
        requirements,
        warnRotation: resetKey == .rotate && service.configured.length > 1,
      )) {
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

  String? password;
  final missingWrapper =
      action == .enable &&
      hasDek &&
      state.envelope?.keyId == null &&
      await upgradeNeedsPassword(state);
  if (!context.mounted) return false;
  if (requirements.password != .none || missingWrapper) {
    password = requirements.password == .cloud
        ? await MAlert.prompt(
            context,
            title: context.l10n.sync.keyGuardTitle,
            message: hasDek
                ? context.l10n.sync.keyGuardMessageMismatch
                : context.l10n.sync.keyGuardMessage,
            hintText: context.l10n.sync.keyGuardHint,
            confirmLabel: context.l10n.sync.keyGuardConfirm,
            obscureText: true,
            validator: (v) => v.isEmpty ? l10n.sync.keyNeedPassword : null,
          )
        : await promptLocalPassword(context);
    if (password == null) return false;
  }
  if (!context.mounted || canPrompt?.call() == false) return false;
  switch (action) {
    case .unlock:
      switch (await service.unlock(state, password!)) {
        case .installed:
          toast.success(message: l10n.sync.keyConfigured);
        case .wrongPassword:
          toast.error(message: l10n.sync.errWrongKeyPassword);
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
            title: context.l10n.sync.errKeyConflict,
            showCloseButton: true,
            actions: [
              MAction(label: context.l10n.sync.cloudAdopt, value: .unlock),
              if (actions.contains(CloudAction.reset))
                MAction(
                  label: context.l10n.sync.keyResetAction,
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
        title: context.l10n.sync.keyWiping,
        start: (progress) => service.reset(
          state,
          resetKey!,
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
        title: context.l10n.sync.keyProcessing,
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
          title: action == .disable
              ? context.l10n.sync.keyDecryptPartial(failed: report.failed)
              : context.l10n.sync.keyEncryptPartial(failed: report.failed),
          showCloseButton: true,
          actions: [
            MAction(label: context.l10n.common.retry, value: action),
            MAction(
              label: context.l10n.sync.keyResetAction,
              value: .reset,
              isDestructive: true,
            ),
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
  CloudRequirements requirements, {
  required bool warnRotation,
}) {
  if (requirements.confirm == .intro) {
    final manifest = state.manifest!;
    final count =
        manifest.entries.values.where((entry) => !entry.deleted).length +
        manifest.referencedMedia().length;
    return MAlert.confirm(
      context,
      title: context.l10n.sync.cloudLegacy,
      message:
          '${context.l10n.sync.cloudGuide(count: count)}\n${context.l10n.sync.cloudOther}',
      confirmLabel: context.l10n.sync.cloudStart,
      cancelLabel: context.l10n.sync.cloudLater,
    );
  }
  final (title, message) = switch (action) {
    .enable => (
      context.l10n.sync.keyEncryptCloudTitle,
      context.l10n.sync.keyEncryptCloudMessage,
    ),
    .disable => (
      context.l10n.sync.keyDecryptTitle,
      context.l10n.sync.keyDecryptMessage,
    ),
    .turnOffLocal => (
      context.l10n.sync.keyRemoteDecryptedTurnOff,
      context.l10n.sync.keyLocalOffMessage,
    ),
    .reset => (
      context.l10n.sync.keyResetTitle,
      [
        context.l10n.sync.keyResetMessage,
        if (warnRotation) context.l10n.sync.cloudRotateWarning,
      ].join('\n'),
    ),
    _ => throw StateError(action.name),
  };
  return MAlert.confirm(
    context,
    title: title,
    message: message,
    isDestructive: requirements.destructive,
    confirmLabel: action == .reset
        ? context.l10n.sync.keyResetConfirm
        : context.l10n.sync.keyContinue,
  );
}

Future<ResetKey?> _chooseResetKey(BuildContext context, bool hasDek) {
  final choices = resetKeys(hasDek: hasDek);
  String label(ResetKey key) => switch (key) {
    .keep => context.l10n.sync.cloudLocal,
    .rotate => context.l10n.sync.cloudRotate,
    .plain => context.l10n.sync.cloudResetPlain,
  };
  if (choices.length <= 2) {
    return MAlert.show<ResetKey>(
      context,
      title: context.l10n.sync.keyResetAction,
      showCloseButton: true,
      actions: [
        for (final key in choices) MAction(label: label(key), value: key),
      ],
    );
  }
  return MSheet.show<ResetKey>(
    context,
    builder: (ctx) => MSheetScaffold<ResetKey>(
      title: ctx.l10n.sync.keyResetAction,
      child: Column(
        mainAxisSize: .min,
        children: [
          for (final key in choices)
            MListTile(
              title: label(key),
              onTap: () => Navigator.of(ctx).pop(key),
            ),
        ],
      ),
    ),
  );
}
