import 'dart:async';
import 'dart:math' show min;

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';

import '../controllers/diary_filter.dart';
import '../controllers/home_diary_controller.dart';
import '../controllers/home_reading_state.dart';
import 'diary_tile_frame.dart';

class HomeDiaryViewController {
  DiaryPageScroll? _active;
  HomeReadingAnchor? _transfer;
  ViewModeType? _mode;
  final resumeCandidate = ValueNotifier<HomeReadingAnchor?>(null);

  void activate(ViewModeType mode) {
    if (_mode == mode) return;
    _mode = mode;
    final outgoing = _active;
    if (outgoing != null && outgoing._jumping) {
      outgoing._jumpGen++;
      outgoing._diaries.cancelPendingJump();
    }
    _transfer = outgoing?._awayFromTop == true
        ? outgoing?._visibleAnchor()
        : null;
    _active = null;
  }

  Future<bool> jumpToResumeAnchor(HomeReadingAnchor anchor) async =>
      await _active?._jump(anchor) ?? false;

  void cancelResumeJump() => _active?._cancelJump();

  Future<void> returnToTop() async => _active?._returnToTop();

  void dispose() {
    _active = null;
    resumeCandidate.dispose();
  }
}

@internal
abstract class DiaryPageView extends ConsumerStatefulWidget {
  const DiaryPageView({
    super.key,
    this.filter = const .all(),
    this.controller,
    this.onRefresh,
    this.refreshEnabled = true,
    this.refreshLabels,
  });
  final DiaryFilter filter;
  final HomeDiaryViewController? controller;
  final MRefreshCallback? onRefresh;
  final bool refreshEnabled;
  final MRefreshLabels? refreshLabels;
  ViewModeType get mode;
}

class _DiaryKey extends ValueKey<String> {
  const _DiaryKey(super.value);
}

class _AnchorProbe extends SingleChildRenderObjectWidget {
  const _AnchorProbe(this.boxes, this.id, {required super.child});
  final Map<String, RenderBox> boxes;
  final String id;

  @override
  _AnchorBox createRenderObject(BuildContext context) => _AnchorBox(boxes, id);
  @override
  void updateRenderObject(BuildContext context, _AnchorBox renderObject) =>
      renderObject.bind(boxes, id);
}

class _AnchorBox extends RenderProxyBox {
  _AnchorBox(this.boxes, this.id);
  Map<String, RenderBox> boxes;
  String id;

  void bind(Map<String, RenderBox> next, String nextId) {
    if (identical(next, boxes) && id == nextId) return;
    _unregister();
    boxes = next;
    id = nextId;
    if (attached) boxes[id] = this;
  }

  void _unregister() {
    if (identical(boxes[id], this)) boxes.remove(id);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    boxes[id] = this;
  }

  @override
  void detach() {
    _unregister();
    super.detach();
  }
}

@internal
abstract class DiaryPageScroll<T extends DiaryPageView>
    extends ConsumerState<T> {
  final _scroll = ScrollController(keepScrollOffset: false);
  final centerKey = UniqueKey();
  final _boxes = <String, RenderBox>{};
  Map<String, int> _indices = {};
  HomeDiaryListState? _page;
  DiaryFilter? _filter;
  String? _centerId;
  int _jumpGen = 0;
  bool _jumping = false;
  bool _pendingTopReset = false;
  HomeReadingAnchor? _pendingTransfer;
  bool _drag = false;
  bool _moved = false;
  bool _dirty = false;
  bool _frameQueued = false;
  bool _ended = false;
  Timer? _throttle;
  late final AppLifecycleListener _lifecycle;

  bool get _active =>
      mounted &&
      (widget.controller == null ||
          identical(widget.controller!._active, this));
  bool get _awayFromTop =>
      _scroll.hasClients &&
      _scroll.position.hasContentDimensions &&
      (_page?.hasMoreBefore == true || _scroll.position.extentBefore > 4);
  ScrollController get scrollController => _scroll;
  double get readingEdge => 0;
  int get centerIndex => _indices[_centerId] ?? 0;
  HomeDiaryControllerProvider get _provider => homeDiaryControllerProvider(
    categoryId: widget.filter.categoryId,
    uncategorized: widget.filter.uncategorized,
    tagName: widget.filter.tagName,
  );
  HomeDiaryController get _diaries => ref.read(_provider.notifier);

  @override
  void initState() {
    super.initState();
    widget.controller?._active = this;
    _lifecycle = AppLifecycleListener(
      onInactive: _flush,
      onPause: _flush,
      onHide: _flush,
    );
  }

  Widget probe(String id, Widget child) =>
      _AnchorProbe(_boxes, id, child: child);
  Key itemKey(String id) => _DiaryKey(id);
  int? Function(Key) childIndex(int start, int end, {bool reverse = false}) =>
      (key) {
        final index = key is _DiaryKey ? _indices[key.value] : null;
        if (index == null || index < start || index >= end) return null;
        return reverse ? end - 1 - index : index - start;
      };

  Future<void> _nextFrame() {
    WidgetsBinding.instance.ensureVisualUpdate();
    return WidgetsBinding.instance.endOfFrame;
  }

  double? _top(RenderBox box) {
    if (!box.attached || !box.hasSize) return null;
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport == null) return null;
    final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
    return top.isFinite ? top : null;
  }

  HomeReadingAnchor? _visibleAnchor() {
    final page = _page;
    if (page == null ||
        !_scroll.hasClients ||
        !_scroll.position.hasViewportDimension) {
      return null;
    }
    var firstTop = double.infinity;
    DiarySummary? first;
    final items = page.items;
    for (final MapEntry(:key, :value) in _boxes.entries) {
      final top = _top(value);
      final index = _indices[key];
      if (top == null ||
          index == null ||
          top >= firstTop ||
          top >= _scroll.position.viewportDimension ||
          top + value.size.height <= readingEdge) {
        continue;
      }
      firstTop = top;
      first = items[index];
    }
    if (first == null) return null;
    return HomeReadingAnchor(
      sort: page.sort,
      viewMode: widget.mode.number,
      diaryId: first.id,
      stampMicros: dbTime(
        page.sort == .lastModifiedDesc ? first.lastModified : first.time,
      ),
      // Negative when the leading part of the tile is above the reading edge.
      leadingOffset: min(0.0, firstTop - readingEdge),
    );
  }

  void _flush() {
    if (!_active ||
        !_dirty ||
        _jumping ||
        !_scroll.hasClients ||
        _page == null) {
      return;
    }
    final page = _page!;
    final current = ref.read(_provider);
    if (current.isLoading || current.value != page) return;
    _dirty = false;
    final metrics = _scroll.position;
    final reading = ref.read(homeReadingStateControllerProvider);
    if (reading.filter != widget.filter || !reading.filterValidated) return;
    final state = ref.read(homeReadingStateControllerProvider.notifier);
    if (!page.hasMoreBefore && metrics.extentBefore <= 4) {
      if (reading.pendingResumeAnchor == null) state.clearReadingAnchor();
      return;
    }
    final anchor = _visibleAnchor();
    if (anchor == null) return;
    if (page.hasMoreBefore ||
        metrics.extentBefore >= metrics.viewportDimension * .8 ||
        _indices[anchor.diaryId]! >= 5) {
      state.recordReadingAnchor(anchor);
    } else if (reading.pendingResumeAnchor == null && reading.anchor != null) {
      state.clearReadingAnchor();
    }
  }

  void _resetGesture() {
    _throttle?.cancel();
    _drag = _moved = _dirty = _ended = false;
  }

  void _cancelJump() {
    if (!_active || !_jumping) return;
    _jumpGen++;
    _diaries.cancelPendingJump();
    setState(() => _jumping = false);
  }

  Future<bool> _recenterAndReveal(
    String id, {
    double leadingOffset = 0,
    required int gen,
  }) async {
    if (!_active || gen != _jumpGen) return false;
    if (_centerId != id) {
      setState(() => _centerId = id);
    }
    if (_scroll.hasClients) _scroll.jumpTo(0);
    await _nextFrame();
    if (!_active || gen != _jumpGen || !_scroll.hasClients) return false;
    final box = _boxes[id];
    final top = box == null ? null : _top(box);
    if (top == null || box == null) return false;
    final pos = _scroll.position;
    final offset = leadingOffset.clamp(1 - box.size.height, 0.0);
    final desired = (pos.pixels + top - readingEdge - offset).clamp(
      pos.minScrollExtent,
      pos.maxScrollExtent,
    );
    if ((pos.pixels - desired).abs() > .01) {
      pos.jumpTo(desired);
      await _nextFrame();
    }
    return _active && gen == _jumpGen;
  }

  Future<void> _jumpToZeroAndSettle(int gen) async {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    await _nextFrame();
    if (_active &&
        gen == _jumpGen &&
        _scroll.hasClients &&
        _scroll.position.pixels != 0) {
      _scroll.jumpTo(0);
    }
  }

  Future<bool> _jump(HomeReadingAnchor anchor) async {
    if (!_active || _page?.sort != anchor.sort) return false;
    _resetGesture();
    final gen = ++_jumpGen;
    setState(() => _jumping = true);
    try {
      String? targetId = _indices.containsKey(anchor.diaryId)
          ? anchor.diaryId
          : null;
      if (targetId == null) {
        targetId = await _diaries.jumpToAnchor(anchor);
        if (!_active || gen != _jumpGen || targetId == null) return false;
        setState(() => _centerId = targetId);
      }
      final offset = anchor.viewMode == widget.mode.number
          ? anchor.leadingOffset
          : 0.0;
      return await _recenterAndReveal(
        targetId,
        leadingOffset: offset,
        gen: gen,
      );
    } finally {
      if (mounted && gen == _jumpGen) {
        setState(() => _jumping = false);
      }
    }
  }

  Future<void> _recenterAnchor(HomeReadingAnchor anchor) async {
    if (!_active) return;
    _resetGesture();
    final gen = ++_jumpGen;
    setState(() => _jumping = true);
    try {
      final offset = anchor.viewMode == widget.mode.number
          ? anchor.leadingOffset
          : 0.0;
      await _recenterAndReveal(anchor.diaryId, leadingOffset: offset, gen: gen);
    } finally {
      if (mounted && gen == _jumpGen) {
        setState(() => _jumping = false);
      }
    }
  }

  Future<void> _returnToTop() async {
    if (!_active) return;
    _resetGesture();
    _diaries.cancelPendingJump();
    final gen = ++_jumpGen;
    final current = ref.read(_provider).value;
    final reload =
        current != null &&
        (current.hasMoreBefore ||
            (current.items.isEmpty && current.hasMoreAfter));
    setState(() => _jumping = true);
    try {
      if (reload) {
        final ok = await _diaries.returnToTop();
        if (!ok || !_active || gen != _jumpGen) return;
        setState(() => _centerId = null);
        await _jumpToZeroAndSettle(gen);
      } else if (centerIndex != 0 || MediaQuery.disableAnimationsOf(context)) {
        setState(() => _centerId = null);
        await _jumpToZeroAndSettle(gen);
      } else if (_scroll.hasClients) {
        await _scroll.animateTo(
          0,
          duration: Durations.medium1,
          curve: Curves.easeOut,
        );
      }
    } finally {
      if (mounted && gen == _jumpGen) {
        setState(() => _jumping = false);
      }
    }
  }

  void _queueFrame() {
    if (_frameQueued) return;
    _frameQueued = true;
    WidgetsBinding.instance.ensureVisualUpdate();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _frameQueued = false;
      if (!_active) return;
      if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) {
        widget.controller?.resumeCandidate.value = null;
        return;
      }
      final position = _scroll.position;
      if (_pendingTopReset) {
        _pendingTopReset = false;
        if (position.pixels != 0) position.jumpTo(0);
      }
      if (_pendingTransfer case final anchor?) {
        _pendingTransfer = null;
        if (_page != null &&
            anchor.sort == _page!.sort &&
            _indices.containsKey(anchor.diaryId)) {
          unawaited(_recenterAnchor(anchor));
          return;
        }
      }
      if (_ended) {
        _ended = false;
        _flush();
      } else if (_dirty && _throttle?.isActive != true) {
        _flush();
        _throttle = Timer(const Duration(milliseconds: 500), _flush);
      }
      final handle = widget.controller;
      if (handle == null || _jumping) return;
      final pending = ref
          .read(homeReadingStateControllerProvider)
          .pendingResumeAnchor;
      final box = _boxes[pending?.diaryId];
      final top = box == null ? null : _top(box);
      final visible =
          top != null &&
          top >= readingEdge &&
          top + box!.size.height <= position.viewportDimension;
      handle.resumeCandidate.value =
          _page!.items.isNotEmpty &&
              !visible &&
              (_page!.hasMoreAfter ||
                  position.maxScrollExtent > position.minScrollExtent)
          ? pending
          : null;
    });
  }

  bool _onScroll(ScrollNotification notification) {
    if (!_active || notification.depth != 0) return false;
    if ((notification is ScrollStartNotification &&
            notification.dragDetails != null) ||
        (notification is UserScrollNotification &&
            notification.direction != ScrollDirection.idle)) {
      _drag = true;
    }
    if (_drag &&
        !_jumping &&
        (notification is ScrollUpdateNotification ||
            notification is OverscrollNotification)) {
      if (notification is ScrollUpdateNotification &&
          (notification.scrollDelta ?? 0) != 0) {
        _moved = _dirty = true;
      }
      final page = _page!;
      if (page.hasMoreBefore &&
          !page.isLoadingBefore &&
          page.loadBeforeError == null &&
          notification.metrics.extentBefore <
              notification.metrics.viewportDimension) {
        unawaited(_diaries.loadEarlier());
      }
    }
    if (notification is ScrollEndNotification && _drag) {
      _ended = _dirty = _moved;
      _drag = _moved = false;
    }
    _queueFrame();
    return false;
  }

  List<Widget> buildSlivers(HomeDiaryListState page);

  Widget wrapScrollView(
    BuildContext context,
    HomeDiaryListState page,
    Widget child,
  ) => child;

  @override
  Widget build(BuildContext context) {
    final filter = widget.filter;
    final asyncPage = ref.watch(_provider);
    if (widget.controller != null) {
      ref.listen(
        homeReadingStateControllerProvider.select((s) => s.pendingResumeAnchor),
        (_, _) => _queueFrame(),
      );
    }
    _queueFrame();
    return asyncPage.buildLoading(
      data: (page) {
        final previous = _page;
        if (!identical(previous, page)) {
          final previousCenter = _centerId;
          final previousIndex = previousCenter == null
              ? null
              : _indices[previousCenter];
          _indices = {
            for (final (index, diary) in page.items.indexed) diary.id: index,
          };
          final filterOrSortChanged =
              _filter != filter ||
              (previous != null && previous.sort != page.sort);
          final windowReset =
              !_jumping &&
              previous != null &&
              previous.windowVersion != page.windowVersion;
          if (filterOrSortChanged || windowReset) {
            _centerId = null;
            _resetGesture();
            _jumpGen++;
            _jumping = false;
            _pendingTopReset = true;
          } else if (previousCenter != null &&
              !_indices.containsKey(previousCenter) &&
              previousIndex != null &&
              page.items.isNotEmpty) {
            _centerId =
                page.items[previousIndex.clamp(0, page.items.length - 1)].id;
          }
        }
        _page = page;
        _filter = filter;
        if (widget.controller?._transfer case final anchor? when _active) {
          widget.controller!._transfer = null;
          if (anchor.sort == page.sort &&
              _indices.containsKey(anchor.diaryId)) {
            _centerId = anchor.diaryId;
            _pendingTransfer = anchor;
          }
        }
        if (!_indices.containsKey(_centerId)) _centerId = null;
        final showAfter =
            !asyncPage.isLoading &&
            (page.isLoadingAfter || page.loadAfterError != null);
        return Column(
          children: [
            if (filter.isAll) const SyncPendingBanner(),
            Expanded(
              child: MRefresh(
                paginationKey: (filter, page.sort, page.windowVersion),
                onRefresh: page.hasMoreBefore ? null : widget.onRefresh,
                refreshEnabled: widget.refreshEnabled,
                refreshLabels: widget.refreshLabels,
                onLoadMore:
                    page.hasMoreAfter &&
                        !showAfter &&
                        !asyncPage.isLoading &&
                        !_jumping
                    ? () async =>
                          _active && !_jumping && await _diaries.loadMore()
                    : null,
                child: Listener(
                  onPointerDown: (_) => _cancelJump(),
                  onPointerSignal: (_) => _cancelJump(),
                  child: NotificationListener<ScrollMetricsNotification>(
                    onNotification: (_) {
                      _queueFrame();
                      return false;
                    },
                    child: NotificationListener<ScrollNotification>(
                      onNotification: _onScroll,
                      child: wrapScrollView(
                        context,
                        page,
                        CustomScrollView(
                          controller: _scroll,
                          center: centerKey,
                          slivers: [
                            if (page.isLoadingBefore ||
                                page.loadBeforeError != null)
                              SliverToBoxAdapter(
                                child: PaginationFooter(
                                  onRetry: page.loadBeforeError == null
                                      ? null
                                      : _diaries.loadEarlier,
                                ),
                              ),
                            if (page.items.isEmpty)
                              SliverFillRemaining(
                                key: centerKey,
                                hasScrollBody: false,
                                child: Center(
                                  child: Text(context.l10n.diary.tabViewEmpty),
                                ),
                              )
                            else
                              ...buildSlivers(page),
                            if (showAfter)
                              SliverToBoxAdapter(
                                child: PaginationFooter(
                                  onRetry: page.loadAfterError == null
                                      ? null
                                      : _diaries.loadMore,
                                ),
                              ),
                            if (page.items.isNotEmpty)
                              SliverToBoxAdapter(
                                child: SizedBox(
                                  height:
                                      (widget.mode == .feed ? 12 : 24) +
                                      MediaQuery.paddingOf(context).bottom,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    if (identical(widget.controller?._active, this)) {
      widget.controller?._active = null;
    }
    _throttle?.cancel();
    _lifecycle.dispose();
    _scroll.dispose();
    super.dispose();
  }
}
