import 'dart:async';

import 'package:fast_core/graph.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/presentation/graph/graph_canvas.dart';
import 'package:moodiary_diary/src/presentation/graph/graph_info_card.dart';
import 'package:moodiary_diary/src/presentation/graph/graph_scene.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_nav.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';

import 'graph_options.dart';
import 'graph_providers.dart';
import 'graph_view_controller.dart';

class MobileDiaryGraphPage extends ConsumerWidget {
  final GraphLayout _layout;

  const MobileDiaryGraphPage({super.key}) : _layout = layoutGraphStream;

  @visibleForTesting
  const MobileDiaryGraphPage.withLayout(this._layout, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(diaryGraphProvider);
    return MScaffold(
      appBar: MAppBar(title: Text(context.l10n.diary.knowledgeGraph)),
      body: async.buildLoading(
        data: (graph) => graph.isEmpty
            ? const _GraphEmptyState()
            : _GraphView(graph: graph, layout: _layout),
      ),
    );
  }
}

class _GraphEmptyState extends StatelessWidget {
  const _GraphEmptyState();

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

class _GraphView extends ConsumerStatefulWidget {
  final DiaryGraphData graph;
  final GraphLayout layout;
  const _GraphView({required this.graph, required this.layout});

  @override
  ConsumerState<_GraphView> createState() => _GraphViewState();
}

class _GraphViewState extends ConsumerState<_GraphView> {
  late final _view = GraphViewController(selectDefault: false)
    ..addListener(_changed);
  void _changed() => setState(() {});

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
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

    _view.prepare(widget.graph, widget.layout, context.theme, categories);
    final scene = _view.scene;
    final palette = _view.palette;

    final selected = _view.selected;
    return Column(
      children: [
        Padding(
          padding: const .only(top: 8, bottom: 8),
          child: MChipBar<String?>(
            selected: _view.categoryId,
            onSelected: (v) =>
                _view.filter(v, _view.time, keepSelection: false),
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
              ? GraphFilteredEmpty(
                  onClear: () => _view.filter(null, .all, keepSelection: false),
                )
              : Stack(
                  children: [
                    Positioned.fill(
                      child: GraphCanvas(
                        scene: scene,
                        frame: _view.frame,
                        palette: palette,
                        selected: selected,
                        showLabels: _view.showLabels,
                        controller: _view.canvas,
                        onSelect: (i) => _view.select(i),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      bottom: 16,
                      child: AnimatedOpacity(
                        opacity: selected == null ? 1 : 0,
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
                            listenable: _view.canvas,
                            builder: (_, _) => AnimatedScale(
                              scale: _view.canvas.userMoved ? 1 : 0,
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeOut,
                              child: _MiniFab(
                                tooltip: l10n.diary.graphResetCamera,
                                icon: LucideIcons.focus,
                                onTap: _view.canvas.fit,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Builder(
                            builder: (buttonContext) => _MiniFab(
                              tooltip: l10n.diary.graphView,
                              icon: LucideIcons.slidersHorizontal,
                              onTap: () => showGraphOptions(
                                buttonContext,
                                _view,
                                showTime: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (selected != null)
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 12,
                        child: GraphInfoCard(
                          node: scene.nodes[selected],
                          accent: scene.colors[selected],
                          outgoing: _countDirected(scene, selected, out: true),
                          incoming: _countDirected(scene, selected, out: false),
                          onOpen: () => _open(scene.nodes[selected]),
                          onCenter: () =>
                              DiaryGraphRoute(diaryId: scene.nodes[selected].id)
                                  .push(context),
                          onClose: () => _view.select(null),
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
