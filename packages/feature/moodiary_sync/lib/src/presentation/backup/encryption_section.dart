import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../../application/cloud_key_service.dart';
import '../../application/sync_controller.dart';
import '../../application/user_key_controller.dart';
import '../../data/sync_data_providers.dart';
import 'cloud_action_runner.dart';

class EncryptionSection extends ConsumerWidget {
  const EncryptionSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(syncOperationBusyProvider);
    final status = ref.watch(syncControllerProvider);
    final working = busy && !status.isRunning && !status.testing;
    final cloud = ref.watch(cloudStatusProvider);
    final state = cloud.hasError ? null : cloud.value;
    final hasDek = ref.watch(hasLocalDekProvider).value;
    final enabled = !busy && !cloud.isLoading;
    final encrypted = switch (state?.kind) {
      .encrypted => true,
      .plain => false,
      _ => hasDek ?? false,
    };
    final needsAction =
        state != null && (!state.ready || state.needsLocalPassword);
    final String subtitle;
    if (working) {
      subtitle = context.l10n.sync.cloudBusy;
    } else if (state == null || hasDek == null) {
      subtitle = context.l10n.sync.cloudUnknown;
    } else if (needsAction) {
      subtitle = context.l10n.sync.cloudNeedsAction;
    } else {
      subtitle = encrypted
          ? context.l10n.sync.encrypted
          : context.l10n.sync.notEncrypted;
    }
    return MSliverSettingGroup(
      title: context.l10n.sync.encryptionSection,
      showLeadingIcons: true,
      children: [
        MListSubgroup(
          parent: MListTile.switchTile(
            title: context.l10n.sync.e2eTitle,
            leading: const Icon(LucideIcons.shieldCheck),
            value: encrypted,
            busy: working,
            subtitle: subtitle,
            onChanged:
                !enabled || state == null || hasDek == null || needsAction
                ? null
                : (on) => runCloudAction(
                    context,
                    ref,
                    state,
                    on ? .enable : .disable,
                  ),
          ),
          children: [
            if (state != null &&
                hasDek != null &&
                state.kind == .encrypted &&
                state.envelope?.keyId != null)
              MListTile(
                title: context.l10n.sync.keyChangeAction,
                trailing: const Icon(LucideIcons.chevronRight),
                onTap: enabled
                    ? () => changeCloudPassword(context, ref, state)
                    : null,
              ),
          ],
        ),
        if (state != null &&
            hasDek != null &&
            (hasDek ||
                actionsFor(state, hasDek: hasDek).contains(CloudAction.reset)))
          MListTile(
            title: context.l10n.sync.keyResetAction,
            subtitle: context.l10n.sync.cloudResetHint,
            leading: Icon(
              LucideIcons.rotateCcw,
              color: context.theme.colors.danger.text,
            ),
            onTap: enabled
                ? () => runCloudAction(context, ref, state, .reset)
                : null,
          ),
      ],
    );
  }
}
