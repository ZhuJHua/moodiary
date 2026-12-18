part of 'diary_graph_page.dart';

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
  final _GraphLayout _layout;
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
          desktop: widget,
          center: center,
          changeCenter: (id) => setState(() => center = id),
        ),
      ),
    );
  }
}

extension on _GraphViewState {
  Widget _desktop(
    DesktopDiaryGraphPage host,
    GraphScene scene,
    GraphPalette palette,
  ) {
    final t = context.l10n;
    final local = widget.center != null;
    final selected = _selected;
    final select = _selectNode;
    void changeCenter() => widget.changeCenter!(scene.nodes[selected!].id);
    void cycle(int step) => select(((selected ?? 0) + step) % scene.nodeCount);
    final toolbar = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: LayoutBuilder(
        builder: (context, box) {
          final back = MButton(
            variant: .neutral,
            label: t.diary.graphBack,
            icon: const Icon(LucideIcons.chevronLeft, size: 14),
            onPressed: host.back,
          );
          final segments = MSegmentedControl<bool>(
            selected: local,
            options: [
              MSegmentOption(value: false, label: t.diary.graphGlobal),
              MSegmentOption(value: true, label: t.diary.graphEgo),
            ],
            onChanged: (v) {
              if (!v) {
                widget.changeCenter!(null);
              } else if (selected != null) {
                changeCenter();
              }
            },
          );
          final categories = MChipBar<String?>(
            selected: _categoryId,
            padding: EdgeInsets.zero,
            items: [
              MChipData(value: null, label: t.diary.categoryAll),
              for (final c in _categories)
                MChipData(
                  value: c.id,
                  label: c.categoryName,
                  accentColor: categoryColorOf(colorValue: c.color, id: c.id),
                ),
            ],
            onSelected: (id) => _filter(id, _time),
          );
          final time = MSelect<_TimeFilter>(
            value: _time,
            options: [
              MSelectOption(value: _TimeFilter.all, label: t.diary.rangeAll),
              MSelectOption(
                value: _TimeFilter.last30,
                label: t.diary.rangeLast30,
              ),
              MSelectOption(
                value: _TimeFilter.thisYear,
                label: t.diary.rangeThisYear,
              ),
              MSelectOption(
                value: _TimeFilter.last365,
                label: t.diary.graphTimeLast365,
              ),
            ],
            onChanged: (v) => _filter(_categoryId, v),
          );
          final options = Builder(
            builder: (anchor) => MIconButton(
              tooltip: t.diary.graphView,
              tone: .tonal,
              icon: const Icon(LucideIcons.slidersHorizontal, size: 16),
              onPressed: () => _openViewSheet(anchor),
            ),
          );
          if (box.maxWidth < 660) {
            return Column(
              spacing: 6,
              children: [
                Wrap(spacing: 6, children: [back, segments]),
                Row(
                  spacing: 6,
                  children: [
                    Expanded(child: categories),
                    time,
                    options,
                  ],
                ),
              ],
            );
          }
          return Row(
            spacing: 8,
            children: [
              back,
              segments,
              Expanded(child: categories),
              time,
              options,
            ],
          );
        },
      ),
    );
    Widget canvas() {
      if (widget.graph.isEmpty) {
        return MEmptyState(
          icon: LucideIcons.chartNetwork,
          title: local ? t.diary.graphNoLocalLinks : t.diary.graphEmptyTitle,
          description: t.diary.graphEmptyDesc,
          action: MButton(
            label: t.diary.graphEmptyAction,
            variant: .tonal,
            onPressed: host.create,
          ),
        );
      }
      if (scene.isEmpty) {
        return _FilteredEmpty(onClear: () => _filter(null, .all));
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
                    _canvas.zoom(.8),
                const SingleActivator(LogicalKeyboardKey.equal): () =>
                    _canvas.zoom(1.25),
                if (selected != null)
                  const SingleActivator(LogicalKeyboardKey.enter): () =>
                      host.openDiary(scene.nodes[selected].id),
              },
              child: Focus(
                autofocus: true,
                child: GraphCanvas(
                  scene: scene,
                  frame: _frame,
                  palette: palette,
                  controller: _canvas,
                  selected: selected,
                  showLabels: _showLabels,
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
                  t.diary.graphCount(
                    nodes: scene.nodeCount,
                    edges: scene.edgeCount,
                  ),
                  style: context.theme.typography.bodySmall.textMuted,
                ),
                _legend(t.diary.graphOutgoing, palette.outgoing),
                _legend(t.diary.graphIncoming, palette.incoming),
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
                    tooltip: t.media.zoomOut,
                    icon: const Icon(LucideIcons.minus, size: 14),
                    onPressed: () => _canvas.zoom(.8),
                  ),
                  MButton(
                    variant: .plain,
                    label: t.diary.graphFit,
                    onPressed: _canvas.fit,
                  ),
                  MIconButton(
                    tooltip: t.media.zoomIn,
                    icon: const Icon(LucideIcons.plus, size: 14),
                    onPressed: () => _canvas.zoom(1.25),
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
          child: Column(
            children: [
              toolbar,
              Expanded(child: canvas()),
            ],
          ),
        ),
        if (host.details && selected != null) ...[
          const MDivider.vertical(),
          SizedBox(
            width: 300,
            child: _Inspector(
              key: ValueKey((scene.data, selected)),
              scene: scene,
              index: selected,
              categories: _categories,
              select: select,
              center: changeCenter,
              open: () => host.openDiary(scene.nodes[selected].id),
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
    final t = context.l10n,
        theme = context.theme,
        c = theme.colors,
        typo = theme.typography;
    final scene = widget.scene, node = scene.nodes[widget.index];
    final categories = {for (final cat in widget.categories) cat.id: cat};
    String subtitle(DiaryGraphNode n) => [
      TimeFormat.longDate(n.time.toLocal()),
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
          return first.isEmpty ? t.common.untitled : first;
        }

        final entry = snapshot.data?[node.id];
        final excerpt = entry == null
            ? ''
            : entry.heading.isEmpty
            ? entry.contentPreview.trim().split('\n').skip(1).join(' ')
            : entry.contentPreview;
        List<Widget> links(String label, Color color, List<int> indices) => [
          const SizedBox(height: 18),
          const MListDivider(),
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
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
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
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    t.diary.graphPreview,
                    style: typo.bodyMedium.emphasized.text,
                  ),
                ),
                MButton(
                  variant: .neutral,
                  label: t.diary.graphSetAsCenter,
                  icon: const Icon(LucideIcons.focus, size: 14),
                  onPressed: scene.centerIndex == widget.index
                      ? null
                      : widget.center,
                ),
              ],
            ),
            const SizedBox(height: 14),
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
              Text(t.common.loadFailed, style: typo.bodySmall.textMuted),
            const SizedBox(height: 16),
            MButton(
              variant: .tonal,
              label: t.diary.graphOpenDiary,
              onPressed: widget.open,
            ),
            ...links(t.diary.graphOutgoing, c.chartOutgoing, outgoing),
            ...links(t.diary.graphIncoming, c.chartIncoming, incoming),
          ],
        );
      },
    );
  }
}
