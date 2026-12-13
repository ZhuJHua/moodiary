import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

class MReorderableList extends StatefulWidget {
  const MReorderableList({
    super.key,
    required this.itemIds,
    required this.itemBuilder,
    required this.onReorderItem,
    required this.padding,
    this.longPressToDrag = true,
  });

  final List<Object> itemIds;
  final IndexedWidgetBuilder itemBuilder;
  final ReorderCallback onReorderItem;
  final EdgeInsetsGeometry padding;
  final bool longPressToDrag;

  @override
  State<MReorderableList> createState() => _MReorderableListState();
}

class _MReorderableListState extends State<MReorderableList> {
  final _listKey = GlobalKey<ReorderableListState>();
  final _rows = <Object, _ReorderRowState>{};
  final _pendingDragCancels = <VoidCallback>[];
  int _pointers = 0;
  bool _moving = false;

  void _registerPendingDrag(VoidCallback cancel) {
    _pendingDragCancels.add(cancel);
  }

  void _endPointer(PointerEvent event) {
    if (--_pointers == 0) _pendingDragCancels.clear();
  }

  @override
  void dispose() {
    _pendingDragCancels.clear();
    super.dispose();
  }

  @override
  void didUpdateWidget(MReorderableList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(widget.itemIds, oldWidget.itemIds)) {
      for (final cancel in _pendingDragCancels) {
        cancel();
      }
      _pendingDragCancels.clear();
      _listKey.currentState?.cancelReorder();
    }
  }

  void _move(int from, int to) {
    // Indices stay stale until the list rebuilds with the new order.
    if (_moving || to < 0 || to >= widget.itemIds.length) return;
    final id = widget.itemIds[from];
    _moving = true;
    MHaptics.selection(context);
    widget.onReorderItem(from, to);
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _moving = false;
        final row = _rows[id];
        if (row == null) return;
        row.focus.requestFocus();
        Scrollable.ensureVisible(row.context);
      })
      ..ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _pointers++,
    onPointerUp: _endPointer,
    onPointerCancel: _endPointer,
    child: _list(),
  );

  Widget _list() => _ReorderableListScope(
    registerPendingDrag: _registerPendingDrag,
    child: ReorderableList(
      key: _listKey,
      padding: widget.padding,
      itemCount: widget.itemIds.length,
      onReorderStart: (_) {
        _pendingDragCancels.clear();
        MHaptics.medium(context);
      },
      onReorderItem: (oldIndex, newIndex) {
        MHaptics.selection(context);
        widget.onReorderItem(oldIndex, newIndex);
      },
      proxyDecorator: (child, index, animation) => MouseRegion(
        cursor: SystemMouseCursors.grabbing,
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: animation,
            child: child,
            builder: (context, child) {
              final lift = Curves.easeOut.transform(animation.value);
              return Transform.scale(
                scale: 1 + 0.03 * lift,
                child: DecoratedBox(
                  decoration: MuiShape.decoration(
                    borderRadius: BorderRadius.circular(
                      context.theme.containerRadius(.group),
                    ),
                    shadows: BoxShadow.lerpList(
                      const [],
                      context.theme.elevations.high,
                      lift,
                    ),
                  ),
                  child: child,
                ),
              );
            },
          ),
        ),
      ),
      itemBuilder: (context, index) {
        final id = widget.itemIds[index];
        Widget child = widget.itemBuilder(context, index);
        if (widget.longPressToDrag &&
            context.theme.density.mode == MuiDensityMode.touch) {
          child = _DelayedDragStartListener(
            index: index,
            onCreate: _registerPendingDrag,
            child: child,
          );
        }
        return CallbackShortcuts(
          key: ValueKey(id),
          bindings: {
            const SingleActivator(LogicalKeyboardKey.arrowUp, alt: true): () =>
                _move(index, index - 1),
            const SingleActivator(
              LogicalKeyboardKey.arrowDown,
              alt: true,
            ): () =>
                _move(index, index + 1),
          },
          child: _ReorderRow(id: id, rows: _rows, child: child),
        );
      },
    ),
  );
}

class _ReorderableListScope extends InheritedWidget {
  const _ReorderableListScope({
    required this.registerPendingDrag,
    required super.child,
  });

  final ValueChanged<VoidCallback> registerPendingDrag;

  static ValueChanged<VoidCallback>? maybeOf(BuildContext context) => context
      .getInheritedWidgetOfExactType<_ReorderableListScope>()
      ?.registerPendingDrag;

  @override
  bool updateShouldNotify(_ReorderableListScope oldWidget) =>
      registerPendingDrag != oldWidget.registerPendingDrag;
}

class _CancellableDelayedDragRecognizer
    extends DelayedMultiDragGestureRecognizer {
  _CancellableDelayedDragRecognizer({super.debugOwner});

  bool _cancelled = false;

  void cancel() => _cancelled = true;

  @override
  set onStart(GestureMultiDragStartCallback? value) {
    super.onStart = value == null
        ? null
        : (position) => _cancelled ? null : value(position);
  }
}

class _CancellableImmediateDragRecognizer
    extends ImmediateMultiDragGestureRecognizer {
  _CancellableImmediateDragRecognizer({super.debugOwner});

  bool _cancelled = false;

  void cancel() => _cancelled = true;

  @override
  set onStart(GestureMultiDragStartCallback? value) {
    super.onStart = value == null
        ? null
        : (position) => _cancelled ? null : value(position);
  }
}

class _DelayedDragStartListener extends ReorderableDelayedDragStartListener {
  const _DelayedDragStartListener({
    required super.index,
    required this.onCreate,
    required super.child,
  });

  final ValueChanged<VoidCallback> onCreate;

  @override
  MultiDragGestureRecognizer createRecognizer() {
    final recognizer = _CancellableDelayedDragRecognizer(debugOwner: this);
    onCreate(recognizer.cancel);
    return recognizer;
  }
}

class _ImmediateDragStartListener extends ReorderableDragStartListener {
  const _ImmediateDragStartListener({
    required super.index,
    required this.onCreate,
    required super.child,
  });

  final ValueChanged<VoidCallback>? onCreate;

  @override
  MultiDragGestureRecognizer createRecognizer() {
    final recognizer = _CancellableImmediateDragRecognizer(debugOwner: this);
    onCreate?.call(recognizer.cancel);
    return recognizer;
  }
}

class _ReorderRow extends StatefulWidget {
  const _ReorderRow({
    required this.id,
    required this.rows,
    required this.child,
  });

  final Object id;
  final Map<Object, _ReorderRowState> rows;
  final Widget child;

  @override
  State<_ReorderRow> createState() => _ReorderRowState();
}

class _ReorderRowState extends State<_ReorderRow> {
  final focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.rows[widget.id] = this;
  }

  @override
  void didUpdateWidget(_ReorderRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.rows[widget.id] = this;
  }

  @override
  void dispose() {
    if (widget.rows[widget.id] == this) widget.rows.remove(widget.id);
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: focus,
    child: Builder(
      builder: (context) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: MuiShape.decoration(
          borderRadius: BorderRadius.circular(
            context.theme.containerRadius(.group),
          ),
          side:
              Focus.of(context).hasPrimaryFocus &&
                  MInputScope.focusVisibleOf(context)
              ? BorderSide(
                  color: context.theme.colors.focus,
                  width: context.theme.borders.focusRing,
                )
              : BorderSide.none,
        ),
        child: widget.child,
      ),
    ),
  );
}

class MReorderHandle extends StatelessWidget {
  const MReorderHandle({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.grab,
    child: _ImmediateDragStartListener(
      index: index,
      onCreate: _ReorderableListScope.maybeOf(context),
      child: child,
    ),
  );
}
