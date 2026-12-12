import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior, HitTestResult;
import 'package:mui/mui.dart';

import 'content_defaults.dart';

part 'side_panel.dart';

class MScaffold extends StatefulWidget {
  const MScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.bottomBar,
    this.fab,
    this.startPanel,
    this.endPanel,
    this.avoidKeyboard = true,
    this.extendBody = false,
    this.extendBodyBehindAppBar = false,
    this.backgroundColor,
  });

  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? bottomBar;
  final Widget? fab;
  final MSidePanel? startPanel;
  final MSidePanel? endPanel;
  final bool avoidKeyboard;
  final bool extendBody;
  final bool extendBodyBehindAppBar;
  final Color? backgroundColor;

  static MScaffoldState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<MScaffoldState>();

  static MScaffoldState of(BuildContext context) =>
      maybeOf(context) ?? (throw FlutterError('No MScaffold ancestor found.'));

  @override
  State<MScaffold> createState() => MScaffoldState();
}

class MScaffoldState extends State<MScaffold> with WidgetsBindingObserver {
  final _panels = GlobalKey<_PanelLayerState>();
  final _statusBar = GlobalKey();

  void openStartPanel() => _panels.currentState?.open(_Side.start);
  void openEndPanel() => _panels.currentState?.open(_Side.end);
  void closePanels() => _panels.currentState?.settle(false);
  bool get isStartPanelOpen => _panels.currentState?.openSide == _Side.start;
  bool get isEndPanelOpen => _panels.currentState?.openSide == _Side.end;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void handleStatusBarTap() {
    final marker = _statusBar.currentContext?.findRenderObject();
    final controller = PrimaryScrollController.maybeOf(context);
    if (marker == null || controller == null || !controller.hasClients) return;
    final hit = HitTestResult();
    WidgetsBinding.instance.hitTestInView(
      hit,
      Offset.zero,
      View.of(context).viewId,
    );
    if (hit.path.any((entry) => entry.target == marker)) {
      if (MediaQuery.disableAnimationsOf(context)) {
        controller.jumpTo(0);
      } else {
        controller.animateTo(
          0,
          duration: const Duration(seconds: 1),
          curve: Curves.easeOutCirc,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final appBar = widget.appBar;
    final bottomBar = widget.bottomBar;
    final fab = widget.fab;
    final bottomSafeArea = !widget.avoidKeyboard && viewInsets.bottom > 0
        ? viewPadding.bottom
        : padding.bottom;
    final layout = ColoredBox(
      color: widget.backgroundColor ?? context.theme.colors.background,
      child: ContentDefaults(
        child: CustomMultiChildLayout(
          delegate: _ScaffoldLayout(
            keyboard: widget.avoidKeyboard ? viewInsets.bottom : 0,
            statusBarHeight: padding.top,
            bottomSafeArea: bottomSafeArea,
            endSafeArea: rtl ? padding.left : padding.right,
            rtl: rtl,
            extendBody: widget.extendBody,
            behindAppBar: widget.extendBodyBehindAppBar,
          ),
          children: [
            LayoutId(
              id: _Slot.body,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final insets = constraints as _BodyConstraints;
                  var data = MediaQuery.of(context).removePadding(
                    removeTop: appBar != null,
                    removeBottom: bottomBar != null,
                  );
                  if (widget.avoidKeyboard) {
                    data = data.removeViewInsets(removeBottom: true);
                  }
                  return MediaQuery(
                    data: data.copyWith(
                      padding: data.padding.copyWith(
                        top: math.max(data.padding.top, insets.top),
                        bottom: math.max(data.padding.bottom, insets.bottom),
                      ),
                    ),
                    child: ScrollNotificationObserver(child: widget.body),
                  );
                },
              ),
            ),
            if (appBar != null)
              LayoutId(
                id: _Slot.appBar,
                child: Builder(
                  builder: (context) => MediaQuery.removePadding(
                    context: context,
                    removeBottom: true,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: appBar.preferredSize.height + padding.top,
                      ),
                      child: appBar,
                    ),
                  ),
                ),
              ),
            if (bottomBar != null)
              LayoutId(
                id: _Slot.bottomBar,
                child: Builder(
                  builder: (context) {
                    var data = MediaQuery.of(context)
                        .removePadding(removeTop: true);
                    if (!widget.avoidKeyboard && data.viewInsets.bottom > 0) {
                      data = data.copyWith(
                        padding: data.padding.copyWith(
                          bottom: data.viewPadding.bottom,
                        ),
                      );
                    }
                    return MediaQuery(data: data, child: bottomBar);
                  },
                ),
              ),
            if (fab != null)
              LayoutId(
                id: _Slot.fab,
                child: Builder(
                  builder: (context) => MediaQuery.removePadding(
                    context: context,
                    removeLeft: true,
                    removeRight: true,
                    removeBottom: true,
                    removeTop: true,
                    child: fab,
                  ),
                ),
              ),
            if (context.theme.platform == TargetPlatform.iOS)
              LayoutId(
                id: _Slot.statusBar,
                child: MetaData(
                  key: _statusBar,
                  behavior: HitTestBehavior.translucent,
                ),
              ),
          ],
        ),
      ),
    );
    return _PanelLayer(
      key: _panels,
      start: widget.startPanel,
      end: widget.endPanel,
      child: layout,
    );
  }
}

enum _Slot { body, appBar, bottomBar, fab, statusBar }

class _BodyConstraints extends BoxConstraints {
  _BodyConstraints(super.size, this.top, this.bottom) : super.tight();
  final double top;
  final double bottom;

  @override
  bool operator ==(Object other) =>
      other is _BodyConstraints &&
      super == other &&
      top == other.top &&
      bottom == other.bottom;

  @override
  int get hashCode => Object.hash(super.hashCode, top, bottom);
}

class _ScaffoldLayout extends MultiChildLayoutDelegate {
  _ScaffoldLayout({
    required this.keyboard,
    required this.statusBarHeight,
    required this.bottomSafeArea,
    required this.endSafeArea,
    required this.rtl,
    required this.extendBody,
    required this.behindAppBar,
  });
  static const _fabMargin = 16.0;
  final double keyboard;
  final double statusBarHeight;
  final double bottomSafeArea;
  final double endSafeArea;
  final bool rtl;
  final bool extendBody;
  final bool behindAppBar;

  @override
  void performLayout(Size size) {
    final loose = BoxConstraints.loose(size);
    final fullWidth = loose.tighten(width: size.width);
    final top = hasChild(_Slot.appBar)
        ? layoutChild(_Slot.appBar, fullWidth).height
        : 0.0;
    var bottom = 0.0;
    if (hasChild(_Slot.bottomBar)) {
      bottom = layoutChild(_Slot.bottomBar, fullWidth).height;
      positionChild(_Slot.bottomBar, Offset(0, size.height - bottom));
    }
    final bodyTop = behindAppBar ? 0.0 : top;
    final underBar = extendBody && keyboard <= bottom;
    final bodyBottom =
        size.height - (underBar ? 0 : math.max(keyboard, bottom));
    layoutChild(
      _Slot.body,
      _BodyConstraints(
        Size(size.width, math.max(0, bodyBottom - bodyTop)),
        behindAppBar ? top : 0,
        underBar ? bottom : 0,
      ),
    );
    positionChild(_Slot.body, Offset(0, bodyTop));
    if (hasChild(_Slot.fab)) {
      final fab = layoutChild(_Slot.fab, loose);
      final inset = math.max(keyboard, math.max(bottom, bottomSafeArea));
      final fabX = rtl
          ? endSafeArea + _fabMargin
          : size.width - endSafeArea - _fabMargin - fab.width;
      positionChild(
        _Slot.fab,
        Offset(fabX, size.height - inset - _fabMargin - fab.height),
      );
    }
    if (hasChild(_Slot.statusBar)) {
      layoutChild(_Slot.statusBar, fullWidth.tighten(height: statusBarHeight));
    }
  }

  @override
  bool shouldRelayout(_ScaffoldLayout old) =>
      old.keyboard != keyboard ||
      old.statusBarHeight != statusBarHeight ||
      old.bottomSafeArea != bottomSafeArea ||
      old.endSafeArea != endSafeArea ||
      old.rtl != rtl ||
      old.extendBody != extendBody ||
      old.behindAppBar != behindAppBar;
}
