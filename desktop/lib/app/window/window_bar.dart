import 'dart:math' as math;

import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

class WindowFrame extends StatelessWidget {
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
  static const windowsCaptionWidth = 138.0;

  final MWindowBarLeadingRegion? leadingRegion;
  final Widget? leadingAction;
  final Widget? center;
  final List<Widget> actions;
  final bool showDivider;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final platform = context.theme.platform;
    final regionWidth = leadingRegion?.width ?? 0.0;
    final mainStart = regionWidth > 0
        ? regionWidth
        : (platform == TargetPlatform.macOS ? 72.0 : 0.0);
    final mainEnd = platform == TargetPlatform.windows
        ? windowsCaptionWidth
        : 0.0;

    // Window controls (including MField and tooltips) live above the router.
    return Overlay.wrap(
      child: Column(
        children: [
          SizedBox(
            height: barHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                MWindowBar(
                  height: barHeight,
                  leadingRegion: leadingRegion,
                  onDragStart: (_) => desktopWindow.startDragging(),
                  onDoubleTap: desktopWindow.toggleZoom,
                ),
                if (leadingAction != null)
                  PositionedDirectional(
                    start: mainStart + 8,
                    top: 0,
                    bottom: 0,
                    child: Center(child: leadingAction),
                  ),
                if (center != null || actions.isNotEmpty)
                  PositionedDirectional(
                    start: mainStart,
                    end: mainEnd,
                    top: 0,
                    bottom: 0,
                    child: CustomMultiChildLayout(
                      delegate: _WindowBarContentDelegate(
                        direction: Directionality.of(context),
                      ),
                      children: [
                        if (center case final middle?)
                          LayoutId(
                            id: _BarSlot.center,
                            child: Listener(
                              behavior: HitTestBehavior.opaque,
                              child: middle,
                            ),
                          ),
                        if (actions.isNotEmpty)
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
                                  children: actions,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (showDivider)
                  PositionedDirectional(
                    start: regionWidth,
                    end: 0,
                    bottom: 0,
                    child: const IgnorePointer(child: MDivider()),
                  ),
                if (platform == TargetPlatform.windows)
                  const Positioned(right: 0, top: 0, child: _CaptionButtons()),
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class ViewerWindowBar extends StatelessWidget {
  const ViewerWindowBar({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final platform = context.theme.platform;
    final windows = platform == TargetPlatform.windows;
    return SizedBox(
      height: 56,
      child: Stack(
        fit: StackFit.expand,
        children: [
          MWindowBar(
            height: 56,
            onDragStart: (_) => desktopWindow.startDragging(),
            onDoubleTap: desktopWindow.toggleZoom,
          ),
          Padding(
            padding: EdgeInsets.only(
              left: platform == TargetPlatform.macOS ? 76 : 12,
              right: windows ? WindowFrame.windowsCaptionWidth : 12,
            ),
            child: child,
          ),
          if (windows)
            const Positioned(right: 0, top: 0, child: _CaptionButtons()),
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

class _CaptionButtons extends StatefulWidget {
  const _CaptionButtons();

  @override
  State<_CaptionButtons> createState() => _CaptionButtonsState();
}

class _CaptionButtonsState extends State<_CaptionButtons> {
  bool _hoveringClose = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    Widget button(
      String label,
      IconData icon,
      VoidCallback action, {
      bool close = false,
    }) => Semantics(
      label: label,
      child: MInkWell(
        onTap: action,
        backgroundColor: MColors.transparent,
        hoverColor: close ? colors.windowsCloseHover : colors.fill,
        pressedColor: close ? colors.windowsCloseHover : colors.fillHover,
        child: SizedBox(
          width: 46,
          height: WindowFrame.barHeight,
          child: Icon(
            icon,
            size: 14,
            color: close && _hoveringClose
                ? colors.onWindowsCloseHover
                : colors.text,
          ),
        ),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(
          context.l10n.desktop.minimize,
          LucideIcons.minus,
          desktopWindow.minimize,
        ),
        ValueListenableBuilder(
          valueListenable: desktopWindow.maximized,
          builder: (context, maximized, _) => button(
            maximized
                ? context.l10n.desktop.restore
                : context.l10n.desktop.maximize,
            maximized ? LucideIcons.copy : LucideIcons.square,
            desktopWindow.toggleZoom,
          ),
        ),
        MouseRegion(
          onEnter: (_) => setState(() => _hoveringClose = true),
          onExit: (_) => setState(() => _hoveringClose = false),
          child: button(
            context.l10n.common.close,
            LucideIcons.x,
            desktopWindow.requestClose,
            close: true,
          ),
        ),
      ],
    );
  }
}
