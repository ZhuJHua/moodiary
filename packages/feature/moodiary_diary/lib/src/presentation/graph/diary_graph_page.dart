import 'dart:async';
import 'dart:typed_data';

import 'package:fast_core/graph.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/presentation/graph/graph_canvas.dart';
import 'package:moodiary_diary/src/presentation/graph/graph_info_card.dart';
import 'package:moodiary_diary/src/presentation/graph/graph_scene.dart';
import 'package:moodiary_diary/src/presentation/graph/graph_style.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_nav.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'diary_ego_graph_page.dart';

part 'desktop_diary_graph_page.dart';
part 'diary_graph_page.g.dart';

@riverpod
Future<DiaryGraphData> diaryGraph(Ref ref) async {
  final repo = ref.watch(diaryRepositoryProvider);
  Timer? debounce;
  final sub = repo.diaryEvents.listen((_) {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 400), ref.invalidateSelf);
  });
  ref.onDispose(() {
    debounce?.cancel();
    sub.cancel();
  });
  return repo.buildLinkGraph();
}

typedef _GraphLayout = Stream<Float32List> Function({
  required int nodeCount,
  required List<int> edges,
  required List<double> initialPositions,
  required GraphLayoutParams params,
});

class DiaryGraphPage extends ConsumerWidget {
  final _GraphLayout _layout;

  const DiaryGraphPage({super.key}) : _layout = layoutGraphStream;

  @visibleForTesting
  const DiaryGraphPage.withLayout(this._layout, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(diaryGraphProvider);
    return MScaffold(
      appBar: MAppBar(title: Text(context.l10n.diary.knowledgeGraph)),
      body: async.buildLoading(
        data: (graph) => graph.isEmpty
            ? const GraphEmptyState()
            : _GraphView(graph: graph, layout: _layout),
      ),
    );
  }
}

class GraphEmptyState extends StatelessWidget {
  const GraphEmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final cs = theme.colors;
    return Center(
      child: Column(
        mainAxisSize: .min,
        children: [
          SizedBox(
            width: 120,
            height: 88,
            child: CustomPaint(painter: _EmptyGlyph(cs.divider)),
          ),
          const SizedBox(height: 20),
          Text(
            context.l10n.diary.graphEmptyTitle,
            style: theme.typography.titleMedium.text,
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const .symmetric(horizontal: 40),
            child: Text(
              context.l10n.diary.graphEmptyDesc,
              textAlign: .center,
              style: theme.typography.bodySmall.textMuted,
            ),
          ),
          const SizedBox(height: 24),
          MButton(
            variant: .tonal,
            label: context.l10n.diary.graphEmptyAction,
            onPressed: () async {
              await const NewDiaryRoute().push(context);
            },
          ),
        ],
      ),
    );
  }
}

class _EmptyGlyph extends CustomPainter {
  final Color color;

  _EmptyGlyph(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = .stroke
      ..strokeWidth = 1.5
      ..isAntiAlias = true;
    final a = Offset(size.width * 0.16, size.height * 0.72);
    final b = Offset(size.width * 0.5, size.height * 0.2);
    final c = Offset(size.width * 0.86, size.height * 0.68);
    canvas.drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(size.width * 0.3, size.height * 0.32, b.dx, b.dy)
        ..moveTo(b.dx, b.dy)
        ..quadraticBezierTo(size.width * 0.78, size.height * 0.34, c.dx, c.dy),
      stroke,
    );
    canvas.drawCircle(a, 10, stroke);
    canvas.drawCircle(b, 14, stroke);
    canvas.drawCircle(c, 10, stroke);
  }

  @override
  bool shouldRepaint(covariant _EmptyGlyph old) => old.color != color;
}

enum _TimeFilter { all, last30, thisYear, last365 }

class _GraphView extends ConsumerStatefulWidget {
  final DiaryGraphData graph;
  final _GraphLayout layout;

  final DesktopDiaryGraphPage? desktop;
  final ValueChanged<String?>? changeCenter;
  final String? center;
  const _GraphView({
    super.key,
    required this.graph,
    required this.layout,
    this.desktop,
    this.center,
    this.changeCenter,
  });

  @override
  ConsumerState<_GraphView> createState() => _GraphViewState();
}

class _GraphViewState extends ConsumerState<_GraphView> {
  String? _categoryId;
  _TimeFilter _time = .all;
  GraphDensity _density = .normal;
  GraphColorMode _colorMode = .category;
  bool _showLabels = true;

  DiaryGraphData _sub = emptyGraphData;
  GraphScene? _scene;
  GraphPalette? _palette;
  List<Category> _categories = const [];
  int? _selected;
  bool _pendingLayout = true;

  final _frame = GraphFrame();
  final _canvas = GraphCanvasController();
  StreamSubscription<Float32List>? _layoutSub;

  final _memory = <String, Offset>{};

  @override
  void initState() {
    super.initState();
    _sub = filterGraph(widget.graph);
    if (widget.desktop != null && !_sub.isEmpty) {
      _selected = _sub.centerIndex ?? 0;
    }
  }

  @override
  void dispose() {
    _layoutSub?.cancel();
    _frame.dispose();
    _canvas.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _GraphView old) {
    super.didUpdateWidget(old);
    if (!identical(old.graph, widget.graph)) _invalidate(keepSelection: true);
  }

  void _ensureScene(MuiThemeData theme, List<Category> categories) {
    final palette = GraphPalette.of(theme.colors, edgeCount: _sub.edgeCount);
    if (_scene != null &&
        _palette == palette &&
        identical(_categories, categories)) {
      return;
    }
    _palette = palette;
    _categories = categories;
    _scene = .build(
      data: _sub,
      categories: categories,
      palette: palette,
      mode: _colorMode,
    );
  }

  void _selectNode(int index) => setState(() => _selected = index);
  void _filter(String? category, _TimeFilter time) => setState(() {
    _categoryId = category;
    _time = time;
    _invalidate(keepSelection: true);
  });

  void _invalidate({bool relayout = true, bool keepSelection = false}) {
    final selectedId =
        keepSelection && _selected != null && _selected! < _sub.nodeCount
        ? _sub.nodes[_selected!].id
        : null;
    _sub = filterGraph(
      widget.graph,
      categoryId: _categoryId,
      range: _timeRange(_time),
    );
    _scene = null;
    _palette = null;
    if (selectedId == null) {
      _selected = null;
    } else {
      final i = _sub.nodes.indexWhere((n) => n.id == selectedId);
      _selected = i < 0 ? null : i;
    }
    if (widget.desktop != null && !_sub.isEmpty) {
      _selected ??= _sub.centerIndex ?? 0;
    }
    _pendingLayout = relayout;
  }

  void _startLayout() {
    _layoutSub?.cancel();
    final scene = _scene;
    if (scene == null) return;
    if (scene.nodeCount == 0) {
      _frame.push(Float32List(0), settled: true);
      return;
    }
    final springLength = GraphTuning.springLength(_density);
    final seed = scene.centerIndex == 0
        ? layoutEgoRadial(scene).positions
        : seedByBfs(scene, springLength);
    var reused = 0;
    for (var i = 0; i < scene.nodeCount; i++) {
      final p = _memory[scene.nodes[i].id];
      if (p == null) continue;
      seed[i * 2] = p.dx;
      seed[i * 2 + 1] = p.dy;
      reused++;
    }
    final warm = reused > scene.nodeCount * 0.6;
    _frame.push(seed);

    final big = scene.nodeCount > GraphTuning.bigNodeCount;
    final iterations = big ? GraphTuning.bigIterations : GraphTuning.iterations;
    _layoutSub = widget
        .layout(
          nodeCount: scene.nodeCount,
          edges: scene.undirectedEdges,
          initialPositions: seed,
          params: GraphLayoutParams(
            iterations: iterations,
            theta: GraphTuning.theta,
            repulsion: GraphTuning.repulsion(_density),
            springLength: springLength,
            springStrength: GraphTuning.springStrength,
            gravity: GraphTuning.gravity(_density),
            collideRadius: GraphTuning.collideRadius(_density),
            velocityDecay: GraphTuning.velocityDecay,
            emitEvery: (iterations / GraphTuning.targetFrames).ceil().clamp(
              1,
              64,
            ),
            frameDelayMs: GraphTuning.frameDelayMs,
            initialAlpha: warm ? GraphTuning.refreshAlpha : 1.0,
            minStep: GraphTuning.minStepRatio,
            pinnedCount: scene.centerIndex == 0 ? 1 : 0,
            normalizeScale: true,
          ),
        )
        .listen(
          (f) {
            if (!mounted) return;
            _frame.push(f);
          },
          onError: (Object _, StackTrace _) {
            if (mounted) _frame.markSettled();
          },
          onDone: () {
            if (!mounted) return;
            _remember();
            _frame.markSettled();
          },
        );
  }

  void _remember() {
    final scene = _scene;
    final pos = _frame.positions;
    if (scene == null || pos.length != scene.nodeCount * 2) return;
    for (var i = 0; i < scene.nodeCount; i++) {
      _memory[scene.nodes[i].id] = Offset(pos[i * 2], pos[i * 2 + 1]);
    }
  }

  (DateTime, DateTime)? _timeRange(_TimeFilter f) {
    final now = DateTime.now();
    return switch (f) {
      .all => null,
      .last30 => (now.subtract(const Duration(days: 30)), now),
      .thisYear => (DateTime(now.year), now),
      .last365 => (now.subtract(const Duration(days: 365)), now),
    };
  }

  Future<void> _open(DiaryGraphNode n) async {
    final diary = await ref
        .read(diaryRepositoryProvider)
        .getDiaryByBusinessId(n.id);
    if (diary == null || !mounted) return;
    openDiaryDetail(context, diary.id);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final l10n = context.l10n;
    final categories =
        ref.watch(categoryControllerProvider).value ?? const <Category>[];
    _ensureScene(theme, categories);
    if (_pendingLayout) {
      _pendingLayout = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startLayout();
      });
    }
    final scene = _scene!;
    final palette = _palette!;
    if (widget.desktop case final host?) return _desktop(host, scene, palette);

    return Column(
      children: [
        Padding(
          padding: const .only(top: 8, bottom: 8),
          child: MChipBar<String?>(
            selected: _categoryId,
            onSelected: (v) => setState(() {
              _categoryId = v;
              _invalidate();
            }),
            items: [
              MChipData(value: null, label: l10n.diary.categoryAll),
              for (final c in categories)
                MChipData(
                  value: c.id,
                  label: c.categoryName,
                  accentColor: categoryColorOf(colorValue: c.color, id: c.id),
                ),
            ],
            fadeColor: theme.colors.background,
          ),
        ),
        Expanded(
          child: scene.nodeCount == 0
              ? _FilteredEmpty(
                  onClear: () => setState(() {
                    _categoryId = null;
                    _time = .all;
                    _invalidate();
                  }),
                )
              : Stack(
                  children: [
                    Positioned.fill(
                      child: GraphCanvas(
                        scene: scene,
                        frame: _frame,
                        palette: palette,
                        selected: _selected,
                        showLabels: _showLabels,
                        controller: _canvas,
                        onSelect: (i) => setState(() => _selected = i),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      bottom: 16,
                      child: AnimatedOpacity(
                        opacity: _selected == null ? 1 : 0,
                        duration: const Duration(milliseconds: 160),
                        child: Text(
                          l10n.diary.graphCount(
                            nodes: scene.nodeCount,
                            edges: scene.edgeCount,
                          ),
                          style: theme.typography.labelSmall.textMuted,
                        ),
                      ),
                    ),
                    Positioned(
                      right: 16,
                      bottom: 16,
                      child: Column(
                        mainAxisSize: .min,
                        children: [
                          ListenableBuilder(
                            listenable: _canvas,
                            builder: (_, _) => AnimatedScale(
                              scale: _canvas.userMoved ? 1 : 0,
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeOut,
                              child: _MiniFab(
                                tooltip: l10n.diary.graphResetCamera,
                                icon: LucideIcons.focus,
                                onTap: _canvas.fit,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Builder(
                            builder: (buttonContext) => _MiniFab(
                              tooltip: l10n.diary.graphView,
                              icon: LucideIcons.slidersHorizontal,
                              onTap: () => _openViewSheet(buttonContext),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_selected != null)
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 12,
                        child: GraphInfoCard(
                          node: scene.nodes[_selected!],
                          accent: scene.colors[_selected!],
                          outgoing: _countDirected(
                            scene,
                            _selected!,
                            out: true,
                          ),
                          incoming: _countDirected(
                            scene,
                            _selected!,
                            out: false,
                          ),
                          onOpen: () => _open(scene.nodes[_selected!]),
                          onCenter: () => DiaryGraphRoute(
                            diaryId: scene.nodes[_selected!].id,
                          ).push(context),
                          onClose: () => setState(() => _selected = null),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  static int _countDirected(GraphScene scene, int i, {required bool out}) {
    var c = 0;
    for (var k = 0; k < scene.edgeCount; k++) {
      final a = scene.edges[k * 2], b = scene.edges[k * 2 + 1];
      if (out ? a == i : b == i) c++;
    }
    return c;
  }

  Future<void> _openViewSheet(BuildContext anchorContext) async {
    final l10n = context.l10n;
    await MPopover.show<void>(
      anchorContext,
      anchor: .widget(anchorContext),
      builder: (popoverContext) => StatefulBuilder(
        builder: (popoverContext, setPopover) {
          void apply(VoidCallback change, {bool relayout = false}) {
            setPopover(change);
            if (relayout) {
              setState(_invalidate);
            } else {
              setState(() {
                _scene = null;
                _palette = null;
              });
            }
          }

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
                    if (widget.desktop == null)
                      _SheetGroup(
                        label: l10n.diary.rangeAll,
                        icon: LucideIcons.clock,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final value in _TimeFilter.values)
                              MChip(
                                maxLines: 2,
                                label: switch (value) {
                                  _TimeFilter.all => l10n.diary.rangeAll,
                                  _TimeFilter.last30 => l10n.diary.rangeLast30,
                                  _TimeFilter.thisYear =>
                                    l10n.diary.rangeThisYear,
                                  _TimeFilter.last365 =>
                                    l10n.diary.graphTimeLast365,
                                },
                                selected: _time == value,
                                onTap: () {
                                  if (_time != value) {
                                    apply(() => _time = value, relayout: true);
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
                        selected: _density,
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
                          if (_density == value) return;
                          apply(() {
                            _density = value;
                            _memory.clear();
                          }, relayout: true);
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    _SheetGroup(
                      label: l10n.diary.graphColorBy,
                      icon: LucideIcons.palette,
                      child: MSegmentedControl<GraphColorMode>(
                        selected: _colorMode,
                        options: [
                          MSegmentOption(
                            value: GraphColorMode.category,
                            label: l10n.common.category,
                          ),
                          MSegmentOption(
                            value: GraphColorMode.time,
                            label: l10n.diary.graphColorByTime,
                          ),
                          MSegmentOption(
                            value: GraphColorMode.plain,
                            label: l10n.diary.graphColorByPlain,
                          ),
                        ],
                        onChanged: (value) {
                          if (_colorMode == value) return;
                          apply(() => _colorMode = value);
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    MSwitchField(
                      label: l10n.diary.graphShowLabels,
                      value: _showLabels,
                      onChanged: (v) => apply(() => _showLabels = v),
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

class _MiniFab extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  const _MiniFab({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MFab(
      size: .small,
      heroTag: null,
      tooltip: tooltip,
      tone: .surface,
      onPressed: onTap,
      icon: Icon(icon),
    );
  }
}

class _FilteredEmpty extends StatelessWidget {
  final VoidCallback onClear;

  const _FilteredEmpty({required this.onClear});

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
