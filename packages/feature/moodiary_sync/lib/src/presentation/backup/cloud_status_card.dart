import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../../application/cloud_key_service.dart';
import '../../application/user_key_controller.dart';
import '../../data/cloud_state.dart';
import '../../data/sync_data_providers.dart';
import 'cloud_action_runner.dart';

class CloudStatusCard extends ConsumerWidget {
  const CloudStatusCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cloud = ref.watch(cloudStatusProvider);
    final state = cloud.hasError ? null : cloud.value;
    final busy = ref.watch(syncOperationBusyProvider) || cloud.isLoading;
    final hasDek = ref.watch(hasLocalDekProvider).value;
    if (state == null ||
        state.ready && !state.needsLocalPassword ||
        hasDek == null) {
      return const SliverToBoxAdapter();
    }
    final actions = actionsFor(state, hasDek: hasDek);
    final unlock = actions.contains(CloudAction.unlock);
    final resolve = actions.length > 1 && !unlock;
    final action = unlock ? CloudAction.unlock : actions.firstOrNull;
    final label = switch (action) {
      null => null,
      .unlock => context.l10n.sync.keyGuardConfirm,
      .upgrade when state.kind == .legacy =>
        context.l10n.sync.cloudUpgradeAction,
      .enable || .disable || .upgrade || .turnOffLocal =>
        resolve
            ? context.l10n.sync.cloudResolve
            : context.l10n.sync.keyContinue,
      .reset =>
        state.kind == .wipe
            ? context.l10n.common.retry
            : context.l10n.sync.cloudReset,
      .publishWrapper => context.l10n.sync.cloudSet,
    };
    final (level, icon, title, message) = _status(context, state, hasDek);
    return SliverPadding(
      padding: const .only(bottom: 12),
      sliver: SliverToBoxAdapter(
        child: MCallout(
          level: level,
          icon: icon,
          title: title,
          message: message,
          actionLabel: busy ? null : label,
          onAction: busy || action == null
              ? null
              : () async {
                  final next = resolve
                      ? await _resolve(context, state.kind, title, message)
                      : action;
                  if (next == null || !context.mounted) return;
                  if (ref.read(cloudStatusProvider).asData?.value != state) {
                    toast.info(message: l10n.sync.cloudChanged);
                    return;
                  }
                  await runCloudAction(context, ref, state, next);
                },
        ),
      ),
    );
  }
}

Future<CloudAction?> _resolve(
  BuildContext context,
  CloudKind kind,
  String title,
  String message,
) {
  final downgrade = kind == .downgrade;
  return MAlert.show<CloudAction>(
    context,
    title: title,
    message: message,
    icon: LucideIcons.shieldAlert,
    showCloseButton: true,
    actions: [
      MAction(
        label: downgrade
            ? l10n.sync.keyRemoteDecryptedTurnOff
            : l10n.sync.cloudFinishDisable,
        value: downgrade ? .turnOffLocal : .disable,
      ),
      MAction(
        label: downgrade
            ? l10n.sync.keyRemoteDecryptedEncrypt
            : l10n.sync.cloudResumeEnable,
        value: .enable,
        isPrimary: true,
      ),
    ],
  );
}

(MCalloutLevel, IconData?, String, String) _status(
  BuildContext context,
  CloudState state,
  bool hasDek,
) => switch (state.kind) {
  .conflict => (
    .error,
    LucideIcons.shieldAlert,
    context.l10n.sync.healthKeyConflict,
    context.l10n.sync.cloudConflictMessage,
  ),
  .locked => (
    .warning,
    LucideIcons.lock,
    context.l10n.sync.keyGuardTitle,
    context.l10n.sync.keyGuardMessage,
  ),
  .missingKey => (
    .error,
    null,
    context.l10n.sync.keyMissingTitle,
    context.l10n.sync.cloudMissingKeyMessage,
  ),
  .downgrade => (
    .warning,
    LucideIcons.shieldAlert,
    context.l10n.sync.keyRemoteDecryptedTitle,
    context.l10n.sync.cloudDowngradeMessage,
  ),
  .ambiguous => (
    .warning,
    hasDek ? LucideIcons.shieldAlert : LucideIcons.lock,
    context.l10n.sync.cloudAmbiguousTitle,
    hasDek
        ? context.l10n.sync.cloudAmbiguousMessage
        : context.l10n.sync.cloudUnlockFirst,
  ),
  .enable => (
    .warning,
    hasDek ? null : LucideIcons.lock,
    context.l10n.sync.cloudEnableTitle,
    hasDek
        ? context.l10n.sync.cloudEnableMessage
        : context.l10n.sync.cloudUnlockFirst,
  ),
  .disable => (
    .warning,
    hasDek ? null : LucideIcons.lock,
    context.l10n.sync.cloudDisableTitle,
    hasDek
        ? context.l10n.sync.cloudDisableMessage
        : context.l10n.sync.cloudUnlockFirst,
  ),
  .legacy || .upgrade when !hasDek && state.envelope?.version == 1 => (
    .info,
    LucideIcons.lock,
    context.l10n.sync.cloudLegacy,
    context.l10n.sync.cloudLegacyUnlock,
  ),
  .legacy || .upgrade when !hasDek => (
    .error,
    null,
    context.l10n.sync.cloudLegacy,
    context.l10n.sync.cloudUploadAgain,
  ),
  .legacy => (
    .info,
    LucideIcons.shieldCheck,
    context.l10n.sync.cloudLegacy,
    context.l10n.sync.cloudLegacyMessage,
  ),
  .upgrade => (
    .warning,
    null,
    context.l10n.sync.cloudUpgradeTitle,
    context.l10n.sync.cloudUpgrade,
  ),
  .wipe => (
    .warning,
    null,
    context.l10n.sync.cloudWipeTitle,
    context.l10n.sync.cloudWipeRemaining(count: state.remaining),
  ),
  .lostIndex => (
    .error,
    null,
    context.l10n.sync.cloudMissingTitle,
    context.l10n.sync.cloudUploadAgain,
  ),
  .invalidState => (
    .error,
    null,
    context.l10n.sync.cloudInvalid,
    context.l10n.sync.cloudUploadAgain,
  ),
  .corrupt => (
    .error,
    null,
    context.l10n.sync.cloudCorruptTitle,
    context.l10n.sync.cloudCorruptMessage,
  ),
  .update => (
    .warning,
    LucideIcons.download,
    context.l10n.sync.cloudUpdateTitle,
    context.l10n.sync.cloudUpdateMessage,
  ),
  .recovery => (
    .warning,
    LucideIcons.download,
    context.l10n.sync.cloudUpdateTitle,
    context.l10n.sync.cloudRecoveryMessage,
  ),
  .empty || .encrypted || .plain => (
    .info,
    LucideIcons.keyRound,
    context.l10n.sync.cloudWrap,
    context.l10n.sync.cloudWrapMessage,
  ),
};
