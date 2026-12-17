import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../../application/user_key_controller.dart';
import '../../data/cloud_state.dart';
import 'cloud_action_runner.dart';

enum _Choice { enable, changePassword, disable, rotate }

class UserKeyTile extends ConsumerWidget {
  const UserKeyTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(cloudStatusProvider).asData?.value;
    final hasDek = ref.watch(hasLocalDekProvider).asData?.value;
    return MListTile(
      title: context.l10n.sync.e2eTitle,
      leading: const Icon(LucideIcons.key),
      subtitle: state?.encryptionLabel ?? context.l10n.sync.cloudUnknown,
      trailing: MIconButton(
        tone: .filled,
        tooltip: context.l10n.sync.e2eManage,
        icon: const Icon(LucideIcons.settings),
        onPressed:
            state == null ||
                !state.ready ||
                state.needsLocalPassword ||
                hasDek == null
            ? null
            : () => _open(context, ref, state, hasDek),
      ),
    );
  }

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    CloudState state,
    bool hasDek,
  ) async {
    final encrypted = state.kind == .encrypted || hasDek;
    final choice = await MSheet.show<_Choice>(
      context,
      builder: (ctx) => MSheetScaffold<_Choice>(
        title: ctx.l10n.sync.e2eManage,
        child: Column(
          mainAxisSize: .min,
          spacing: 12,
          children: [
            if (!encrypted)
              MListTile(
                title: ctx.l10n.sync.keyEnableAction,
                onTap: () => Navigator.of(ctx).pop(_Choice.enable),
              ),
            if (state.kind == .encrypted && state.envelope?.keyId != null)
              MListTile(
                title: ctx.l10n.sync.keyChangeAction,
                onTap: () => Navigator.of(ctx).pop(_Choice.changePassword),
              ),
            if (encrypted) ...[
              MDangerRow(
                label: ctx.l10n.sync.keyTurnOff,
                icon: LucideIcons.shieldOff,
                onPressed: () => Navigator.of(ctx).pop(_Choice.disable),
              ),
              MDangerRow(
                label: ctx.l10n.sync.cloudRotate,
                icon: LucideIcons.rotateCcw,
                onPressed: () => Navigator.of(ctx).pop(_Choice.rotate),
              ),
            ],
          ],
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    if (ref.read(cloudStatusProvider).asData?.value != state) {
      toast.info(message: context.l10n.sync.cloudChanged);
      return;
    }
    await switch (choice) {
      .enable => runCloudAction(context, ref, state, .enable),
      .changePassword => changeCloudPassword(context, ref, state),
      .disable => runCloudAction(context, ref, state, .disable),
      .rotate => runCloudAction(context, ref, state, .reset, resetKey: .rotate),
    };
  }
}
