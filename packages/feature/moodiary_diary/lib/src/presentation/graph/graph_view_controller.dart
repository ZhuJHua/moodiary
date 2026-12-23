import 'dart:async';
import 'dart:typed_data';

import 'package:fast_core/graph.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_diary/src/presentation/graph/graph_canvas.dart';
import 'package:moodiary_diary/src/presentation/graph/graph_scene.dart';
import 'package:moodiary_diary/src/presentation/graph/graph_style.dart';
import 'package:moodiary_models/moodiary_models.dart';

typedef GraphLayout = Stream<Float32List> Function({
  required int nodeCount,
  required List<int> edges,
  required List<double> initialPositions,
  required GraphLayoutParams params,
});

enum GraphTimeFilter { all, last30, thisYear, last365 }

class GraphViewController extends ChangeNotifier {
  GraphViewController({required this.selectDefault});
  final bool selectDefault;
  late GraphLayout _layout;
  DiaryGraphData? _graph;
  bool _disposed = false;
  String? _categoryId;
  GraphTimeFilter _time = .all;
  GraphDensity _density = .normal;
  GraphColorMode _colorMode = .category;
  bool _showLabels = true;

  DiaryGraphData _sub = emptyGraphData;
  GraphScene? _scene;
  GraphPalette? _palette;
  List<Category> _categories = const [];
  int? _selected;
  bool _pendingLayout = true;

  final frame = GraphFrame();
  final canvas = GraphCanvasController();
  StreamSubscription<Float32List>? _layoutSub;

  final _memory = <String, Offset>{};

  GraphPalette get palette => _palette!;
  GraphScene get scene => _scene!;
  String? get categoryId => _categoryId;
  GraphTimeFilter get time => _time;
  GraphDensity get density => _density;
  GraphColorMode get colorMode => _colorMode;
  bool get showLabels => _showLabels;
  int? get selected => _selected;

  void prepare(
    DiaryGraphData graph,
    GraphLayout layout,
    MuiThemeData theme,
    List<Category> categories,
  ) {
    _layout = layout;
    if (!identical(graph, _graph)) {
      _graph = graph;
      _invalidate(keepSelection: true);
    }
    _ensureScene(theme, categories);
    if (_pendingLayout) {
      _pendingLayout = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) _startLayout();
      });
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _layoutSub?.cancel();
    frame.dispose();
    canvas.dispose();
    super.dispose();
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

  void select(int? index) {
    _selected = index;
    notifyListeners();
  }

  void filter(
    String? category,
    GraphTimeFilter time, {
    bool keepSelection = true,
  }) {
    _categoryId = category;
    _time = time;
    _invalidate(keepSelection: keepSelection);
    notifyListeners();
  }

  void setDensity(GraphDensity value) {
    _density = value;
    _memory.clear();
    _invalidate();
    notifyListeners();
  }

  void setColorMode(GraphColorMode value) {
    _colorMode = value;
    _scene = null;
    _palette = null;
    notifyListeners();
  }

  void setLabels(bool value) {
    _showLabels = value;
    _scene = null;
    _palette = null;
    notifyListeners();
  }

  void _invalidate({bool keepSelection = false}) {
    final selectedId =
        keepSelection && _selected != null && _selected! < _sub.nodeCount
        ? _sub.nodes[_selected!].id
        : null;
    _sub = filterGraph(
      _graph!,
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
    if (selectDefault && !_sub.isEmpty) {
      _selected ??= _sub.centerIndex ?? 0;
    }
    _pendingLayout = true;
  }

  void _startLayout() {
    _layoutSub?.cancel();
    final scene = _scene;
    if (scene == null) return;
    if (scene.nodeCount == 0) {
      frame.push(Float32List(0), settled: true);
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
    frame.push(seed);

    final big = scene.nodeCount > GraphTuning.bigNodeCount;
    final iterations = big ? GraphTuning.bigIterations : GraphTuning.iterations;
    _layoutSub =
        _layout(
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
        ).listen(
          (f) {
            if (_disposed) return;
            frame.push(f);
          },
          onError: (Object _, StackTrace _) {
            if (!_disposed) frame.markSettled();
          },
          onDone: () {
            if (_disposed) return;
            _remember();
            frame.markSettled();
          },
        );
  }

  void _remember() {
    final scene = _scene;
    final pos = frame.positions;
    if (scene == null || pos.length != scene.nodeCount * 2) return;
    for (var i = 0; i < scene.nodeCount; i++) {
      _memory[scene.nodes[i].id] = Offset(pos[i * 2], pos[i * 2 + 1]);
    }
  }

  (DateTime, DateTime)? _timeRange(GraphTimeFilter f) {
    final now = DateTime.now();
    return switch (f) {
      .all => null,
      .last30 => (now.subtract(const Duration(days: 30)), now),
      .thisYear => (DateTime(now.year), now),
      .last365 => (now.subtract(const Duration(days: 365)), now),
    };
  }
}
