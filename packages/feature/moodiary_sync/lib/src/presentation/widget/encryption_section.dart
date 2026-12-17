import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../../application/cloud_key_service.dart';
import '../../application/user_key_controller.dart';
import '../../data/sync_data_providers.dart';
import 'cloud_action_runner.dart';

class EncryptionSection extends ConsumerWidget {
  const EncryptionSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(syncOperationBusyProvider);
    final state = ref.watch(cloudStatusProvider).asData?.value;
    final local = ref.watch(hasLocalDekProvider);
    final hasDek = busy ? local.value : local.asData?.value;
    final encrypted = switch (state?.kind) {
      .encrypted => true,
      .plain => false,
      _ => hasDek ?? false,
    };
    final needsAction =
        state != null && (!state.ready || state.needsLocalPassword);
    final String subtitle;
    if (busy) {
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
        MListTile.switchTile(
          title: context.l10n.sync.e2eTitle,
          leading: const Icon(LucideIcons.shieldCheck),
          value: encrypted,
          busy: busy,
          subtitle: subtitle,
          onChanged: busy || state == null || hasDek == null || needsAction
              ? null
              : (on) => runCloudAction(
                  context,
                  ref,
                  state,
                  on ? .enable : .disable,
                ),
        ),
        if (!busy && state != null && hasDek != null) ...[
          if (state.kind == .encrypted && state.envelope?.keyId != null)
            MListTile(
              title: context.l10n.sync.keyChangeAction,
              leading: const Icon(LucideIcons.keyRound),
              onTap: () => changeCloudPassword(context, ref, state),
            ),
          if (hasDek ||
              actionsFor(state, hasDek: hasDek).contains(CloudAction.reset))
            MListTile(
              title: context.l10n.sync.keyResetAction,
              subtitle: context.l10n.sync.cloudResetHint,
              leading: Icon(
                LucideIcons.rotateCcw,
                color: context.theme.colors.danger.text,
              ),
              onTap: () => runCloudAction(context, ref, state, .reset),
            ),
        ],
      ],
    );
  }
}
