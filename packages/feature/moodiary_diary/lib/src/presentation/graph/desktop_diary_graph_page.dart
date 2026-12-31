import 'dart:async';

import 'package:fast_core/graph.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/presentation/graph/graph_canvas.dart';
import 'package:moodiary_diary/src/presentation/graph/graph_scene.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';

import 'graph_options.dart';
import 'graph_providers.dart';
import 'graph_view_controller.dart';

class DesktopDiaryGraphPage extends ConsumerStatefulWidget {
  const DesktopDiaryGraphPage({
    super.key,
    this.centerId,
    this.details = true,
    required this.back,
    required this.create,
    required this.openDiary,
  }) : _layout = layoutGraphStream;
  @visibleForTesting
  const DesktopDiaryGraphPage.withLayout(
    this._layout, {
    super.key,
    this.centerId,
    this.details = true,
    required this.back,
    required this.create,
    required this.openDiary,
  });
  final GraphLayout _layout;
  final String? centerId;
  final bool details;
  final VoidCallback back, create;
  final ValueChanged<String> openDiary;

  @override
  ConsumerState<DesktopDiaryGraphPage> createState() => _DesktopGraphState();
}

class _DesktopGraphState extends ConsumerState<DesktopDiaryGraphPage> {
  late String? center = widget.centerId;

  @override
  Widget build(BuildContext context) {
    final graph = center == null
        ? ref.watch(diaryGraphProvider)
        : ref.watch(diaryEgoGraphProvider(diaryId: center!));
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): widget.back},
      child: graph.buildLoading(
        error: (_) => MEmptyState(
          title: context.l10n.common.loadFailed,
          action: MButton(
            label: context.l10n.diary.graphBack,
            variant: .tonal,
            onPressed: widget.back,
          ),
        ),
        data: (data) => _GraphView(
          key: ValueKey(center),
          graph: data,
          layout: widget._layout,
          back: widget.back,
          create: widget.create,
          openDiary: widget.openDiary,
          details: widget.details,
          center: center,
          changeCenter: (id) => setState(() => center = id),
        ),
      ),
    );
  }
}

class _GraphView extends ConsumerStatefulWidget {
  final DiaryGraphData graph;
  final GraphLayout layout;
  final VoidCallback back, create;
  final ValueChanged<String> openDiary;
  final bool details;
  final ValueChanged<String?> changeCenter;
  final String? center;
  const _GraphView({
    super.key,
    required this.graph,
    required this.layout,
    required this.back,
    required this.create,
    required this.openDiary,
    required this.details,
    this.center,
    required this.changeCenter,
  });

  @override
  ConsumerState<_GraphView> createState() => _GraphViewState();
}

class _GraphViewState extends ConsumerState<_GraphView> {
  late final _view = GraphViewController(selectDefault: true)
    ..addListener(_changed);
  void _changed() => setState(() {});

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categories =
        ref.watch(categoryControllerProvider).value ?? const <Category>[];

    _view.prepare(widget.graph, widget.layout, context.theme, categories);
    final scene = _view.scene;
    final palette = _view.palette;
    final l10n = context.l10n;
    final local = widget.center != null;
    final selected = _view.selected;
    final select = _view.select;
    void changeCenter() => widget.changeCenter(scene.nodes[selected!].id);
    void cycle(int step) => select(((selected ?? 0) + step) % scene.nodeCount);
    final back = MButton(
      variant: .neutral,
      label: l10n.diary.graphBack,
      icon: const Icon(LucideIcons.chevronLeft, size: 14),
      onPressed: widget.back,
    );
    final segments = MSegmentedControl<bool>(
      selected: local,
      options: [
        MSegmentOption(value: false, label: l10n.diary.graphGlobal),
        MSegmentOption(value: true, label: l10n.diary.graphEgo),
      ],
      onChanged: (v) {
        if (!v) {
          widget.changeCenter(null);
        } else if (selected != null) {
          changeCenter();
        }
      },
    );
    final time = MSelect<GraphTimeFilter>(
      value: _view.time,
      options: [
        MSelectOption(value: GraphTimeFilter.all, label: l10n.diary.rangeAll),
        MSelectOption(
          value: GraphTimeFilter.last30,
          label: l10n.diary.rangeLast30,
        ),
        MSelectOption(
          value: GraphTimeFilter.thisYear,
          label: l10n.diary.rangeThisYear,
        ),
        MSelectOption(
          value: GraphTimeFilter.last365,
          label: l10n.diary.graphTimeLast365,
        ),
      ],
      onChanged: (v) => _view.filter(_view.categoryId, v),
    );
    final options = Builder(
      builder: (anchor) => MIconButton(
        tooltip: l10n.diary.graphView,
        tone: .plain,
        icon: const Icon(LucideIcons.slidersHorizontal, size: 16),
        onPressed: () => showGraphOptions(anchor, _view, showTime: false),
      ),
    );
    final toolbar = SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: .center,
        children: [
          back,
          segments,
          time,
          options,
          MChip(
            label: l10n.diary.categoryAll,
            selected: _view.categoryId == null,
            onTap: () => _view.filter(null, _view.time),
          ),
          for (final c in categories)
            MChip(
              label: c.categoryName,
              leading: DesktopCategoryMark(c),
              selected: _view.categoryId == c.id,
              onTap: () => _view.filter(c.id, _view.time),
            ),
        ],
      ),
    );
    Widget canvas() {
      if (widget.graph.isEmpty) {
        return MEmptyState(
          icon: LucideIcons.chartNetwork,
          title: local
              ? l10n.diary.graphNoLocalLinks
              : l10n.diary.graphEmptyTitle,
          description: l10n.diary.graphEmptyDesc,
          action: MButton(
            label: l10n.diary.graphEmptyAction,
            variant: .tonal,
            onPressed: widget.create,
          ),
        );
      }
      if (scene.isEmpty) {
        return GraphFilteredEmpty(onClear: () => _view.filter(null, .all));
      }
      return Stack(
        children: [
          Positioned.fill(
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                    cycle(-1),
                const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                    cycle(1),
                const SingleActivator(LogicalKeyboardKey.minus): () =>
                    _view.canvas.zoom(.8),
                const SingleActivator(LogicalKeyboardKey.equal): () =>
                    _view.canvas.zoom(1.25),
                if (selected != null)
                  const SingleActivator(LogicalKeyboardKey.enter): () =>
                      widget.openDiary(scene.nodes[selected].id),
              },
              child: Focus(
                autofocus: true,
                child: GraphCanvas(
                  scene: scene,
                  frame: _view.frame,
                  palette: palette,
                  controller: _view.canvas,
                  selected: selected,
                  showLabels: _view.showLabels,
                  desktop: true,
                  directionalHighlights: true,
                  onSelect: (i) {
                    if (i != null) select(i);
                  },
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 150,
            bottom: 16,
            child: Wrap(
              spacing: 8,
              children: [
                Text(
                  l10n.diary.graphCount(
                    nodes: scene.nodeCount,
                    edges: scene.edgeCount,
                  ),
                  style: context.theme.typography.bodySmall.textMuted,
                ),
                _legend(l10n.diary.graphOutgoing, palette.outgoing),
                _legend(l10n.diary.graphIncoming, palette.incoming),
              ],
            ),
          ),
          Positioned(
            right: 16,
            bottom: 16,
            child: MSurface.floating(
              child: Row(
                mainAxisSize: .min,
                children: [
                  MIconButton(
                    tooltip: l10n.media.zoomOut,
                    icon: const Icon(LucideIcons.minus, size: 14),
                    onPressed: () => _view.canvas.zoom(.8),
                  ),
                  MButton(
                    variant: .plain,
                    label: l10n.diary.graphFit,
                    onPressed: _view.canvas.fit,
                  ),
                  MIconButton(
                    tooltip: l10n.media.zoomIn,
                    icon: const Icon(LucideIcons.plus, size: 14),
                    onPressed: () => _view.canvas.zoom(1.25),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => Column(
              crossAxisAlignment: .stretch,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: box.maxHeight / 2),
                  child: toolbar,
                ),
                Expanded(child: canvas()),
              ],
            ),
          ),
        ),
        if (widget.details && selected != null) ...[
          const MDivider.vertical(),
          SizedBox(
            width: 300,
            child: _Inspector(
              key: ValueKey((scene.data, selected)),
              scene: scene,
              index: selected,
              categories: categories,
              select: select,
              center: changeCenter,
              open: () => widget.openDiary(scene.nodes[selected].id),
            ),
          ),
        ],
      ],
    );
  }

  Widget _legend(String label, Color color) => Row(
    mainAxisSize: .min,
    spacing: 4,
    children: [
      _Dot(color),
      Text(label, style: context.theme.typography.bodySmall.textMuted),
    ],
  );
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 7,
    height: 7,
    decoration: BoxDecoration(shape: .circle, color: color),
  );
}

class _Inspector extends ConsumerStatefulWidget {
  const _Inspector({
    super.key,
    required this.scene,
    required this.index,
    required this.categories,
    required this.select,
    required this.center,
    required this.open,
  });
  final GraphScene scene;
  final int index;
  final List<Category> categories;
  final ValueChanged<int> select;
  final VoidCallback center, open;

  @override
  ConsumerState<_Inspector> createState() => _InspectorState();
}

class _InspectorState extends ConsumerState<_Inspector> {
  final incoming = <int>[], outgoing = <int>[];
  late final Future<Map<String, DiarySummary>> details;

  @override
  void initState() {
    super.initState();
    final edges = widget.scene.edges;
    for (var i = 0; i < edges.length; i += 2) {
      if (edges[i] == widget.index) outgoing.add(edges[i + 1]);
      if (edges[i + 1] == widget.index) incoming.add(edges[i]);
    }
    details = _load();
  }

  Future<Map<String, DiarySummary>> _load() async {
    final repo = ref.read(diaryRepositoryProvider);
    final ids = [
      for (final i in {widget.index, ...outgoing, ...incoming})
        widget.scene.nodes[i].id,
    ];
    final result = <String, DiarySummary>{};
    for (var i = 0; i < ids.length && mounted; i += 128) {
      final rows = await repo.getDiariesByIds(ids.skip(i).take(128).toList());
      for (final d in rows) {
        result[d.id] = diarySummaryFromDiary(d);
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n,
        theme = context.theme,
        c = theme.colors,
        typo = theme.typography;
    final scene = widget.scene, node = scene.nodes[widget.index];
    final categories = {for (final cat in widget.categories) cat.id: cat};
    String subtitle(DiaryGraphNode n) => [
      formatDesktopFullDate(context, n.time),
      if (categories[n.categoryId] case final cat?) cat.categoryName,
    ].join(' · ');
    return FutureBuilder(
      future: details,
      builder: (context, snapshot) {
        String title(DiaryGraphNode n) {
          final row = snapshot.data?[n.id];
          final heading = row?.heading.trim() ?? '';
          if (heading.isNotEmpty) return heading;
          final first =
              row?.contentPreview.trim().split('\n').first ?? n.preview ?? '';
          return first.isEmpty ? l10n.common.untitled : first;
        }

        final entry = snapshot.data?[node.id];
        final excerpt = entry == null
            ? ''
            : entry.heading.isEmpty
            ? entry.contentPreview.trim().split('\n').skip(1).join(' ')
            : entry.contentPreview;
        List<Widget> links(String label, Color color, List<int> indices) => [
          const SizedBox(height: 18),
          const MListDivider(indent: 0, endIndent: 0),
          const SizedBox(height: 14),
          Row(
            spacing: 6,
            children: [
              _Dot(color),
              Text(
                '$label · ${indices.length}',
                style: typo.bodySmall.textMuted,
              ),
            ],
          ),
          for (final i in indices)
            MInkWell(
              onTap: () => widget.select(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Column(
                  crossAxisAlignment: .start,
                  spacing: 4,
                  children: [
                    Text(
                      title(scene.nodes[i]),
                      style: typo.bodyMedium.emphasized.text,
                      maxLines: 1,
                      overflow: .ellipsis,
                    ),
                    Text(
                      subtitle(scene.nodes[i]),
                      style: typo.bodySmall.textMuted,
                      maxLines: 1,
                      overflow: .ellipsis,
                    ),
                  ],
                ),
              ),
            ),
        ];
        final body = SliverList.list(
          children: [
            Row(
              spacing: 6,
              children: [
                _Dot(scene.colors[widget.index]),
                Expanded(
                  child: Text(subtitle(node), style: typo.bodySmall.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title(node),
              style: typo.titleMedium.emphasized.text,
              maxLines: 2,
              overflow: .ellipsis,
            ),
            if (excerpt.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                excerpt,
                style: typo.bodyMedium.textMuted,
                maxLines: 5,
                overflow: .ellipsis,
              ),
            ],
            if (snapshot.hasError)
              Text(l10n.common.loadFailed, style: typo.bodySmall.textMuted),
            const SizedBox(height: 16),
            MButton(
              variant: .tonal,
              label: l10n.diary.graphOpenDiary,
              onPressed: widget.open,
            ),
            ...links(l10n.diary.graphOutgoing, c.chartOutgoing, outgoing),
            ...links(l10n.diary.graphIncoming, c.chartIncoming, incoming),
          ],
        );
        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: DesktopPaneHeader(
                title: l10n.diary.graphPreview,
                actions: [
                  MButton(
                    variant: .neutral,
                    label: l10n.diary.graphSetAsCenter,
                    icon: const Icon(LucideIcons.focus, size: 14),
                    onPressed: scene.centerIndex == widget.index
                        ? null
                        : widget.center,
                  ),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
              sliver: body,
            ),
          ],
        );
      },
    );
  }
}
