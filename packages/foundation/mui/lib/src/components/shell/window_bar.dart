import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart'
    show DragStartBehavior, kDoubleTapSlop, kDoubleTapTimeout;
import 'package:mui/mui.dart';

@immutable
class MWindowBarLeadingRegion {
  const MWindowBarLeadingRegion({
    required this.width,
    this.color,
    this.child,
    this.showDivider = true,
    this.opacity = 1.0,
  }) : assert(width >= 0 && width < double.infinity),
       assert(opacity >= 0.0 && opacity <= 1.0);

  final double width;
  final Color? color;
  final Widget? child;
  final bool showDivider;
  final double opacity;
}

class MWindowBar extends StatelessWidget implements PreferredSizeWidget {
  const MWindowBar({
    super.key,
    this.height = defaultHeight,
    this.leadingRegion,
    this.leading,
    this.title,
    this.actions = const [],
    this.leftInset,
    this.rightInset,
    this.onDragStart,
    this.onDoubleTap,
  }) : assert(height > 0 && height < double.infinity);

  static const defaultHeight = 40.0;
  final double height;
  final MWindowBarLeadingRegion? leadingRegion;
  final Widget? leading;
  final Widget? title;
  final List<Widget> actions;
  final double? leftInset;
  final double? rightInset;
  final GestureDragStartCallback? onDragStart;
  final VoidCallback? onDoubleTap;

  @override
  Size get preferredSize => Size.fromHeight(height);

  Widget _dragRegion({Widget? child}) => _WindowBarDragRegion(
    onDragStart: onDragStart,
    onDoubleTap: onDoubleTap,
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final platform = theme.platform;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final dividerStroke = MDivider.strokeOf(context);
    final region = leadingRegion;
    return SizedBox(
      height: height,
      child: MSurface(
        color: colors.background,
        radius: 0,
        clipBehavior: Clip.none,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final rawRegionWidth = region?.width ?? 0.0;
            final regionWidth = constraints.maxWidth.isFinite
                ? math.min(rawRegionWidth, constraints.maxWidth)
                : rawRegionWidth;
            final hasRegion = region != null && regionWidth > 0;
            final windowLeftInset =
                leftInset ?? (platform == TargetPlatform.macOS ? 80.0 : 0.0);
            final windowRightInset =
                rightInset ??
                (platform == TargetPlatform.windows ? 138.0 : 0.0);
            final mainLeftInset = rtl
                ? windowLeftInset
                : math.max(0.0, windowLeftInset - regionWidth);
            final mainRightInset = rtl
                ? math.max(0.0, windowRightInset - regionWidth)
                : windowRightInset;
            final regionLeftInset = hasRegion && !rtl
                ? math.min(windowLeftInset, regionWidth)
                : 0.0;
            final regionRightInset = hasRegion && rtl
                ? math.min(windowRightInset, regionWidth)
                : 0.0;
            return Stack(
              fit: StackFit.expand,
              children: [
                if (hasRegion && region.opacity > 0)
                  PositionedDirectional(
                    start: 0,
                    top: 0,
                    bottom: 0,
                    width: regionWidth,
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: region.opacity,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: ColoredBox(
                                color: region.color ?? colors.fillSubtle,
                              ),
                            ),
                            if (region.showDivider)
                              SizedBox(
                                width: dividerStroke,
                                child: ColoredBox(
                                  color: MDivider.colorOf(context),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                _dragRegion(),
                Row(
                  children: [
                    if (hasRegion)
                      SizedBox(
                        width: regionWidth,
                        child: region.child == null
                            ? null
                            : ClipRect(
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    left: regionLeftInset,
                                    right: regionRightInset,
                                  ),
                                  child: region.child,
                                ),
                              ),
                      ),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          left: mainLeftInset,
                          right: mainRightInset,
                        ),
                        child: Row(
                          children: [
                            if (leading != null)
                              Listener(
                                behavior: HitTestBehavior.opaque,
                                child: leading,
                              ),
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
                              Listener(
                                behavior: HitTestBehavior.opaque,
                                child: action,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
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
