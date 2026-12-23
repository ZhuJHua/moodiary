import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart' show clampDouble, listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/components/lists/sliver_setting_group.dart'
    show SettingGroupScope;
import 'package:mui/src/themes/colors.dart' show lerpPremultiplied;

typedef MReorderableItemBuilder<T> = Widget Function(
  BuildContext context,
  T item,
  Widget handle,
);

class MSliverReorderableSettingGroup<T extends Object> extends StatelessWidget {
  final String? title;
  final bool first;
  final Widget? trailing;
  final double? dividerIndent;

  final List<T> items;

  final MReorderableItemBuilder<T> itemBuilder;

  /// Insertion index [to] is computed after removing [from].
  final void Function(int from, int to) onReorder;

  final Color? color;

  final bool reorderable;
  final bool alwaysShowHandle;

  const MSliverReorderableSettingGroup({
    super.key,
    this.title,
    this.first = false,
    this.trailing,
    this.dividerIndent,
    required this.items,
    required this.itemBuilder,
    required this.onReorder,
    this.color,
    this.reorderable = true,
    this.alwaysShowHandle = false,
  });

  @override
  Widget build(BuildContext context) {
    return SettingGroupScope(
      hideLeadingIcons: false,
      dividerIndent: dividerIndent,
      child: SliverMainAxisGroup(
        slivers: [
          if (title case final label?)
            SliverToBoxAdapter(
              child: MListHeader(
                title: label,
                first: first,
                trailing: trailing,
              ),
            ),
          SliverToBoxAdapter(
            child: _ReorderableGroup<T>(
              items: items,
              itemBuilder: itemBuilder,
              onReorder: onReorder,
              color: color,
              reorderable: reorderable,
              alwaysShowHandle: alwaysShowHandle,
            ),
          ),
        ],
      ),
    );
  }
}

/// Each row keeps its own corners, so a lifted row stays rounded.
Widget _groupItem({
  required int index,
  required int count,
  required Widget child,
}) {
  final first = index == 0;
  final last = index == count - 1;
  return Builder(
    builder: (context) {
      final radius = Radius.circular(context.theme.containerRadius(.group));
      return ClipRSuperellipse(
        clipBehavior: first || last ? .antiAlias : .none,
        borderRadius: BorderRadius.vertical(
          top: first ? radius : Radius.zero,
          bottom: last ? radius : Radius.zero,
        ),
        child: child,
      );
    },
  );
}

class _ReorderableGroup<T extends Object> extends StatefulWidget {
  final List<T> items;
  final MReorderableItemBuilder<T> itemBuilder;
  final void Function(int from, int to) onReorder;
  final Color? color;
  final bool reorderable;
  final bool alwaysShowHandle;

  const _ReorderableGroup({
    required this.items,
    required this.itemBuilder,
    required this.onReorder,
    required this.reorderable,
    required this.alwaysShowHandle,
    this.color,
  });

  @override
  State<_ReorderableGroup<T>> createState() => _ReorderableGroupState<T>();
}

class _Drag {
  final int from;
  final List<double> tops;
  final double groupHeight;
  final double grabDy;
  Offset pointer;
  int target;
  bool settling = false;
  double settleFrom = 0;

  _Drag({
    required this.from,
    required this.tops,
    required this.groupHeight,
    required this.grabDy,
    required this.pointer,
  }) : target = from;

  double get height => tops[from + 1] - tops[from];

  int slotOf(int i) {
    if (i == from) return target;
    final rank = i < from ? i : i - 1;
    return rank < target ? rank : rank + 1;
  }

  // Top of an insertion slot in the list with the dragged item removed.
  double insertionTop(int slot) =>
      slot <= from ? tops[slot] : tops[slot + 1] - height;

  double offsetOf(int i) {
    if (i < from && i >= target) return height;
    if (i > from && i <= target) return -height;
    return 0;
  }

  int targetFor(double top) {
    // Binary search the midpoints between successive insertion slots.
    var low = 0;
    var high = tops.length - 2;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (top <= (insertionTop(mid) + insertionTop(mid + 1)) / 2) {
        high = mid;
      } else {
        low = mid + 1;
      }
    }
    return low;
  }
}

class _ReorderableGroupState<T extends Object>
    extends State<_ReorderableGroup<T>>
    with TickerProviderStateMixin {
  static const _slide = Duration(milliseconds: 220);
  static const _fade = Duration(milliseconds: 150);
  static const _curve = Curves.easeOutCubic;

  final _stackKey = GlobalKey();
  final _rowKeys = <T, GlobalKey>{};
  final _top = ValueNotifier(0.0);

  late final _lift = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
    reverseDuration: _slide,
  );
  late final _settle = AnimationController(vsync: this, duration: _slide)
    ..addStatusListener((status) {
      if (status == .completed) _commit();
    });

  final _handleRecognizers = <int, ImmediateMultiDragGestureRecognizer>{};
  final _pressRecognizers = <int, DelayedMultiDragGestureRecognizer>{};
  EdgeDraggingAutoScroller? _autoScroller;

  _Drag? _drag;
  bool _moving = false;
  late final _movement = Listenable.merge([_top, _settle]);

  GlobalKey _keyOf(T item) => _rowKeys.putIfAbsent(item, GlobalKey.new);

  RenderBox get _stackBox =>
      _stackKey.currentContext!.findRenderObject()! as RenderBox;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable != null && _autoScroller?.scrollable != scrollable) {
      _autoScroller?.stopAutoScroll();
      _autoScroller = EdgeDraggingAutoScroller(
        scrollable,
        onScrollViewScrolled: _follow,
        velocityScalar: 50,
      );
    }
  }

  void _cancelPendingRecognizers() {
    for (final recognizer in _handleRecognizers.values) {
      recognizer.dispose();
    }
    _handleRecognizers.clear();
    for (final recognizer in _pressRecognizers.values) {
      recognizer.dispose();
    }
    _pressRecognizers.clear();
  }

  @override
  void didUpdateWidget(covariant _ReorderableGroup<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final items = widget.items.toSet();
    _rowKeys.removeWhere((item, _) => !items.contains(item));
    if (!widget.reorderable || !listEquals(widget.items, oldWidget.items)) {
      _cancelPendingRecognizers();
      if (_drag != null) {
        _autoScroller?.stopAutoScroll();
        _settle.stop();
        _lift.value = 0;
        _drag = null;
      }
    }
  }

  @override
  void dispose() {
    _autoScroller?.stopAutoScroll();
    _cancelPendingRecognizers();
    _lift.dispose();
    _settle.dispose();
    _top.dispose();
    super.dispose();
  }

  void _pointerDownOnHandle(PointerDownEvent event, int index) {
    if (!widget.reorderable || _drag != null) return;
    _handleRecognizers.remove(event.pointer)?.dispose();
    final recognizer = ImmediateMultiDragGestureRecognizer(debugOwner: this);
    _handleRecognizers[event.pointer] = recognizer;
    _track(recognizer, event, index);
  }

  void _pointerDownOnRow(PointerDownEvent event, int index) {
    if (!widget.reorderable || _drag != null) return;
    _pressRecognizers.remove(event.pointer)?.dispose();
    final recognizer = DelayedMultiDragGestureRecognizer(debugOwner: this);
    _pressRecognizers[event.pointer] = recognizer;
    _track(recognizer, event, index);
  }

  void _endPointer(PointerEvent event) {
    final pointer = event.pointer;
    scheduleMicrotask(() {
      _handleRecognizers.remove(pointer)?.dispose();
      _pressRecognizers.remove(pointer)?.dispose();
    });
  }

  // Match the scrollable's device touch slop so the drag recognizer can compete
  // fairly.
  void _track(
    MultiDragGestureRecognizer recognizer,
    PointerDownEvent event,
    int index,
  ) {
    recognizer.gestureSettings = MediaQuery.maybeGestureSettingsOf(context);
    recognizer.onStart = (position) => _start(index, position);
    recognizer.addPointer(event);
  }

  Drag? _start(int index, Offset position) {
    if (_drag != null ||
        !mounted ||
        !widget.reorderable ||
        index < 0 ||
        index >= widget.items.length) {
      return null;
    }
    final stackContext = _stackKey.currentContext;
    if (stackContext == null) return null;
    final stack = stackContext.findRenderObject()! as RenderBox;
    final tops = <double>[0];
    for (final item in widget.items) {
      final ctx = _keyOf(item).currentContext;
      if (ctx == null) return null;
      tops.add(tops.last + (ctx.findRenderObject()! as RenderBox).size.height);
    }
    MHaptics.medium(context);
    final top = tops[index];
    setState(() {
      _drag = _Drag(
        from: index,
        tops: tops,
        groupHeight: stack.size.height,
        grabDy: stack.globalToLocal(position).dy - top,
        pointer: position,
      );
    });
    _top.value = top;
    if (MediaQuery.disableAnimationsOf(context)) {
      _lift.value = 1;
    } else {
      _lift.forward(from: 0);
    }
    return _DragSession(onUpdate: _update, onEnd: _end);
  }

  void _update(Offset pointer) {
    final drag = _drag;
    if (drag == null || drag.settling) return;
    drag.pointer = pointer;
    _follow();
  }

  void _follow() {
    final drag = _drag;
    if (drag == null || drag.settling || !mounted) return;
    final stack = _stackBox;
    final top = clampDouble(
      stack.globalToLocal(drag.pointer).dy - drag.grabDy,
      0,
      math.max(0, drag.groupHeight - drag.height),
    );
    _top.value = top;
    final target = drag.targetFor(top);
    if (target != drag.target) {
      MHaptics.selection(context);
      setState(() => drag.target = target);
    }
    _autoScroller?.startAutoScrollIfNecessary(
      stack.localToGlobal(Offset(0, top)) & Size(stack.size.width, drag.height),
    );
  }

  void _end() {
    final drag = _drag;
    if (drag == null || drag.settling) return;
    _autoScroller?.stopAutoScroll();
    if (MediaQuery.disableAnimationsOf(context)) {
      _commit();
      return;
    }
    setState(() {
      drag
        ..settling = true
        ..settleFrom = _top.value;
    });
    _lift.reverse();
    _settle.forward(from: 0);
  }

  void _commit() {
    final drag = _drag;
    if (drag == null) return;
    if (drag.target != drag.from) widget.onReorder(drag.from, drag.target);
    _lift.value = 0;
    setState(() => _drag = null);
  }

  void _moveBy(int index, int delta) {
    final to = index + delta;
    if (_moving || _drag != null || to < 0 || to >= widget.items.length) return;
    final key = _keyOf(widget.items[index]);
    _moving = true;
    MHaptics.selection(context);
    widget.onReorder(index, to);
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _moving = false;
        if (!mounted) return;
        final row = key.currentContext;
        if (row != null) Scrollable.ensureVisible(row);
      })
      ..ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.isEmpty) return const SizedBox.shrink();
    final theme = context.theme;
    final l10n = context.muiL10n;
    final radius = BorderRadius.circular(theme.containerRadius(.group));
    final fill = widget.color ?? theme.colors.fillSubtle;
    final drag = _drag;
    final last = items.length - 1;

    final pointer = theme.density.mode == MuiDensityMode.pointer;
    Widget handle(int index) => Listener(
      onPointerDown: (e) => _pointerDownOnHandle(e, index),
      child: SizedBox.square(
        dimension: pointer ? theme.density.controlMd : 48,
        child: Icon(LucideIcons.gripVertical, color: theme.colors.textMuted),
      ),
    );

    Widget row(int i, Widget? divider) {
      final item = items[i];
      Widget buildRow(BuildContext context, Widget grip) {
        final content = Builder(
          builder: (context) => widget.itemBuilder(context, item, grip),
        );
        return Semantics(
          customSemanticsActions: {
            if (widget.reorderable && i > 0)
              CustomSemanticsAction(label: l10n.moveUp): () => _moveBy(i, -1),
            if (widget.reorderable && i < last)
              CustomSemanticsAction(label: l10n.moveDown): () => _moveBy(i, 1),
          },
          child: Listener(
            behavior: .opaque,
            onPointerDown: (e) => _pointerDownOnRow(e, i),
            child: Stack(
              fit: .passthrough,
              children: [
                pointer
                    ? content
                    : _groupItem(index: i, count: items.length, child: content),
                if (divider != null)
                  Positioned(left: 0, right: 0, bottom: 0, child: divider),
              ],
            ),
          ),
        );
      }

      return _ReorderRow(
        key: _keyOf(item),
        enabled: widget.reorderable,
        handle: handle(i),
        hoverHandle: pointer && !widget.alwaysShowHandle,
        onMove: (delta) => _moveBy(i, delta),
        builder: buildRow,
      );
    }

    Widget resting(int i) {
      final slot = drag?.slotOf(i) ?? i;
      final aboveHole =
          drag != null && !drag.settling && slot == drag.target - 1;
      return TweenAnimationBuilder<double>(
        key: ValueKey(items[i]),
        tween: Tween(end: drag?.offsetOf(i) ?? 0.0),
        // The column already reflects the committed order in this frame.
        duration: drag == null ? Duration.zero : context.motion(_slide),
        curve: _curve,
        builder: (_, dy, child) =>
            Transform.translate(offset: Offset(0, dy), child: child),
        child: row(
          i,
          pointer && slot == last
              ? null
              : AnimatedOpacity(
                  opacity: slot == last || aboveHole ? 0 : 1,
                  duration: context.motion(_fade),
                  child: const MListDivider(),
                ),
        ),
      );
    }

    Widget floating(_Drag drag) {
      final slot = drag.settling ? drag.target : drag.from;
      final landing = drag.insertionTop(drag.target);
      // The dragged row passes over other rows and must cover their content.
      final base = pointer
          ? theme.colors.background
          : Color.alphaBlend(fill, theme.colors.background);
      final lifted = pointer
          ? Color.alphaBlend(theme.colors.fill, base)
          : Color.alphaBlend(theme.colors.fillPressed, base);
      return Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: ListenableBuilder(
          listenable: _movement,
          builder: (_, child) => Transform.translate(
            offset: Offset(
              0,
              drag.settling
                  ? lerpDouble(
                      drag.settleFrom,
                      landing,
                      _curve.transform(_settle.value),
                    )!
                  : _top.value,
            ),
            child: child,
          ),
          child: AnimatedBuilder(
            animation: _lift,
            builder: (_, child) => pointer
                ? DecoratedBox(
                    decoration: MuiShape.decoration(
                      color: lerpPremultiplied(base, lifted, _lift.value),
                      borderRadius: radius,
                      side: BorderSide.lerp(
                        BorderSide.none,
                        BorderSide(
                          color: theme.colors.border,
                          width: theme.borders.hairline,
                        ),
                        _lift.value,
                      ),
                      shadows: BoxShadow.lerpList(
                        theme.elevations.none,
                        theme.elevations.low,
                        _lift.value,
                      ),
                    ),
                    child: MClip(borderRadius: radius, child: child!),
                  )
                : ColoredBox(
                    color: lerpPremultiplied(base, lifted, _lift.value),
                    child: child,
                  ),
            child: row(
              drag.from,
              pointer && slot == last
                  ? null
                  : FadeTransition(
                      opacity: slot == last
                          ? kAlwaysDismissedAnimation
                          : ReverseAnimation(_lift),
                      child: const MListDivider(),
                    ),
            ),
          ),
        ),
      );
    }

    final stack = Listener(
      behavior: HitTestBehavior.translucent,
      onPointerUp: _endPointer,
      onPointerCancel: _endPointer,
      child: Stack(
        key: _stackKey,
        clipBehavior: pointer ? Clip.none : Clip.hardEdge,
        children: [
          Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            children: [
              for (var i = 0; i <= last; i++)
                if (drag != null && i == drag.from)
                  SizedBox(key: ValueKey(items[i]), height: drag.height)
                else
                  resting(i),
            ],
          ),
          if (drag != null) floating(drag),
        ],
      ),
    );

    if (pointer) return stack;

    return MuiRadiusScope(
      radius: radius,
      child: DecoratedBox(
        decoration: MuiShape.decoration(color: fill, borderRadius: radius),
        child: MClip(borderRadius: radius, child: stack),
      ),
    );
  }
}

class _DragSession extends Drag {
  final ValueChanged<Offset> onUpdate;
  final VoidCallback onEnd;

  _DragSession({required this.onUpdate, required this.onEnd});

  @override
  void update(DragUpdateDetails details) => onUpdate(details.globalPosition);

  @override
  void end(DragEndDetails details) => onEnd();

  @override
  void cancel() => onEnd();
}

class _ReorderRow extends StatefulWidget {
  const _ReorderRow({
    super.key,
    required this.enabled,
    required this.handle,
    required this.hoverHandle,
    required this.onMove,
    required this.builder,
  });
  final bool enabled;
  final Widget handle;
  final bool hoverHandle;
  final ValueChanged<int> onMove;
  final Widget Function(BuildContext, Widget) builder;
  @override
  State<_ReorderRow> createState() => _ReorderRowState();
}

class _ReorderRowState extends State<_ReorderRow> {
  final rowFocus = _RowFocusNode();
  bool hovered = false;

  @override
  void initState() {
    super.initState();
    rowFocus.enabled = widget.enabled;
  }

  @override
  void didUpdateWidget(_ReorderRow old) {
    super.didUpdateWidget(old);
    rowFocus.enabled = widget.enabled;
    if (!widget.enabled && rowFocus.hasPrimaryFocus) {
      rowFocus.unfocus();
    }
  }

  @override
  void dispose() {
    rowFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final grip = widget.hoverHandle
        ? Visibility(
            visible: !widget.enabled || hovered,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: widget.handle,
          )
        : widget.handle;
    Widget child = Focus.withExternalFocusNode(
      focusNode: rowFocus,
      child: Builder(
        builder: (context) => DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: MuiShape.decoration(
            borderRadius: BorderRadius.circular(
              context.theme.containerRadius(.group),
            ),
            side:
                widget.enabled &&
                    Focus.of(context).hasPrimaryFocus &&
                    MInputScope.focusVisibleOf(context)
                ? BorderSide(
                    color: context.theme.colors.focus,
                    width: context.theme.borders.focusRing,
                  )
                : BorderSide.none,
          ),
          child: widget.builder(context, grip),
        ),
      ),
    );
    if (widget.hoverHandle) {
      child = MouseRegion(
        onEnter: (_) => setState(() => hovered = true),
        onExit: (_) => setState(() => hovered = false),
        child: child,
      );
    }
    return CallbackShortcuts(
      bindings: widget.enabled
          ? {
              const SingleActivator(
                LogicalKeyboardKey.arrowUp,
                alt: true,
              ): () =>
                  widget.onMove(-1),
              const SingleActivator(
                LogicalKeyboardKey.arrowDown,
                alt: true,
              ): () =>
                  widget.onMove(1),
            }
          : const {},
      child: child,
    );
  }
}

class _RowFocusNode extends FocusNode {
  bool enabled = true;

  @override
  bool get canRequestFocus => enabled && super.canRequestFocus;

  @override
  bool get skipTraversal =>
      !enabled || traversalDescendants.isNotEmpty || super.skipTraversal;
}
