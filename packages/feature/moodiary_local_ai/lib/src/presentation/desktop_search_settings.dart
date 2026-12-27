import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

import '../models/model_store.dart';
import 'model_status_labels.dart';

/// Whether search lists semantic results. Empty on devices without local AI.
class DesktopSearchSettings extends ConsumerWidget {
  const DesktopSearchSettings({super.key, required this.onOpenModels});

  final VoidCallback onOpenModels;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final models = ref.watch(localModelsProvider);
    if (models == null) return const SliverToBoxAdapter();
    final shown = ref.watch(kvValueProvider(MoodiaryKVs.showSemanticResults));
    return ValueListenableBuilder(
      valueListenable: models.status(.retrieval),
      builder: (context, status, _) => MSliverSettingGroup(
        title: context.l10n.diary.search,
        children: [
          if (status.phase == .installed)
            MListTile.switchTile(
              title: context.l10n.diary.showSemantic,
              subtitle: context.l10n.diary.showSemanticHint,
              value: shown,
              onChanged: MoodiaryKVs.showSemanticResults.set,
            )
          else
            SettingsLink(
              title: context.l10n.diary.semanticSearch,
              value: status.phase == .absent
                  ? context.l10n.diary.semanticNeedsModel
                  : status.label(context.l10n, models.size(.retrieval)),
              onTap: onOpenModels,
            ),
        ],
      ),
    );
  }
}
