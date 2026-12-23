import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_sync/moodiary_sync.dart';

class DataRepairTile extends ConsumerWidget {
  const DataRepairTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MListTile(
    leading: const Icon(LucideIcons.bandage),
    title: context.l10n.app.repairTitle,
    subtitle: context.l10n.app.repairSubtitle,
    trailing: const Icon(LucideIcons.chevronRight),
    onTap: () => repairDiaryData(context, ref),
  );
}
