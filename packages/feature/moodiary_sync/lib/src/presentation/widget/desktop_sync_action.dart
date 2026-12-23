import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_sync/src/application/sync_controller.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';
import 'package:moodiary_sync/src/presentation/status/desktop_sync_status_button.dart';

class DesktopSyncAction extends ConsumerWidget {
  const DesktopSyncAction({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncControllerProvider);
    final ready = ref.watch(syncBackendReadyProvider).value ?? false;
    final busy = ref.watch(syncOperationBusyProvider);
    if (status.isRunning) {
      return MButton(
        variant: .dangerSubtle,
        label: status.stopping
            ? context.l10n.sync.stopping
            : context.l10n.sync.stop,
        icon: const Icon(LucideIcons.circleStop, size: 16),
        onPressed: status.stopping
            ? null
            : () {
                ref.read(syncControllerProvider.notifier).stop();
                toast.info(message: context.l10n.sync.willStop);
              },
      );
    }
    return MButton(
      variant: .tonal,
      label: context.l10n.sync.syncNow,
      icon: const Icon(LucideIcons.refreshCw, size: 16),
      onPressed: !ready || busy
          ? null
          : () => syncDesktopNow(context, ref, () => context.mounted),
    );
  }
}
