import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_sync/src/application/user_key_controller.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';
import 'package:moodiary_sync/src/data/sync_key_manager.dart';
import 'package:moodiary_sync/src/presentation/widget/user_key_change_flow.dart';
import 'package:moodiary_sync/src/presentation/widget/user_key_tile.dart';

import '../../application/cloud_key_service.dart';
import '../../application/sync_operation_guard.dart';
import '../../data/cloud_state.dart';

Future<bool> ensureSyncKeyReady({
  required SyncOperation operation,
  required BuildContext context,
  required WidgetRef ref,
  required IRemoteSyncBackend backend,
  bool Function()? canPrompt,
  Duration? manifestTimeout,
  VoidCallback? onCleanupIncomplete,
}) async {
  operation.checkActive();
  final configured = await ref.read(configuredCloudBackendIdsProvider.future);
  if (!await backend.isReady()) return true;

  late final service = CloudKeyService(
    backend,
    operation,
    ref.read(syncLoggerProvider),
    configured: configured,
  );
  final CloudState state;
  try {
    state = await CloudStateClassifier.read(backend, timeout: manifestTimeout);
  } on TimeoutException catch (e) {
    throw SyncException(e.toString(), kind: .network);
  }
  if (!context.mounted || canPrompt?.call() == false) return false;
  if (state.ready) {
    if (state.needsLocalPassword) {
      final password = await promptLocalPassword(context);
      if (password == null) return false;
      if (!context.mounted || canPrompt?.call() == false) return false;
      await service.publishWrapper(state, password);
    }
    return true;
  }
  final hasLocalKey = await SyncKeyManager.loadDek() != null;
  if (!context.mounted) return false;
  Future<bool> reset({required String title}) => offerCloudReset(
    context: context,
    ref: ref,
    operation: operation,
    backend: backend,
    target: state,
    title: title,
    canPrompt: canPrompt,
  );
  Future<bool> restart() async {
    if (!context.mounted || canPrompt?.call() == false) return false;
    return ensureSyncKeyReady(
      operation: operation,
      context: context,
      ref: ref,
      backend: backend,
      canPrompt: canPrompt,
      manifestTimeout: manifestTimeout,
      onCleanupIncomplete: onCleanupIncomplete,
    );
  }

  switch (state.kind) {
    case .legacy || .upgrade:
      return offerUpgrade(
        context,
        ref,
        service,
        state,
        onCleanupIncomplete: onCleanupIncomplete,
      );
    case .update || .recovery:
      toast.info(message: state.message);
      return false;
    case .ambiguous || .downgrade || .enable || .disable:
      final choice = await MAlert.show<bool>(
        context,
        title: state.message,
        showCloseButton: true,
        actions: [
          if (state.kind != .disable)
            MAction(label: l10n.sync.keyRemoteDecryptedEncrypt, value: true),
          if (state.kind != .enable)
            MAction(
              label: state.kind == .downgrade
                  ? l10n.sync.keyRemoteDecryptedTurnOff
                  : l10n.sync.cloudDisable,
              value: false,
              isDestructive: true,
            ),
        ],
      );
      if (choice == null || !context.mounted) return false;
      if (!choice) {
        if (configured.contains('!')) {
          toast.error(message: l10n.sync.cloudOptions);
          return false;
        }
        if (state.kind == .downgrade) {
          if (!await AppAuth.verify(context, .syncKeyDisable)) return false;
          await service.turnOffLocal(state);
          if (context.mounted) ref.invalidate(cloudStatusProvider);
          return true;
        }
        if (!await confirmDisable(context) || !context.mounted) return false;
      }
      return convertCloud(
        context,
        ref,
        service,
        disable: !choice,
        observed: state,
        onCleanupIncomplete: onCleanupIncomplete,
      );
    case .wipe || .invalidState || .corrupt || .lostIndex:
      return reset(title: state.message);
    case .conflict:
      if (hasLocalKey) {
        if (state.envelope == null ||
            state.envelope!.plaintext ||
            state.envelope!.needsRecovery) {
          return reset(title: state.message);
        }
        final adopt = await MAlert.show<bool>(
          context,
          title: l10n.sync.errKeyConflict,
          message: l10n.sync.keyGuardMessageMismatch,
          showCloseButton: true,
          actions: [
            MAction(label: l10n.sync.cloudAdopt, value: true),
            MAction(
              label: l10n.sync.cloudLocal,
              value: false,
              isDestructive: true,
            ),
          ],
        );
        if (adopt == null || !context.mounted || canPrompt?.call() == false) {
          return false;
        }
        if (!adopt) {
          return resetRemote(
            target: state,
            context: context,
            operation: operation,
            ref: ref,
            backend: backend,
            passphrase: null,
            useLocal: true,
            canPrompt: canPrompt,
          );
        }
      }
    default:
      break;
  }
  final keyfile = state.envelope?.plaintext == false ? state.envelope : null;
  if (keyfile == null) {
    if (!context.mounted || canPrompt?.call() == false) return false;
    final reset = await MAlert.confirm(
      context,
      title: l10n.sync.keyMissingTitle,
      message: l10n.sync.keyGuardMissing,
      icon: LucideIcons.triangleAlert,
      isDestructive: true,
      confirmLabel: l10n.sync.keyResetAction,
    );
    if (reset && context.mounted && canPrompt?.call() != false) {
      await resetAndOfferNewKey(
        target: state,
        canPrompt: canPrompt,
        operation: operation,
        context: context,
        ref: ref,
        backend: backend,
      );
    }
    return false;
  }

  if (!context.mounted || canPrompt?.call() == false) return false;
  UnlockResult? result;
  var forgot = false;
  var changed = false;
  final entered = await MAlert.prompt(
    context,
    title: l10n.sync.keyGuardTitle,
    message: hasLocalKey
        ? l10n.sync.keyGuardMessageMismatch
        : l10n.sync.keyGuardMessage,
    hintText: l10n.sync.keyGuardHint,
    confirmLabel: l10n.sync.keyGuardConfirm,
    obscureText: true,
    // keyfile 按 trim 后的 passphrase 生成，改成原文会让带首尾空格的密码解不开
    barrierDismissible: false,
    validator: (value) => value.isEmpty ? l10n.sync.keyNeedPassword : null,
    footer: Builder(
      builder: (ctx) => Align(
        alignment: .centerRight,
        child: MInkWell.fade(
          onTap: () {
            forgot = true;
            Navigator.of(ctx).pop();
          },
          child: Padding(
            padding: const .fromLTRB(8, 6, 2, 6),
            child: Text(
              l10n.sync.keyForgot,
              style: ctx.theme.typography.labelMedium.textMuted,
            ),
          ),
        ),
      ),
    ),
    onSubmit: (passphrase) async {
      try {
        result = await service.unlock(state, passphrase);
        return result == .wrongPassword ? l10n.sync.errWrongKeyPassword : null;
      } on CloudChangedException {
        changed = true;
        return null;
      } on SyncException catch (e) {
        return e.message;
      } catch (_) {
        return l10n.sync.keyGuardWrong;
      }
    },
  );
  if (changed) {
    toast.info(message: l10n.sync.cloudChanged);
    return restart();
  }
  if (result == .conflict) return reset(title: l10n.sync.errKeyConflict);
  if (forgot) {
    if (context.mounted && canPrompt?.call() != false) {
      await resetAndOfferNewKey(
        target: state,
        canPrompt: canPrompt,
        operation: operation,
        context: context,
        ref: ref,
        backend: backend,
      );
    }
    return false;
  }
  if (entered == null || result != .installed) return false;
  if (context.mounted) ref.invalidate(cloudStatusProvider);
  toast.success(message: l10n.sync.keyConfigured);
  if (!context.mounted) return false;
  return (await service.read()).ready;
}
