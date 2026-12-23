import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_diary/src/presentation/graph/graph_style.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import 'graph_view_controller.dart';

Future<void> showGraphOptions(
  BuildContext anchorContext,
  GraphViewController view, {
  required bool showTime,
}) async {
  final l10n = anchorContext.l10n;
  await MPopover.show<void>(
    anchorContext,
    anchor: .widget(anchorContext),
    builder: (_) => ListenableBuilder(
      listenable: view,
      builder: (popoverContext, _) {
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 300,
            maxHeight: MediaQuery.sizeOf(popoverContext).height * 0.65,
          ),
          child: SizedBox(
            width: double.infinity,
            child: SingleChildScrollView(
              padding: const .all(16),
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: .stretch,
                children: [
                  if (showTime)
                    _SheetGroup(
                      label: l10n.diary.rangeAll,
                      icon: LucideIcons.clock,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final value in GraphTimeFilter.values)
                            MChip(
                              maxLines: 2,
                              label: switch (value) {
                                GraphTimeFilter.all => l10n.diary.rangeAll,
                                GraphTimeFilter.last30 =>
                                  l10n.diary.rangeLast30,
                                GraphTimeFilter.thisYear =>
                                  l10n.diary.rangeThisYear,
                                GraphTimeFilter.last365 =>
                                  l10n.diary.graphTimeLast365,
                              },
                              selected: view.time == value,
                              onTap: () {
                                if (view.time != value) {
                                  view.filter(
                                    view.categoryId,
                                    value,
                                    keepSelection: false,
                                  );
                                }
                              },
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
                  _SheetGroup(
                    label: l10n.diary.graphStyle,
                    icon: LucideIcons.chartNetwork,
                    child: MSegmentedControl<GraphDensity>(
                      selected: view.density,
                      options: [
                        MSegmentOption(
                          value: GraphDensity.sparse,
                          label: l10n.diary.graphStyleSparse,
                        ),
                        MSegmentOption(
                          value: GraphDensity.normal,
                          label: l10n.diary.graphStyleNormal,
                        ),
                        MSegmentOption(
                          value: GraphDensity.dense,
                          label: l10n.diary.graphStyleDense,
                        ),
                      ],
                      onChanged: (value) {
                        if (view.density == value) return;
                        view.setDensity(value);
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SheetGroup(
                    label: l10n.diary.graphColorBy,
                    icon: LucideIcons.palette,
                    child: MSegmentedControl<GraphColorMode>(
                      selected: view.colorMode,
                      options: [
                        MSegmentOption(
                          value: GraphColorMode.category,
                          label: l10n.common.category,
                        ),
                        MSegmentOption(
                          value: GraphColorMode.time,
                          label: l10n.diary.time,
                        ),
                        MSegmentOption(
                          value: GraphColorMode.plain,
                          label: l10n.diary.graphColorByPlain,
                        ),
                      ],
                      onChanged: (value) {
                        if (view.colorMode == value) return;
                        view.setColorMode(value);
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  MSwitchField(
                    label: l10n.diary.graphShowLabels,
                    value: view.showLabels,
                    onChanged: view.setLabels,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _SheetGroup extends StatelessWidget {
  final String label;
  final IconData icon;
  final Widget child;

  const _SheetGroup({
    required this.label,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: theme.colors.textMuted),
            const SizedBox(width: 6),
            Flexible(
              child: Text(label, style: theme.typography.titleSmall.textMuted),
            ),
          ],
        ),
        const SizedBox(height: 10),
        child,
      ],
    );
  }
}

class GraphFilteredEmpty extends StatelessWidget {
  final VoidCallback onClear;

  const GraphFilteredEmpty({super.key, required this.onClear});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Center(
      child: Column(
        mainAxisSize: .min,
        children: [
          Icon(LucideIcons.filterX, size: 40, color: theme.colors.textMuted),
          const SizedBox(height: 12),
          Text(
            context.l10n.diary.graphFilterEmpty,
            style: theme.typography.bodyMedium.textMuted,
          ),
          const SizedBox(height: 8),
          MButton(
            variant: .plain,
            label: context.l10n.diary.graphClearFilter,
            onPressed: onClear,
          ),
        ],
      ),
    );
  }
}
