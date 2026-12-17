import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../../application/cloud_key_service.dart';
import '../../application/user_key_controller.dart';
import 'cloud_action_runner.dart';

class CloudStatusCard extends ConsumerWidget {
  const CloudStatusCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(cloudStatusProvider).asData?.value;
    if (state == null || state.ready && !state.needsLocalPassword) {
      return const SizedBox.shrink();
    }
    final hasDek = ref.watch(hasLocalDekProvider).asData?.value;
    if (hasDek == null) return const SizedBox.shrink();
    final actions = actionsFor(state, hasDek: hasDek);
    return MSurface(
      padding: const .all(16),
      child: Column(
        crossAxisAlignment: .start,
        mainAxisSize: .min,
        spacing: 12,
        children: [
          Text(
            state.ready ? state.encryptionLabel : state.message,
            style: context.theme.typography.titleSmall.text,
          ),
          if (actions.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final action in actions)
                  MButton(
                    label: switch (action) {
                      .unlock =>
                        hasDek
                            ? context.l10n.sync.cloudAdopt
                            : context.l10n.sync.keyUnlockAction,
                      .upgrade => context.l10n.sync.cloudStart,
                      .enable =>
                        state.kind == .downgrade
                            ? context.l10n.sync.keyRemoteDecryptedEncrypt
                            : context.l10n.sync.cloudEnable,
                      .disable => context.l10n.sync.cloudDisable,
                      .turnOffLocal =>
                        context.l10n.sync.keyRemoteDecryptedTurnOff,
                      .reset =>
                        state.kind == .wipe
                            ? context.l10n.sync.cloudRetry
                            : context.l10n.sync.keyResetAction,
                      .publishWrapper => context.l10n.sync.cloudWrap,
                    },
                    variant: requirementsFor(action, hasDek: hasDek).destructive
                        ? .danger
                        : .tonal,
                    onPressed: () =>
                        runCloudAction(context, ref, state, action),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
