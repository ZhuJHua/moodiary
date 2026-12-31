import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../../data/export_scope.dart';
import 'scope_picker_controller.dart';
import 'scope_picker_tiles.dart';

class DesktopScopePickerPage extends ConsumerStatefulWidget {
  const DesktopScopePickerPage({
    super.key,
    required this.initial,
    required this.parent,
  });
  final ExportScope initial;
  final String parent;

  @override
  ConsumerState<DesktopScopePickerPage> createState() =>
      _DesktopScopePickerPageState();
}

class _DesktopScopePickerPageState
    extends ConsumerState<DesktopScopePickerPage> {
  late final controller = ScopePickerController(widget.initial)
    ..load(
      ref.read(categoryRepositoryProvider),
      ref.read(diaryRepositoryProvider),
      includeEmpty: true,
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
    final type = context.theme.typography;
    final counts = controller.categoryCounts;
    final categories = <String?, String>{
      if (counts.containsKey(null)) null: l10n.export.uncategorized,
      for (final category in controller.categories)
        category.id: category.categoryName,
    };
    final count = controller.count(built);
    return DesktopSettingsPage(
      title: l10n.export.selectDiaries,
      parents: [l10n.export.pageTitle, widget.parent],
      footer: DesktopSettingsFooter(
        summary: Text(
          controller.loading
              ? l10n.export.counting
              : built == null
              ? l10n.export.nothingSelected
              : '${scopeLabel(context, built)} · ${l10n.export.entryCount(count: count)}',
          style: type.bodyMedium.textMuted,
          maxLines: 2,
          overflow: .ellipsis,
        ),
        actions: [
          MButton(
            label: l10n.common.ok,
            onPressed: controller.loading || count == 0
                ? null
                : () => Navigator.of(context).pop(built),
          ),
        ],
      ),
      slivers: [
        if (controller.loading)
          const SliverToBoxAdapter(child: Center(child: MSpinner()))
        else ...[
          SliverToBoxAdapter(
            child: RadioGroup<ExportScopeKind>(
              groupValue: controller.kind,
              onChanged: controller.selectKind,
              child: MListGroup(
                children: [
                  MListHeader(title: l10n.export.scopeTitle, first: true),
                  for (final kind in ExportScopeKind.values)
                    MListTile.radio(
                      value: kind,
                      title: scopeKindLabel(l10n, kind),
                      subtitleWidget:
                          kind == .category && controller.categoryIds.isNotEmpty
                          ? Text(
                              l10n.common.categoryCount(
                                count: controller.categoryIds.length,
                              ),
                            )
                          : scopeKindHint(controller, l10n, kind),
                    ),
                ],
              ),
            ),
          ),
          if (controller.kind == .category)
            MSliverSettingGroup.builder(
              title: l10n.export.chooseCategories,
              trailing: Text(
                l10n.common.categoryCount(count: categories.length),
                style: type.bodySmall.textMuted,
              ),
              itemCount: (categories.length + 1) ~/ 2,
              itemBuilder: (_, index) => Row(
                children: [
                  for (final id in categories.keys.skip(index * 2).take(2))
                    Expanded(
                      child: MListTile.checkbox(
                        value: controller.categoryIds.contains(id),
                        title: categories[id]!,
                        subtitle: l10n.export.entryCount(count: counts[id]!),
                        onChanged: (v) => controller.checkCategory(id, v),
                      ),
                    ),
                  if (index * 2 + 1 == categories.length) const Spacer(),
                ],
              ),
            ),
          if (controller.kind == .dateRange)
            SliverToBoxAdapter(
              child: Builder(
                builder: (anchor) =>
                    scopeRangeTile(context, controller, anchor, l10n),
              ),
            ),
          if (controller.kind == .picked)
            MSliverSettingGroup.builder(
              itemCount: controller.diaries.length + 1,
              itemBuilder: (_, i) => i == 0
                  ? MListTile.checkbox(
                      value: controller.allSelected,
                      title: l10n.export.selectAll,
                      onChanged: controller.diaries.isEmpty
                          ? null
                          : controller.selectAll,
                    )
                  : scopeDiaryTile(
                      context,
                      controller,
                      controller.diaries[i - 1],
                    ),
            ),
        ],
      ],
    );
  }
}
