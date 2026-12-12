part of 'sheet.dart';

class _SheetScrollHandoff extends StatefulWidget {
  const _SheetScrollHandoff({
    required this.move,
    required this.end,
    required this.cancel,
    required this.displacement,
    required this.child,
  });

  final ValueChanged<double> move, end;
  final VoidCallback cancel;
  final ValueGetter<double> displacement;
  final Widget child;

  @override
  State<_SheetScrollHandoff> createState() => _SheetScrollHandoffState();
}

class _SheetScrollHandoffState extends State<_SheetScrollHandoff> {
  int? _pointer;
  VelocityTracker? _velocity;
  ScrollableState? _scrollable;
  Drag? _resumedDrag;

  bool _atEdge(ScrollNotification notification) {
    if (_pointer == null ||
        notification.depth != 0 ||
        notification.metrics.axis != Axis.vertical) {
      return false;
    }
    final metrics = notification.metrics;
    final reversed = metrics.axisDirection == AxisDirection.up;
    final edge = reversed ? metrics.maxScrollExtent : metrics.minScrollExtent;
    final double overflow;
    if (notification is OverscrollNotification &&
        notification.dragDetails != null) {
      overflow = reversed ? notification.overscroll : -notification.overscroll;
    } else if (notification is ScrollUpdateNotification &&
        notification.dragDetails != null) {
      overflow = reversed ? metrics.pixels - edge : edge - metrics.pixels;
    } else {
      return false;
    }
    if (overflow <= 0) return false;
    final scrollable = Scrollable.maybeOf(notification.context!);
    if (scrollable == null) return false;
    _scrollable = scrollable;
    scrollable.position.jumpTo(edge);
    widget.move(overflow);
    return false;
  }

  void _down(PointerDownEvent event) {
    if (_pointer != null) return;
    _pointer = event.pointer;
    _velocity = VelocityTracker.withKind(event.kind)
      ..addPosition(event.timeStamp, event.position);
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    _velocity!.addPosition(event.timeStamp, event.position);
    final scrollable = _scrollable;
    if (scrollable == null || !scrollable.mounted) return;
    var delta = event.delta.dy;
    if (_resumedDrag == null) {
      final displacement = widget.displacement();
      if (delta >= -displacement) {
        widget.move(delta);
        return;
      }
      widget.move(-displacement);
      delta += displacement;
      _resumedDrag = scrollable.position.drag(
        DragStartDetails(
          globalPosition: event.position,
          sourceTimeStamp: event.timeStamp,
          kind: event.kind,
        ),
        () => _resumedDrag = null,
      );
    }
    _resumedDrag?.update(
      DragUpdateDetails(
        sourceTimeStamp: event.timeStamp,
        globalPosition: event.position,
        delta: Offset(0, delta),
        primaryDelta: delta,
      ),
    );
  }

  void _finish(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    if (_scrollable != null) {
      final drag = _resumedDrag;
      _scrollable = null;
      _resumedDrag = null;
      if (event is PointerCancelEvent) {
        drag?.cancel();
        widget.cancel();
      } else {
        _velocity!.addPosition(event.timeStamp, event.position);
        final speed = _velocity!.getVelocity().pixelsPerSecond.dy;
        if (drag == null) {
          widget.end(speed);
        } else {
          drag.end(
            DragEndDetails(
              velocity: Velocity(pixelsPerSecond: Offset(0, speed)),
              primaryVelocity: speed,
            ),
          );
        }
      }
    }
    _velocity = null;
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _down,
    onPointerMove: _move,
    onPointerUp: _finish,
    onPointerCancel: _finish,
    child: NotificationListener<ScrollNotification>(
      onNotification: _atEdge,
      child: widget.child,
    ),
  );
}
