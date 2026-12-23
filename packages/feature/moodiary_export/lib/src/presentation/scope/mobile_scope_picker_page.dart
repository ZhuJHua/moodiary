import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../../data/export_scope.dart';
import 'scope_picker_controller.dart';
import 'scope_picker_tiles.dart';

class MobileScopePickerPage extends ConsumerStatefulWidget {
  final ExportScope initial;

  const MobileScopePickerPage({super.key, required this.initial});

  @override
  ConsumerState<MobileScopePickerPage> createState() =>
      _MobileScopePickerPageState();
}

class _MobileScopePickerPageState extends ConsumerState<MobileScopePickerPage> {
  late final controller = ScopePickerController(widget.initial)
    ..load(
      ref.read(categoryRepositoryProvider),
      ref.read(diaryRepositoryProvider),
      includeEmpty: false,
    )
    ..addListener(_refresh);

  void _refresh() => setState(() {});

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final built = controller.selection(l10n);

    return MScaffold(
      appBar: MAppBar(title: Text(l10n.export.selectDiaries)),
      body: controller.loading
          ? const MSpinner.page()
          : ListView(
              padding: const .symmetric(horizontal: 8, vertical: 8),
              children: [
                RadioGroup<ExportScopeKind>(
                  groupValue: controller.kind,
                  onChanged: controller.selectKind,
                  child: MListGroup(
                    color: context.theme.colors.fillSubtle,
                    children: [
                      for (final kind in ExportScopeKind.values)
                        MListTile.radio(
                          value: kind,
                          title: scopeKindLabel(l10n, kind),
                          subtitleWidget: scopeKindHint(controller, l10n, kind),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                if (controller.kind == .category) _categoryList(l10n),
                if (controller.kind == .dateRange)
                  Builder(
                    builder: (anchor) =>
                        scopeRangeTile(context, controller, anchor, l10n),
                  ),
                if (controller.kind == .picked) _diaryList(l10n),
              ],
            ),
      bottomBar: SafeArea(
        minimum: const .fromLTRB(16, 8, 16, 12),
        child: SizedBox(
          height: 50,
          child: MButton(
            label: built == null ? l10n.export.nothingSelected : l10n.common.ok,
            onPressed: built == null || controller.loading
                ? null
                : () => Navigator.of(context).pop(built),
          ),
        ),
      ),
    );
  }

  Widget _categoryList(Translations l10n) {
    final uncategorized = controller.categoryCounts[null] ?? 0;

    return MListGroup(
      color: context.theme.colors.fillSubtle,
      children: [
        if (uncategorized > 0)
          MListTile.checkbox(
            value: controller.categoryIds.contains(null),
            title: l10n.export.uncategorized,
            subtitle: l10n.export.entryCount(count: uncategorized),
            onChanged: (v) => controller.checkCategory(null, v),
          ),
        for (final category in controller.categories)
          MListTile.checkbox(
            value: controller.categoryIds.contains(category.id),
            title: category.categoryName,
            subtitle: l10n.export.entryCount(
              count: controller.categoryCounts[category.id]!,
            ),
            onChanged: (v) => controller.checkCategory(category.id, v),
          ),
      ],
    );
  }

  Widget _diaryList(Translations l10n) {
    return MListGroup(
      color: context.theme.colors.fillSubtle,
      children: [
        MListTile.checkbox(
          value: controller.allSelected,
          title: l10n.export.selectAll,
          onChanged: controller.diaries.isEmpty ? null : controller.selectAll,
        ),
        for (final diary in controller.diaries)
          scopeDiaryTile(context, controller, diary),
      ],
    );
  }
}
