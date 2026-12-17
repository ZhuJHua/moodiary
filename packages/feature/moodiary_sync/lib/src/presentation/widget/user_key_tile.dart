import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/src/application/user_key_controller.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';
import 'package:moodiary_sync/src/data/sync_key_manager.dart';
import 'package:moodiary_sync/src/presentation/widget/sync_key_guard.dart';
import 'package:moodiary_sync/src/presentation/widget/user_key_change_flow.dart';

import '../../application/sync_operation_guard.dart';
import '../../data/cloud_state.dart';

enum UserKeySheetMode { off, on, locked, keyfileMissing }

Future<UserKeySheetMode> resolveUserKeySheetMode(
  IRemoteSyncBackend backend,
) async {
  final hasKey = await SyncKeyManager.loadDek() != null;
  if (await backend.isReady()) {
    switch (await SyncKeyManager.probeRemote(backend)) {
      case .locked:
        return .locked;
      case .keyfileMissing:
        return .keyfileMissing;
      case .plaintext || .unlocked || .unknown:
        break;
    }
  }
  return hasKey ? .on : .off;
}

Future<void> showUserKeySheet(
  BuildContext context,
  WidgetRef ref,
  UserKeySheetMode mode,
  IRemoteSyncBackend backend,
) async {
  await MSheet.show<String>(
    context,
    builder: (ctx) => _KeyManageSheet(
      mode: mode,
      onSubmit: (newKey) async {
        if (ref.read(syncOperationGuardProvider).isBusy) {
          toast.info(message: l10n.sync.statusRunning);
          return;
        }
        Navigator.of(ctx).pop();
        Future<bool> apply() => applyUserKeyChange(
          context: context,
          ref: ref,
          backend: backend,
          newKey: newKey,
        );
        if (mode == .on) {
          await AppAuth.guard(context, .syncKeyChange, apply);
        } else {
          await apply();
        }
      },
      onRemove: () async {
        if (ref.read(syncOperationGuardProvider).isBusy) {
          toast.info(message: l10n.sync.statusRunning);
          return;
        }
        Navigator.of(ctx).pop();
        await applyUserKeyChange(
          context: context,
          ref: ref,
          backend: backend,
          newKey: null,
        );
      },
      onUnlock: () async {
        if (!identical(backend, ref.read(activeSyncBackendProvider))) return;
        if (ref.read(syncOperationGuardProvider).isBusy) {
          toast.info(message: l10n.sync.statusRunning);
          return;
        }
        Navigator.of(ctx).pop();
        try {
          final ran = await ref
              .read(syncOperationGuardProvider)
              .tryWithOperation((operation) async {
                await ensureSyncKeyReady(
                  operation: operation,
                  context: context,
                  ref: ref,
                  backend: backend,
                );
                return true;
              });
          if (ran == null && context.mounted) {
            toast.info(message: l10n.sync.statusRunning);
          }
        } on SyncException catch (error) {
          if (context.mounted) toast.error(message: error.message);
        }
      },
      onReset: () async {
        if (!identical(backend, ref.read(activeSyncBackendProvider))) return;
        if (ref.read(syncOperationGuardProvider).isBusy) {
          toast.info(message: l10n.sync.statusRunning);
          return;
        }
        Navigator.of(ctx).pop();
        final ran = await ref.read(syncOperationGuardProvider).tryWithOperation(
          (operation) async {
            final target = await CloudStateClassifier.read(backend);
            if (!context.mounted) return false;
            await resetAndOfferNewKey(
              target: target,
              operation: operation,
              context: context,
              ref: ref,
              backend: backend,
            );
            return true;
          },
        );
        if (ran == null && context.mounted) {
          toast.info(message: l10n.sync.statusRunning);
        }
      },
    ),
  );
}

Future<bool> offerCloudReset({
  required BuildContext context,
  required WidgetRef ref,
  required SyncOperation operation,
  required IRemoteSyncBackend backend,
  required CloudState target,
  required String title,
  bool Function()? canPrompt,
}) async {
  final hasLocalKey = await SyncKeyManager.loadDek() != null;
  if (!context.mounted || canPrompt?.call() == false) return false;
  if (hasLocalKey) {
    final local = await MAlert.show<bool>(
      context,
      title: title,
      message: l10n.sync.keyResetMessage,
      showCloseButton: true,
      actions: [
        MAction(label: l10n.sync.cloudLocal, value: true, isDestructive: true),
        MAction(
          label: l10n.sync.cloudRotate,
          value: false,
          isDestructive: true,
        ),
      ],
    );
    if (local == null || !context.mounted || canPrompt?.call() == false) {
      return false;
    }
    if (local) {
      return resetRemote(
        context: context,
        target: target,
        operation: operation,
        ref: ref,
        backend: backend,
        passphrase: null,
        useLocal: true,
        canPrompt: canPrompt,
      );
    }
  }
  await resetAndOfferNewKey(
    title: title,
    target: target,
    context: context,
    ref: ref,
    backend: backend,
    operation: operation,
    canPrompt: canPrompt,
  );
  return false;
}

Future<void> resetAndOfferNewKey({
  required CloudState target,
  String? title,
  bool Function()? canPrompt,
  required SyncOperation operation,
  required BuildContext context,
  required WidgetRef ref,
  required IRemoteSyncBackend backend,
}) async {
  if (!await confirmRemoteReset(context, title: title) ||
      !context.mounted ||
      canPrompt?.call() == false) {
    return;
  }
  final configured = await ref.read(configuredCloudBackendIdsProvider.future);
  if (!context.mounted) return;
  if (configured.contains('!')) {
    toast.error(message: l10n.sync.cloudOptions);
    return;
  }
  if (configured.length > 1 &&
      !await MAlert.confirm(
        context,
        title: l10n.sync.cloudRotate,
        message: l10n.sync.cloudRotateWarning,
      )) {
    return;
  }
  if (!context.mounted) return;
  final choice = await MSheet.show<String>(
    context,
    builder: (ctx) => _KeyManageSheet(
      mode: .off,
      forReset: true,
      onSubmit: (newKey) => Navigator.of(ctx).pop(newKey),
    ),
  );
  if (choice == null || !context.mounted || canPrompt?.call() == false) return;
  await resetRemote(
    target: target,
    canPrompt: canPrompt,
    operation: operation,
    context: context,
    ref: ref,
    backend: backend,
    passphrase: choice.isEmpty ? null : choice,
  );
}

class UserKeyTile extends ConsumerStatefulWidget {
  const UserKeyTile({super.key});

  @override
  ConsumerState<UserKeyTile> createState() => _UserKeyTileState();
}

class _UserKeyTileState extends ConsumerState<UserKeyTile> {
  bool _probing = false;

  Future<void> _open() async {
    setState(() => _probing = true);
    final backend = ref.read(activeSyncBackendProvider);
    final mode = await ref
        .read(syncOperationGuardProvider)
        .tryRun(() => resolveUserKeySheetMode(backend));
    if (!mounted) return;
    setState(() => _probing = false);
    if (mode != null) await showUserKeySheet(context, ref, mode, backend);
  }

  @override
  Widget build(BuildContext context) {
    final cloud = ref.watch(cloudStatusProvider).asData?.value;
    final id = ref.watch(activeSyncBackendProvider).persistentBackendId;
    final converting = ref
        .watch(kvValueOrProvider(MoodiaryKVs.syncConversions, const <String>[]))
        .contains(id);
    return MListTile(
      title: context.l10n.sync.e2eTitle,
      leading: const Icon(LucideIcons.key),
      subtitle:
          cloud?.encryptionLabel ??
          (converting
              ? context.l10n.sync.cloudAmbiguous
              : context.l10n.sync.cloudUnknown),
      trailing: MIconButton(
        tone: .filled,
        tooltip: context.l10n.sync.e2eManage,
        icon: _probing ? const MSpinner() : const Icon(LucideIcons.settings),
        onPressed:
            _probing ||
                (cloud != null && (!cloud.ready || cloud.needsLocalPassword)) ||
                ref.watch(syncOperationBusyProvider)
            ? null
            : _open,
      ),
    );
  }
}

class _KeyManageSheet extends StatefulWidget {
  final UserKeySheetMode mode;
  final bool forReset;
  final void Function(String newKey) onSubmit;
  final VoidCallback? onRemove;
  final VoidCallback? onUnlock;
  final VoidCallback? onReset;

  const _KeyManageSheet({
    required this.mode,
    this.forReset = false,
    required this.onSubmit,
    this.onRemove,
    this.onUnlock,
    this.onReset,
  });

  @override
  State<_KeyManageSheet> createState() => _KeyManageSheetState();
}

class _KeyManageSheetState extends State<_KeyManageSheet> {
  final _newKeyController = TextEditingController();
  final _confirmKeyController = TextEditingController();

  String? _newError;
  String? _confirmError;

  bool get _locked => widget.mode == .locked || widget.mode == .keyfileMissing;

  @override
  void dispose() {
    _newKeyController.dispose();
    _confirmKeyController.dispose();
    super.dispose();
  }

  void _submit() {
    final newError = _newKeyController.text.trim().isEmpty
        ? l10n.sync.keyNeedPassword
        : null;
    final confirmError = _confirmKeyController.text != _newKeyController.text
        ? l10n.sync.keyMismatch
        : null;
    setState(() {
      _newError = newError;
      _confirmError = confirmError;
    });
    if (newError == null && confirmError == null) {
      widget.onSubmit(_newKeyController.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.mode == .on;

    return MSheetScaffold<String>(
      title: context.l10n.sync.e2eTitle,
      subtitle: switch (widget.mode) {
        .on => context.l10n.sync.cloudPassword,
        .off => context.l10n.sync.e2eOff,
        .locked || .keyfileMissing => context.l10n.sync.e2eLocked,
      },
      icon: _locked ? LucideIcons.lockKeyhole : LucideIcons.key,
      isDestructive: _locked,
      actions: _locked
          ? [MAction(label: context.l10n.common.close, role: .cancel)]
          : [
              widget.forReset
                  ? MAction(
                      label: context.l10n.sync.keySkipEncryption,
                      role: .cancel,
                      value: '',
                    )
                  : MAction(label: context.l10n.common.cancel, role: .cancel),
              MAction(
                label: on
                    ? context.l10n.sync.keyChangeAction
                    : context.l10n.sync.keyEnableAction,
                role: .confirm,
                isPrimary: true,
                onPressed: _submit,
              ),
            ],
      child: _locked
          ? _buildLocked(context)
          : Column(
              mainAxisSize: .min,
              crossAxisAlignment: .stretch,
              spacing: 14,
              children: [
                MField(
                  controller: _newKeyController,
                  label: on
                      ? context.l10n.sync.keyNew
                      : context.l10n.sync.keyPassword,
                  errorText: _newError,
                  obscureText: true,
                  textInputAction: .next,
                ),
                MField(
                  controller: _confirmKeyController,
                  label: context.l10n.sync.keyConfirm,
                  errorText: _confirmError,
                  obscureText: true,
                  onSubmitted: (_) => _submit(),
                ),
                if (on)
                  MDangerRow(
                    label: context.l10n.sync.cloudRotate,
                    icon: LucideIcons.rotateCcw,
                    onPressed: widget.onReset,
                  ),
                if (on)
                  MDangerRow(
                    label: context.l10n.sync.keyTurnOff,
                    icon: LucideIcons.shieldOff,
                    onPressed: widget.onRemove,
                  ),
              ],
            ),
    );
  }

  Widget _buildLocked(BuildContext context) {
    final missing = widget.mode == .keyfileMissing;
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 12,
      children: [
        MCallout(
          level: missing ? .error : .warning,
          icon: LucideIcons.cloudAlert,
          message: missing
              ? context.l10n.sync.keyGuardMissing
              : context.l10n.sync.keyLockedNotice,
        ),
        if (!missing)
          MButton(
            expand: true,
            size: .lg,
            label: context.l10n.sync.keyUnlockAction,
            onPressed: widget.onUnlock,
            icon: const Icon(LucideIcons.lockKeyholeOpen, size: 18),
          ),
        MDangerRow(
          label: context.l10n.sync.keyForgotReset,
          icon: LucideIcons.rotateCcw,
          onPressed: widget.onReset,
        ),
      ],
    );
  }
}
