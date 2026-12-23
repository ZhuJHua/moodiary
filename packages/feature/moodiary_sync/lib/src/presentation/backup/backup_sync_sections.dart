import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/src/application/sync_controller.dart';
import 'package:moodiary_sync/src/data/model/sync_provider.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/presentation/backup/s3_form_sheet.dart';
import 'package:moodiary_sync/src/presentation/backup/webdav_form_sheet.dart';

import '../../application/user_key_controller.dart';

Future<void> testSyncConnection(WidgetRef ref) async {
  try {
    if (await ref.read(syncControllerProvider.notifier).testConnection()) {
      toast.success(message: l10n.sync.connectOk);
    }
  } on SyncException catch (e) {
    toast.error(message: e.message);
  }
}

class LanSection extends StatelessWidget {
  const LanSection({super.key});

  @override
  Widget build(BuildContext context) {
    return MSliverSettingGroup(
      title: context.l10n.sync.lanSection,
      children: [
        MListTile(
          title: context.l10n.sync.lanSend,
          subtitle: context.l10n.sync.lanSendSubtitle,
          leading: const Icon(LucideIcons.radioTower),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () async {
            if (!await AppAuth.verify(context, .lanSend) || !context.mounted) {
              return;
            }
            const LanSendRoute().push(context);
          },
        ),
        MListTile(
          title: context.l10n.sync.lanReceive,
          subtitle: context.l10n.sync.lanReceiveSubtitle,
          leading: const Icon(LucideIcons.wifi),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () => const LanReceiveRoute().push(context),
        ),
      ],
    );
  }
}

const List<int> pollPresets = [10, 15, 30, 60, 120, 300, 600];

const int frequentThreshold = 30;

String syncIntervalLabel(Translations l10n, int seconds) {
  if (seconds < 60) return l10n.sync.seconds(count: seconds);
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return s == 0
      ? l10n.sync.minutes(count: m)
      : l10n.sync.minutesSeconds(minutes: m, seconds: s);
}

class NetworkSection extends ConsumerWidget {
  const NetworkSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(kvValueProvider(MoodiaryKVs.syncConcurrency));
    return MSliverSettingGroup(
      title: context.l10n.sync.networkSection,
      children: [
        MListTile(
          title: context.l10n.sync.concurrency,
          subtitle: context.l10n.sync.concurrencySubtitle,
          leading: const Icon(LucideIcons.server),
          secondaryTrailing: Text(
            context.l10n.sync.requestCount(count: value),
            style: context.theme.typography.bodyMedium.textMuted,
          ),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () => _editConcurrency(context, value),
        ),
      ],
    );
  }

  Future<void> _editConcurrency(BuildContext context, int current) async {
    double value = current.clamp(1, 16).toDouble();
    final picked = await MSheet.show<int>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return MSheetScaffold<int>(
            title: ctx.l10n.sync.concurrency,
            subtitle: ctx.l10n.sync.requestCount(count: value.round()),
            icon: LucideIcons.server,
            actions: [
              MAction(label: ctx.l10n.common.cancel, role: .cancel),
              MAction(
                label: ctx.l10n.common.save,
                role: .confirm,
                value: value.round(),
                isPrimary: true,
              ),
            ],
            child: Column(
              mainAxisSize: .min,
              crossAxisAlignment: .start,
              children: [
                Text(
                  ctx.l10n.sync.concurrencyNote,
                  style: ctx.theme.typography.bodySmall.textMuted,
                ),
                MSlider(
                  value: value,
                  min: 1,
                  max: 16,
                  divisions: 15,
                  label: '${value.round()}',
                  semanticFormatter: (value) => '${value.round()}',
                  onChanged: (v) => setSheetState(() => value = v),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (picked != null) MoodiaryKVs.syncConcurrency.set(picked);
  }
}

Future<void> configureSync(
  BuildContext context,
  WidgetRef ref,
  SyncProviderType current,
) async {
  if (!await AppAuth.verify(context, .syncConfig) || !context.mounted) {
    return;
  }
  final ok = current == .webdav
      ? await WebDavFormSheet.show(context, ref)
      : await S3FormSheet.show(context, ref);
  if (ok == true && context.mounted) {
    ref.invalidate(cloudStatusProvider);
  }
}
