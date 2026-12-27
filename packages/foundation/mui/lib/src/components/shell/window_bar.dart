import 'dart:async';

import 'package:flutter/gestures.dart'
    show DragStartBehavior, kDoubleTapSlop, kDoubleTapTimeout;
import 'package:mui/mui.dart';

/// The draggable background of a window bar; the caller stacks its controls on top.
class MWindowBar extends StatelessWidget {
  const MWindowBar({
    super.key,
    required this.height,
    this.leadingWidth = 0,
    this.leadingOpacity = 1,
    this.onDragStart,
    this.onDoubleTap,
  });

  final double height;

  /// Width of the start area tinted to continue the sidebar below, with its divider.
  final double leadingWidth;
  final double leadingOpacity;
  final GestureDragStartCallback? onDragStart;
  final VoidCallback? onDoubleTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return SizedBox(
      height: height,
      child: MSurface(
        color: colors.background,
        radius: 0,
        clipBehavior: Clip.none,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (leadingWidth > 0 && leadingOpacity > 0)
              PositionedDirectional(
                start: 0,
                top: 0,
                bottom: 0,
                width: leadingWidth,
                child: Opacity(
                  opacity: leadingOpacity,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: ColoredBox(color: colors.fillSubtle)),
                      const MDivider.vertical(),
                    ],
                  ),
                ),
              ),
            _WindowBarDragRegion(
              onDragStart: onDragStart,
              onDoubleTap: onDoubleTap,
            ),
          ],
        ),
      ),
    );
  }
}

class _WindowBarDragRegion extends StatefulWidget {
  const _WindowBarDragRegion({this.onDragStart, this.onDoubleTap});

  final GestureDragStartCallback? onDragStart;
  final VoidCallback? onDoubleTap;

  @override
  State<_WindowBarDragRegion> createState() => _WindowBarDragRegionState();
}

class _WindowBarDragRegionState extends State<_WindowBarDragRegion> {
  Timer? _doubleTapTimer;
  Offset? _lastTapPosition;

  void _resetDoubleTap() {
    _doubleTapTimer?.cancel();
    _doubleTapTimer = null;
    _lastTapPosition = null;
  }

  void _handlePanStart(DragStartDetails details) {
    _resetDoubleTap();
    widget.onDragStart?.call(details);
  }

  void _handleTapUp(TapUpDetails details) {
    final previous = _lastTapPosition;
    if (previous != null &&
        (details.globalPosition - previous).distance <= kDoubleTapSlop) {
      _resetDoubleTap();
      widget.onDoubleTap?.call();
      return;
    }
    _doubleTapTimer?.cancel();
    _lastTapPosition = details.globalPosition;
    _doubleTapTimer = Timer(kDoubleTapTimeout, _resetDoubleTap);
  }

  @override
  void dispose() {
    _doubleTapTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    dragStartBehavior: DragStartBehavior.down,
    onPanStart: widget.onDragStart == null ? null : _handlePanStart,
    onTapUp: widget.onDoubleTap == null ? null : _handleTapUp,
  );
}
