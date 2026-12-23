import 'dart:async' show unawaited;
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:mui/mui.dart';

class WindowFrame extends StatefulWidget {
  const WindowFrame({
    super.key,
    required this.child,
    this.leadingRegion,
    this.leadingAction,
    this.center,
    this.actions = const [],
    this.showDivider = true,
  });

  static const barHeight = 40.0;

  final MWindowBarLeadingRegion? leadingRegion;
  final Widget? leadingAction;
  final Widget? center;
  final List<Widget> actions;
  final bool showDivider;
  final Widget child;

  @override
  State<WindowFrame> createState() => _WindowFrameState();
}

class _WindowFrameState extends State<WindowFrame>
    with SingleTickerProviderStateMixin {
  late double _fromWidth = widget.leadingRegion?.width ?? 0.0;
  late double _targetWidth = _fromWidth;
  bool _reduced = false;
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: 1.0,
  );

  double get _currentRegionWidth =>
      lerpDouble(_fromWidth, _targetWidth, _controller.value)!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduced && _controller.isAnimating) {
      _fromWidth = _targetWidth;
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(WindowFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextWidth = widget.leadingRegion?.width ?? 0.0;
    if (nextWidth == _targetWidth) return;
    final reduced =
        _reduced ||
        (context
                .getInheritedWidgetOfExactType<MediaQuery>()
                ?.data
                .disableAnimations ??
            false);
    if (reduced || _targetWidth == 0.0 || nextWidth == 0.0) {
      _fromWidth = nextWidth;
      _targetWidth = nextWidth;
      _controller.value = 1.0;
      return;
    }
    _fromWidth = _currentRegionWidth;
    _targetWidth = nextWidth;
    _controller.value = 0.0;
    unawaited(
      _controller.animateTo(
        1.0,
        duration: const Duration(milliseconds: 240),
        curve: const Cubic(0.22, 1.0, 0.36, 1.0),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stroke = MDivider.strokeOf(context);
    final railRegion = MNavRail.width + stroke;
    final fullRegion = MSidebar.width + stroke;

    // Window controls (including MField and tooltips) live above the router.
    return Overlay.wrap(
      child: Column(
        children: [
          SizedBox(
            height: WindowFrame.barHeight,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final region = widget.leadingRegion;
                final regionWidth = region == null ? 0.0 : _currentRegionWidth;
                final hasSidebar = region != null && regionWidth > 0;
                final expansion = !hasSidebar
                    ? 0.0
                    : ((regionWidth - railRegion) / (fullRegion - railRegion))
                          .clamp(0.0, 1.0);
                final regionOpacity = !hasSidebar
                    ? 0.0
                    : ((expansion - 0.22) / 0.78).clamp(0.0, 1.0);
                const toggleWidth = 28.0;
                const collapsedToggleStart = 76.0;
                const expandedToggleStart = MSidebar.width - 8.0 - toggleWidth;
                final toggleStart = lerpDouble(
                  collapsedToggleStart,
                  expandedToggleStart,
                  expansion,
                )!;
                final mainStart = !hasSidebar
                    ? 80.0
                    : widget.leadingAction != null
                    ? lerpDouble(
                        collapsedToggleStart + toggleWidth + 8.0,
                        fullRegion,
                        expansion,
                      )!
                    : regionWidth;
                final effectiveRegion = region == null
                    ? null
                    : MWindowBarLeadingRegion(
                        width: regionWidth,
                        color: region.color,
                        showDivider: region.showDivider,
                        opacity: regionOpacity,
                        child: region.child,
                      );
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    MWindowBar(
                      height: WindowFrame.barHeight,
                      leftInset: 80,
                      rightInset: 0,
                      leadingRegion: effectiveRegion,
                      onDragStart: (_) => desktopWindow.startDragging(),
                      onDoubleTap: desktopWindow.toggleZoom,
                    ),
                    if (widget.leadingAction != null)
                      PositionedDirectional(
                        start: hasSidebar ? toggleStart : mainStart + 8,
                        top: 0,
                        bottom: 0,
                        child: Center(child: widget.leadingAction),
                      ),
                    if (widget.center != null || widget.actions.isNotEmpty)
                      PositionedDirectional(
                        start: mainStart,
                        end: 0,
                        top: 0,
                        bottom: 0,
                        child: CustomMultiChildLayout(
                          delegate: _WindowBarContentDelegate(
                            direction: Directionality.of(context),
                          ),
                          children: [
                            if (widget.center case final middle?)
                              LayoutId(
                                id: _BarSlot.center,
                                child: Listener(
                                  behavior: HitTestBehavior.opaque,
                                  child: middle,
                                ),
                              ),
                            if (widget.actions.isNotEmpty)
                              LayoutId(
                                id: _BarSlot.actions,
                                child: Listener(
                                  behavior: HitTestBehavior.opaque,
                                  child: Padding(
                                    padding: const EdgeInsetsDirectional.only(
                                      end: 12,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      spacing: 4,
                                      children: widget.actions,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (widget.showDivider) ...[
                      if (hasSidebar && regionOpacity < 1.0)
                        PositionedDirectional(
                          start: 0,
                          width: regionWidth,
                          bottom: 0,
                          child: IgnorePointer(
                            child: Opacity(
                              opacity: 1.0 - regionOpacity,
                              child: const MDivider(),
                            ),
                          ),
                        ),
                      PositionedDirectional(
                        start: regionWidth,
                        end: 0,
                        bottom: 0,
                        child: const IgnorePointer(child: MDivider()),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: widget.child,
            ),
          ),
        ],
      ),
    );
  }
}

/// Keeps full-window routes clear of the traffic lights; [WindowFrame] consumes
/// the inset for its own content.
class WindowSafeArea extends StatelessWidget {
  const WindowSafeArea({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        padding: media.padding.copyWith(top: WindowFrame.barHeight),
        viewPadding: media.viewPadding.copyWith(top: WindowFrame.barHeight),
      ),
      child: child,
    );
  }
}

class ViewerWindowBar extends StatelessWidget {
  const ViewerWindowBar({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Stack(
        fit: StackFit.expand,
        children: [
          MWindowBar(
            height: 56,
            leftInset: 80,
            rightInset: 0,
            onDragStart: (_) => desktopWindow.startDragging(),
            onDoubleTap: desktopWindow.toggleZoom,
          ),
          Padding(
            padding: const EdgeInsets.only(left: 80, right: 12),
            child: child,
          ),
        ],
      ),
    );
  }
}

enum _BarSlot { center, actions }

class _WindowBarContentDelegate extends MultiChildLayoutDelegate {
  _WindowBarContentDelegate({required this.direction});

  final TextDirection direction;

  @override
  void performLayout(Size size) {
    final loose = BoxConstraints(maxWidth: size.width, maxHeight: size.height);
    var actionsWidth = 0.0;
    if (hasChild(_BarSlot.actions)) {
      final actions = layoutChild(_BarSlot.actions, loose);
      actionsWidth = actions.width;
      final start = size.width - actionsWidth;
      positionChild(
        _BarSlot.actions,
        Offset(
          direction == TextDirection.ltr ? start : 0,
          (size.height - actions.height) / 2,
        ),
      );
    }

    if (hasChild(_BarSlot.center)) {
      const sidePad = 12.0;
      final maxCenterWidth = math.max(
        0.0,
        math.min(360.0, size.width - actionsWidth - sidePad * 2),
      );
      final center = layoutChild(
        _BarSlot.center,
        BoxConstraints(maxWidth: maxCenterWidth, maxHeight: size.height),
      );
      final idealStart = (size.width - center.width) / 2;
      final maxStart = math.max(
        sidePad,
        size.width - actionsWidth - sidePad - center.width,
      );
      final start = idealStart.clamp(sidePad, maxStart).toDouble();
      positionChild(
        _BarSlot.center,
        Offset(
          direction == TextDirection.ltr
              ? start
              : size.width - start - center.width,
          (size.height - center.height) / 2,
        ),
      );
    }
  }

  @override
  bool shouldRelayout(_WindowBarContentDelegate oldDelegate) =>
      direction != oldDelegate.direction;
}
