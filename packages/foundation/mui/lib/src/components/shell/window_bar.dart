import 'dart:async';

import 'package:flutter/gestures.dart'
    show DragStartBehavior, kDoubleTapSlop, kDoubleTapTimeout;
import 'package:mui/mui.dart';

class MWindowBar extends StatelessWidget implements PreferredSizeWidget {
  const MWindowBar({
    super.key,
    this.leading,
    this.title,
    this.actions = const [],
    this.leftInset,
    this.rightInset,
    this.onDragStart,
    this.onDoubleTap,
  });

  static const height = 40.0;
  final Widget? leading;
  final Widget? title;
  final List<Widget> actions;
  final double? leftInset;
  final double? rightInset;
  final GestureDragStartCallback? onDragStart;
  final VoidCallback? onDoubleTap;

  @override
  Size get preferredSize => const Size.fromHeight(height);

  Widget _dragRegion({Widget? child}) => _WindowBarDragRegion(
    onDragStart: onDragStart,
    onDoubleTap: onDoubleTap,
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final platform = context.theme.platform;
    return SizedBox(
      height: height,
      child: MSurface(
        color: context.theme.colors.background,
        radius: 0,
        clipBehavior: Clip.none,
        child: Padding(
          padding: EdgeInsets.only(
            left: leftInset ?? (platform == TargetPlatform.macOS ? 72 : 0),
            right: rightInset ?? (platform == TargetPlatform.windows ? 138 : 0),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _dragRegion(),
              Row(
                children: [
                  if (leading != null)
                    Listener(behavior: HitTestBehavior.opaque, child: leading),
                  Expanded(
                    child: Row(
                      children: [
                        if (title != null)
                          Flexible(child: _dragRegion(child: title)),
                        const Spacer(),
                      ],
                    ),
                  ),
                  for (final action in actions)
                    Listener(behavior: HitTestBehavior.opaque, child: action),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WindowBarDragRegion extends StatefulWidget {
  const _WindowBarDragRegion({this.onDragStart, this.onDoubleTap, this.child});

  final GestureDragStartCallback? onDragStart;
  final VoidCallback? onDoubleTap;
  final Widget? child;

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
    child: widget.child,
  );
}
