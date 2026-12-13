import 'dart:async' show scheduleMicrotask;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:moodiary_diary/src/application/timeline_group.dart';
import 'package:mui/mui.dart';

/// Tracks mounted timeline items inside the viewport so
/// [TimelineStickyHeaderHost] can position pinned and in-flow month headers
/// directly from the current frame's layout.
class TimelineStickyProbes {
  final Map<String, _RenderItemProbe> _items = {};

  /// Bottom edge (in viewport local coordinates) of the active pinned header.
  double pinnedBottom = 0;

  /// True when the latest pointer-down landed on the active pinned header.
  bool pointerOnPinnedHeader = false;
  int _pointerSeq = 0;

  void recordPointerDown(double dy) {
    _pointerSeq++;
    pointerOnPinnedHeader = dy >= 0 && dy < pinnedBottom;
  }

  void clearPointerAfterDispatch() {
    if (!pointerOnPinnedHeader) return;
    final seq = _pointerSeq;
    scheduleMicrotask(() {
      if (_pointerSeq == seq) pointerOnPinnedHeader = false;
    });
  }

  _RenderTimelineLayoutBeacon? _beacon;
  _RenderStickyHeaderLayer? _overlay;
  bool _postFrameScheduled = false;

  void _syncDepth() {
    final beacon = _beacon;
    final overlay = _overlay;
    if (beacon != null &&
        overlay != null &&
        beacon.attached &&
        overlay.attached &&
        beacon.owner == overlay.owner) {
      beacon.syncOverlayDepth(overlay);
    }
  }

  /// Schedules a post-frame overlay sync if the viewport or a probed item
  /// relaid out while the overlay itself was not marked dirty (e.g. an async
  /// place/image height change inside a stationary reverse-side tile).
  void scheduleSyncIfIdle() {
    final overlay = _overlay;
    if (overlay == null ||
        !overlay.attached ||
        overlay.needsSync ||
        _postFrameScheduled) {
      return;
    }
    _postFrameScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _postFrameScheduled = false;
      final current = _overlay;
      if (current != null && current.attached) current.requestSync();
    });
  }
}

/// Wraps each timeline list item (optional month-header spacer + diary row) and
/// reports its height and month-start flag to [TimelineStickyProbes].
class TimelineItemProbe extends SingleChildRenderObjectWidget {
  const TimelineItemProbe({
    super.key,
    required this.probes,
    required this.id,
    required this.startsMonth,
    required super.child,
  });

  final TimelineStickyProbes probes;
  final String id;
  final bool startsMonth;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderItemProbe(probes, id, startsMonth);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderItemProbe).bind(probes, id, startsMonth);
}

class _RenderItemProbe extends RenderProxyBox {
  _RenderItemProbe(this._probes, this._id, this.startsMonth);

  TimelineStickyProbes _probes;
  String _id;
  bool startsMonth;
  double lastHeight = 0;

  void bind(TimelineStickyProbes next, String nextId, bool nextStartsMonth) {
    startsMonth = nextStartsMonth;
    if (identical(next, _probes) && _id == nextId) return;
    _unregister();
    _probes = next;
    _id = nextId;
    if (attached) _probes._items[_id] = this;
  }

  void _unregister() {
    if (identical(_probes._items[_id], this)) _probes._items.remove(_id);
  }

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (lastHeight != height) {
      lastHeight = height;
      _probes.scheduleSyncIfIdle();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _probes._items[_id] = this;
  }

  @override
  void detach() {
    _unregister();
    super.detach();
  }
}

/// Zero-extent sliver placed inside [CustomScrollView] so the sticky header
/// overlay always has greater render-tree depth than [RenderViewport] and runs
/// right after the viewport finishes laying out in the same frame.
class TimelineLayoutBeacon extends LeafRenderObjectWidget {
  const TimelineLayoutBeacon({super.key, required this.probes});

  final TimelineStickyProbes probes;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTimelineLayoutBeacon(probes);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderTimelineLayoutBeacon).probes = probes;
}

class _RenderTimelineLayoutBeacon extends RenderSliver {
  _RenderTimelineLayoutBeacon(this._probes);

  TimelineStickyProbes _probes;

  void syncOverlayDepth(RenderObject overlay) => redepthChild(overlay);

  set probes(TimelineStickyProbes value) {
    if (identical(_probes, value)) return;
    _unregister();
    _probes = value;
    if (attached) {
      _probes._beacon = this;
      _probes._syncDepth();
    }
  }

  RenderViewport? get viewport =>
      parent is RenderViewport ? parent! as RenderViewport : null;

  void _unregister() {
    if (identical(_probes._beacon, this)) _probes._beacon = null;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _probes._beacon = this;
    _probes._syncDepth();
  }

  @override
  void detach() {
    _unregister();
    super.detach();
  }

  @override
  void redepthChildren() {
    super.redepthChildren();
    _probes._syncDepth();
  }

  @override
  void performLayout() {
    geometry = SliverGeometry.zero;
    _probes.scheduleSyncIfIdle();
  }
}

/// Overlays pinned and in-flow month headers over a [CustomScrollView] so both
/// forward and reverse scrolling share identical sticky header behavior.
class TimelineStickyHeaderHost extends StatelessWidget {
  const TimelineStickyHeaderHost({
    super.key,
    required this.probes,
    required this.scrollListenable,
    required this.months,
    required this.monthIndexById,
    required this.counts,
    required this.headerHeight,
    required this.headerBuilder,
    required this.child,
  });

  final TimelineStickyProbes probes;
  final Listenable scrollListenable;
  final List<TimelineMonth> months;
  final Map<String, int> monthIndexById;
  final Map<DateTime, int>? counts;
  final double headerHeight;
  final Widget Function(BuildContext context, DateTime month) headerBuilder;
  final Widget child;

  @override
  Widget build(BuildContext context) => Listener(
    behavior: .translucent,
    onPointerDown: (event) => probes.recordPointerDown(event.localPosition.dy),
    onPointerUp: (_) => probes.clearPointerAfterDispatch(),
    onPointerCancel: (_) => probes.clearPointerAfterDispatch(),
    child: Stack(
      fit: .expand,
      children: [
        child,
        Positioned.fill(
          child: ClipRect(
            child: _StickyHeaderLayer(
              probes: probes,
              scrollListenable: scrollListenable,
              months: months,
              monthIndexById: monthIndexById,
              counts: counts,
              headerHeight: headerHeight,
              headerBuilder: headerBuilder,
            ),
          ),
        ),
      ],
    ),
  );
}

class _VisibleMonths {
  const _VisibleMonths(this.months);

  final List<DateTime> months;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is _VisibleMonths && listEquals(months, other.months));

  @override
  int get hashCode => Object.hashAll(months);
}

class _StickyHeaderLayer extends AbstractLayoutBuilder<_VisibleMonths> {
  const _StickyHeaderLayer({
    required this.probes,
    required this.scrollListenable,
    required this.months,
    required this.monthIndexById,
    required this.counts,
    required this.headerHeight,
    required this.headerBuilder,
  });

  final TimelineStickyProbes probes;
  final Listenable scrollListenable;
  final List<TimelineMonth> months;
  final Map<String, int> monthIndexById;
  final Map<DateTime, int>? counts;
  final double headerHeight;
  final Widget Function(BuildContext context, DateTime month) headerBuilder;

  @override
  Widget Function(BuildContext context, _VisibleMonths layoutInfo)
  get builder =>
      (context, info) => _StickyHeaderStack(
        headerHeight: headerHeight,
        children: [
          for (final month in info.months)
            KeyedSubtree(
              key: ValueKey(month),
              child: headerBuilder(context, month),
            ),
        ],
      );

  @override
  bool updateShouldRebuild(covariant _StickyHeaderLayer oldWidget) =>
      oldWidget.counts != counts || oldWidget.headerHeight != headerHeight;

  @override
  RenderAbstractLayoutBuilderMixin<_VisibleMonths, RenderBox>
  createRenderObject(BuildContext context) => _RenderStickyHeaderLayer(
    probes,
    scrollListenable,
    months,
    monthIndexById,
    headerHeight,
  );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderStickyHeaderLayer renderObject,
  ) {
    renderObject.updateConfig(
      probes: probes,
      scrollListenable: scrollListenable,
      months: months,
      monthIndexById: monthIndexById,
      headerHeight: headerHeight,
    );
  }
}

class _RenderStickyHeaderLayer extends RenderBox
    with
        RenderObjectWithChildMixin<RenderBox>,
        RenderObjectWithLayoutCallbackMixin,
        RenderAbstractLayoutBuilderMixin<_VisibleMonths, RenderBox> {
  _RenderStickyHeaderLayer(
    this._probes,
    this._scrollListenable,
    this._months,
    this._monthIndexById,
    this._headerHeight,
  );

  TimelineStickyProbes _probes;
  Listenable _scrollListenable;
  List<TimelineMonth> _months;
  Map<String, int> _monthIndexById;
  double _headerHeight;
  _VisibleMonths _layoutInfo = const _VisibleMonths([]);
  bool _needsSync = true;

  bool get needsSync => _needsSync;

  @override
  _VisibleMonths get layoutInfo => _layoutInfo;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  void requestSync() {
    _needsSync = true;
    markNeedsLayout();
  }

  void updateConfig({
    required TimelineStickyProbes probes,
    required Listenable scrollListenable,
    required List<TimelineMonth> months,
    required Map<String, int> monthIndexById,
    required double headerHeight,
  }) {
    if (!identical(_probes, probes)) {
      _unregisterOverlay();
      _probes = probes;
      if (attached) {
        _probes._overlay = this;
        _probes._syncDepth();
      }
    }
    if (!identical(_scrollListenable, scrollListenable)) {
      if (attached) _scrollListenable.removeListener(requestSync);
      _scrollListenable = scrollListenable;
      if (attached) _scrollListenable.addListener(requestSync);
    }
    _months = months;
    _monthIndexById = monthIndexById;
    _headerHeight = headerHeight;
    requestSync();
  }

  void _unregisterOverlay() {
    if (identical(_probes._overlay, this)) _probes._overlay = null;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _probes._overlay = this;
    _scrollListenable.addListener(requestSync);
    _probes._syncDepth();
  }

  @override
  void detach() {
    _scrollListenable.removeListener(requestSync);
    _unregisterOverlay();
    super.detach();
  }

  @override
  void redepthChildren() {
    _probes._syncDepth();
    super.redepthChildren();
  }

  /// Computes [item]'s top offset in [viewport] coordinates without calling
  /// [RenderBox.size] on other subtrees during layout.
  double? _itemDyInViewport(_RenderItemProbe item, RenderViewport viewport) {
    if (!item.attached || !item.hasSize) return null;
    RenderBox sliverChild = item;
    while (sliverChild.parent is RenderBox) {
      sliverChild = sliverChild.parent! as RenderBox;
    }
    final sliver = sliverChild.parent;
    if (sliver is! RenderSliverMultiBoxAdaptor ||
        !sliver.attached ||
        sliver.geometry == null ||
        !sliver.geometry!.visible) {
      return null;
    }
    final parentData = sliverChild.parentData;
    if (parentData is! SliverMultiBoxAdaptorParentData ||
        parentData.keptAlive ||
        parentData.layoutOffset == null) {
      return null;
    }
    var dy = parentData.layoutOffset! - sliver.constraints.scrollOffset;
    if (sliver.constraints.growthDirection == GrowthDirection.reverse) {
      dy = sliver.geometry!.paintExtent - item.lastHeight - dy;
    }
    RenderObject? node = sliver;
    while (node != null && node != viewport) {
      final parent = node.parent;
      if (parent == null) return null;
      final pd = node.parentData;
      if (pd is SliverPhysicalParentData) {
        dy += pd.paintOffset.dy;
      }
      node = parent;
    }
    if (node != viewport) return null;
    return dy.isFinite ? dy : null;
  }

  (List<DateTime>, List<double>) _computeHeaders() {
    final viewport = _probes._beacon?.viewport;
    final viewportHeight = size.height;
    if (viewport == null ||
        _months.isEmpty ||
        viewportHeight <= 0 ||
        _headerHeight <= 0) {
      _probes.pinnedBottom = 0;
      return (const [], const []);
    }

    final slotTops = <int, double>{};
    var bestTop = double.infinity;
    var bestStartsMonth = false;
    var bestMonth = -1;

    for (final MapEntry(key: id, value: item) in _probes._items.entries) {
      final monthIdx = _monthIndexById[id];
      if (monthIdx == null) continue;
      final top = _itemDyInViewport(item, viewport);
      if (top == null) continue;
      if (item.startsMonth) {
        slotTops[monthIdx] = top;
      }
      if (top + item.lastHeight <= 0) continue;
      if (top < bestTop) {
        bestTop = top;
        bestStartsMonth = item.startsMonth;
        bestMonth = monthIdx;
      }
    }

    int? activeMonth;
    if (bestMonth >= 0) {
      activeMonth = bestStartsMonth && bestTop > 0
          ? (bestMonth > 0 ? bestMonth - 1 : null)
          : bestMonth;
    }

    final visibleMonths = <DateTime>[];
    final offsets = <double>[];

    if (activeMonth != null) {
      final nextTop = slotTops[activeMonth + 1];
      final activeY = nextTop != null && nextTop < _headerHeight
          ? nextTop - _headerHeight
          : 0.0;
      visibleMonths.add(_months[activeMonth].month);
      offsets.add(activeY);
      _probes.pinnedBottom = (activeY + _headerHeight).clamp(
        0.0,
        _headerHeight,
      );
    } else {
      _probes.pinnedBottom = 0;
    }

    final sortedSlots = slotTops.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    for (final MapEntry(key: monthIdx, value: top) in sortedSlots) {
      if (monthIdx == activeMonth) continue;
      if (top <= 0 || top >= viewportHeight) continue;
      visibleMonths.add(_months[monthIdx].month);
      offsets.add(top);
    }

    return (visibleMonths, offsets);
  }

  @override
  void performLayout() {
    _needsSync = false;
    final (visibleMonths, offsets) = _computeHeaders();
    _layoutInfo = _VisibleMonths(visibleMonths);
    runLayoutCallback();
    if (child case final _RenderStickyHeaderStack stack?) {
      stack.setOffsets(offsets);
      stack.layout(BoxConstraints.tight(size));
      stack.positionChildren();
    }
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child != null) {
      context.paintChild(child!, offset);
    }
  }
}

class _StickyHeaderStack extends MultiChildRenderObjectWidget {
  const _StickyHeaderStack({
    required this.headerHeight,
    required super.children,
  });

  final double headerHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderStickyHeaderStack(headerHeight);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderStickyHeaderStack).headerHeight = headerHeight;
  }
}

class _StickyHeaderParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderStickyHeaderStack extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _StickyHeaderParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _StickyHeaderParentData> {
  _RenderStickyHeaderStack(this._headerHeight);

  List<double> _offsets = const [];
  double _headerHeight;

  set headerHeight(double value) {
    if (_headerHeight == value) return;
    _headerHeight = value;
    markNeedsLayout();
  }

  void setOffsets(List<double> offsets) {
    _offsets = offsets;
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _StickyHeaderParentData) {
      child.parentData = _StickyHeaderParentData();
    }
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    final childConstraints = BoxConstraints.tightFor(
      width: size.width,
      height: _headerHeight,
    );
    var child = firstChild;
    var index = 0;
    while (child != null) {
      child.layout(childConstraints);
      final parentData = child.parentData! as _StickyHeaderParentData;
      parentData.offset = Offset(
        0,
        index < _offsets.length ? _offsets[index] : -_headerHeight,
      );
      child = parentData.nextSibling;
      index++;
    }
  }

  void positionChildren() {
    var child = firstChild;
    var index = 0;
    var moved = false;
    while (child != null) {
      final parentData = child.parentData! as _StickyHeaderParentData;
      final nextOffset = Offset(
        0,
        index < _offsets.length ? _offsets[index] : -_headerHeight,
      );
      if (parentData.offset != nextOffset) {
        parentData.offset = nextOffset;
        moved = true;
      }
      child = parentData.nextSibling;
      index++;
    }
    if (moved) {
      markNeedsPaint();
      markNeedsSemanticsUpdate();
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // Paint later months first so the active (earlier) month paints on top
    // with its 1px bottom cover sealing the sub-pixel seam during push-out.
    var child = lastChild;
    while (child != null) {
      final parentData = child.parentData! as _StickyHeaderParentData;
      context.paintChild(child, offset + parentData.offset);
      child = parentData.previousSibling;
    }
  }
}
