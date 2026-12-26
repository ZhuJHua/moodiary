import 'dart:async' show unawaited;
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:mui/mui.dart';
import 'package:window_manager/window_manager.dart'
    show MaximizeButtonArea, WindowCaptionButton;

class WindowFrame extends StatefulWidget {
  const WindowFrame({
    super.key,
    required this.child,
    this.leadingRegion,
    this.leadingMenu,
    this.leadingAction,
    this.center,
    this.actions = const [],
    this.showDivider = true,
  });

  static const barHeight = 40.0;

  final MWindowBarLeadingRegion? leadingRegion;
  final Widget? leadingMenu;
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
    final platform = context.theme.platform;
    final isMac = platform == TargetPlatform.macOS;
    final isWindows = platform == TargetPlatform.windows;
    final stroke = MDivider.strokeOf(context);
    final railRegion = MNavRail.width + stroke;
    final fullRegion = MSidebar.width + stroke;

    // Window controls (including MField and tooltips) live above the router.
    return Overlay.wrap(
      child: Column(
        children: [
          SizedBox(
            height: WindowFrame.barHeight,
            child: ValueListenableBuilder<bool>(
              valueListenable: desktopWindow.isFullScreen,
              builder: (context, fullScreen, _) {
                final showCaptionButtons = isWindows && !fullScreen;
                final leftInset = isMac ? 80.0 : 0.0;
                final rightInset = showCaptionButtons
                    ? _WindowsCaptionButtons.width
                    : 0.0;
                return AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final region = widget.leadingRegion;
                    final regionWidth = region == null
                        ? 0.0
                        : _currentRegionWidth;
                    final hasSidebar = region != null && regionWidth > 0;
                    final expansion = !hasSidebar
                        ? 0.0
                        : ((regionWidth - railRegion) /
                                  (fullRegion - railRegion))
                              .clamp(0.0, 1.0);
                    final regionOpacity = !hasSidebar
                        ? 0.0
                        : ((expansion - 0.22) / 0.78).clamp(0.0, 1.0);
                    const toggleWidth = 28.0;
                    const windowsLeadingStart = 12.0;
                    final hasMenu = !isMac && widget.leadingMenu != null;
                    final collapsedToggleStart = isMac
                        ? 76.0
                        : hasMenu
                        ? windowsLeadingStart + toggleWidth + 4.0
                        : windowsLeadingStart;
                    const expandedToggleStart =
                        MSidebar.width - 8.0 - toggleWidth;
                    final toggleStart = lerpDouble(
                      collapsedToggleStart,
                      expandedToggleStart,
                      expansion,
                    )!;
                    final mainStart = isMac
                        ? (!hasSidebar
                              ? 80.0
                              : widget.leadingAction != null
                              ? lerpDouble(
                                  collapsedToggleStart + toggleWidth + 8.0,
                                  fullRegion,
                                  expansion,
                                )!
                              : regionWidth)
                        : (!hasSidebar
                              ? (hasMenu && widget.leadingAction != null
                                    ? collapsedToggleStart + toggleWidth + 8.0
                                    : hasMenu || widget.leadingAction != null
                                    ? windowsLeadingStart + toggleWidth + 8.0
                                    : 0.0)
                              : widget.leadingAction != null
                              ? lerpDouble(
                                  collapsedToggleStart + toggleWidth + 8.0,
                                  fullRegion,
                                  expansion,
                                )!
                              : hasMenu
                              ? lerpDouble(
                                  windowsLeadingStart + toggleWidth + 8.0,
                                  fullRegion,
                                  expansion,
                                )!
                              : regionWidth);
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
                          leftInset: leftInset,
                          rightInset: rightInset,
                          leadingRegion: effectiveRegion,
                          onDragStart: (_) => desktopWindow.startDragging(),
                          onDoubleTap: desktopWindow.toggleZoom,
                        ),
                        if (hasMenu)
                          PositionedDirectional(
                            start: windowsLeadingStart,
                            top: 0,
                            bottom: 0,
                            child: Center(child: widget.leadingMenu),
                          ),
                        if (widget.leadingAction != null)
                          PositionedDirectional(
                            start: hasSidebar
                                ? toggleStart
                                : isMac
                                ? mainStart + 8
                                : collapsedToggleStart,
                            top: 0,
                            bottom: 0,
                            child: Center(child: widget.leadingAction),
                          ),
                        if (widget.center != null || widget.actions.isNotEmpty)
                          PositionedDirectional(
                            start: mainStart,
                            end: rightInset,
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
                                        padding:
                                            const EdgeInsetsDirectional.only(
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
                        if (showCaptionButtons)
                          const PositionedDirectional(
                            end: 0,
                            top: 0,
                            bottom: 0,
                            child: _WindowsCaptionButtons(),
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
                );
              },
            ),
          ),
          Expanded(
            // Isolate route ModalBarrier BlockSemantics from the window bar above.
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: widget.child,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Keeps full-window routes clear of the window controls; [WindowFrame]
/// consumes the inset for its own content.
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
    final platform = context.theme.platform;
    final isMac = platform == TargetPlatform.macOS;
    final isWindows = platform == TargetPlatform.windows;
    return SizedBox(
      height: 56,
      child: ValueListenableBuilder<bool>(
        valueListenable: desktopWindow.isFullScreen,
        builder: (context, fullScreen, _) {
          final showCaptionButtons = isWindows && !fullScreen;
          final leftInset = isMac ? 80.0 : 0.0;
          final rightInset = showCaptionButtons
              ? _WindowsCaptionButtons.width
              : 0.0;
          return Stack(
            fit: StackFit.expand,
            children: [
              MWindowBar(
                height: 56,
                leftInset: leftInset,
                rightInset: rightInset,
                onDragStart: (_) => desktopWindow.startDragging(),
                onDoubleTap: desktopWindow.toggleZoom,
              ),
              Padding(
                padding: EdgeInsetsDirectional.only(
                  start: isMac ? 80.0 : 12.0,
                  end: rightInset + 12.0,
                ),
                child: child,
              ),
              if (showCaptionButtons)
                const PositionedDirectional(
                  end: 0,
                  top: 0,
                  height: WindowFrame.barHeight,
                  child: _WindowsCaptionButtons(),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _WindowsCaptionButtons extends StatelessWidget {
  const _WindowsCaptionButtons();

  static const width = 138.0;

  @override
  Widget build(BuildContext context) {
    final brightness = context.theme.brightness;
    final nativeWindow = desktopWindow.nativeWindow;
    return SizedBox(
      width: width,
      child: ValueListenableBuilder<bool>(
        valueListenable: desktopWindow.maximized,
        builder: (context, maximized, _) {
          final maximizeButton = maximized
              ? WindowCaptionButton.unmaximize(
                  brightness: brightness,
                  onPressed: desktopWindow.toggleZoom,
                )
              : WindowCaptionButton.maximize(
                  brightness: brightness,
                  onPressed: desktopWindow.toggleZoom,
                );
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WindowCaptionButton.minimize(
                brightness: brightness,
                onPressed: desktopWindow.minimize,
              ),
              if (nativeWindow != null)
                MaximizeButtonArea(window: nativeWindow, child: maximizeButton)
              else
                maximizeButton,
              WindowCaptionButton.close(
                brightness: brightness,
                onPressed: desktopWindow.requestClose,
              ),
            ],
          );
        },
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
