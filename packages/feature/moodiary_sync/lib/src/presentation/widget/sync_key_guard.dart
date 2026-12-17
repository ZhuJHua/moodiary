import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_sync/src/application/user_key_controller.dart';
import 'package:moodiary_sync/src/data/codec.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';
import 'package:moodiary_sync/src/data/sync_key_manager.dart';
import 'package:moodiary_sync/src/presentation/widget/user_key_change_flow.dart';
import 'package:moodiary_sync/src/presentation/widget/user_key_tile.dart';

import '../../application/sync_operation_guard.dart';
import '../../data/cloud_state.dart';
import '../../data/remote_lease.dart';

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

  final CloudState state;
  try {
    state = await CloudStateClassifier.read(backend, timeout: manifestTimeout);
  } on TimeoutException catch (e) {
    throw SyncException(e.toString(), kind: .network);
  }
  if (!context.mounted || canPrompt?.call() == false) return false;
  final id = backend.persistentBackendId;
  if (state.ready) {
    if (state.needsLocalPassword) {
      final password = await promptLocalPassword(context);
      if (password == null) return false;
      final dek = (await SyncKeyManager.loadDek())!;
      final file = await SyncKeyManager.wrapDek(dek: dek, passphrase: password);
      if (!context.mounted || canPrompt?.call() == false) return false;
      await RemoteLease.protect(backend, () async {
        final current = await CloudStateClassifier.read(backend);
        if (!state.sameSnapshot(current) || current.kind != state.kind) {
          throw SyncException(l10n.sync.errManifestRace, kind: .manifestRace);
        }
        await SyncKeyManager.publishEnvelope(backend, current, file);
        SyncKeyManager.remember(id, file.toBytes());
        if (id != null) await SyncKeyManager.clearPendingUpload(id);
      }, logger: ref.read(syncLoggerProvider));
    }
    SyncKeyManager.clearKeyConflict(id);
    if (id != null) SyncKeyManager.setConversion(id, false);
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
        operation,
        backend,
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
          await SyncKeyManager.clearDek();
          if (context.mounted) ref.invalidate(cloudStatusProvider);
          return true;
        }
        if (!await confirmDisable(context) || !context.mounted) return false;
      }
      return convertCloud(
        context,
        ref,
        operation,
        backend,
        disable: !choice,
        observed: state,
        configured: configured,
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

  SyncKeyManager.markKeyConflict(backend.persistentBackendId);

  if (!context.mounted || canPrompt?.call() == false) return false;
  List<int>? unwrappedDek;
  var forgot = false;
  String? resetReason;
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
        final dek = await SyncKeyManager.unwrapDek(
          keyfile: keyfile,
          passphrase: passphrase,
        );
        unwrappedDek = dek;
        return null;
      } on SyncKeyConflictException {
        SyncKeyManager.markKeyConflict(id);
        resetReason = l10n.sync.errKeyConflict;
        return null;
      } on SyncException catch (e) {
        return e.message;
      } catch (_) {
        return l10n.sync.keyGuardWrong;
      }
    },
  );
  if (resetReason case final reason?) return reset(title: reason);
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
  if (entered == null || unwrappedDek == null) return false;

  final dek = unwrappedDek!;
  final local = keyfile.upgrade(await SyncKeyManager.keyId(dek));
  final current = await CloudStateClassifier.read(
    backend,
    cipher: SyncCipher.withKey(dek),
    verified: keyfile,
  );
  if (!context.mounted || canPrompt?.call() == false) return false;
  if (!listEquals(current.keys, state.keys)) return restart();
  if (current.kind == .conflict ||
      current.kind == .invalidState ||
      current.kind == .corrupt) {
    return offerCloudReset(
      context: context,
      ref: ref,
      operation: operation,
      backend: backend,
      target: current,
      title: current.message,
      canPrompt: canPrompt,
    );
  }
  if (!current.ready &&
      !const {
        CloudKind.legacy,
        CloudKind.ambiguous,
        CloudKind.upgrade,
        CloudKind.enable,
        CloudKind.disable,
      }.contains(current.kind)) {
    return restart();
  }
  await SyncKeyManager.installKey(
    dek: dek,
    keyfile: local,
    backendId: backend.persistentBackendId,
    configured: configured,
  );
  if (context.mounted) ref.invalidate(cloudStatusProvider);
  toast.success(message: l10n.sync.keyConfigured);
  if (!context.mounted) return false;
  return (await CloudStateClassifier.read(backend)).ready;
}
