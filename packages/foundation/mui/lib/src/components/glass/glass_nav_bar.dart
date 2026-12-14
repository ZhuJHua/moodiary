import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as liquid;
import 'package:mui/mui.dart';

import 'glass_platform.dart';

const double _kBarTopPadding = 20;
const double _kBarHeight = 64;

class MGlassNavDestination {
  final Widget icon;
  final String label;

  const MGlassNavDestination({required this.icon, required this.label});
}

class MGlassNavBar extends StatelessWidget {
  /// Height the bar occupies above the bottom safe area: top padding plus the
  /// bar itself. Overlays such as snackbars add this to clear the bar.
  static const double barExtent = _kBarTopPadding + _kBarHeight;

  final List<MGlassNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final MNavAction? action;

  const MGlassNavBar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final action = this.action;
    void handleSelect(int index) {
      if (index != selectedIndex) MHaptics.selection(context);
      onDestinationSelected(index);
    }

    if (usesLiquidGlass) {
      final tooltip = action?.tooltip;
      final colors = context.theme.colors;
      return MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: liquid.GlassTabBar.bottom(
          quality: liquid.GlassQuality.premium,
          iconSize: 25,
          iconLabelSpacing: 2,
          selectedIconColor: colors.accentText,
          selectedLabelColor: colors.accentText,
          unselectedIconColor: colors.textMuted,
          unselectedLabelColor: colors.textMuted,
          tabs: [
            for (final destination in destinations)
              liquid.GlassTab(icon: destination.icon, label: destination.label),
          ],
          selectedIndex: selectedIndex,
          onTabSelected: handleSelect,
          extraButton: action == null
              ? null
              : liquid.GlassTabBarExtraButton(
                  icon: tooltip == null
                      ? action.icon
                      : MTooltip(
                          message: tooltip,
                          excludeFromSemantics: true,
                          child: action.icon,
                        ),
                  // GlassButton already wraps disabled actions in Opacity,
                  // so keep the disabled tint opaque to avoid double-dimming.
                  iconColor: action.onPressed == null
                      ? colors.text
                      : colors.accentText,
                  label: tooltip ?? '',
                  onTap: action.onPressed ?? () {},
                  enabled: action.onPressed != null,
                ),
        ),
      );
    }

    return _MGlassNavBarCommon(
      destinations: destinations,
      selectedIndex: selectedIndex,
      onDestinationSelected: handleSelect,
      action: action,
    );
  }
}

class _MGlassNavBarCommon extends StatefulWidget {
  final List<MGlassNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final MNavAction? action;

  const _MGlassNavBarCommon({
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.action,
  });

  @override
  State<_MGlassNavBarCommon> createState() => _MGlassNavBarCommonState();
}

class _MGlassNavBarCommonState extends State<_MGlassNavBarCommon>
    with SingleTickerProviderStateMixin {
  static final _spring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 560,
    ratio: 0.8,
  );

  late final _position = AnimationController.unbounded(
    vsync: this,
    value: widget.selectedIndex.toDouble(),
  );
  final _backdropKey = BackdropKey();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _position.value = widget.selectedIndex.toDouble();
    }
  }

  @override
  void didUpdateWidget(covariant _MGlassNavBarCommon oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = widget.selectedIndex.toDouble();
    if (oldWidget.destinations.length != widget.destinations.length ||
        MediaQuery.disableAnimationsOf(context)) {
      _position.value = target;
    } else if (oldWidget.selectedIndex != widget.selectedIndex) {
      _position.animateWith(
        SpringSimulation(
          _spring,
          _position.value,
          target,
          _position.velocity,
          snapToEnd: true,
          tolerance: const Tolerance(distance: 0.001, velocity: 0.02),
        ),
      );
    }
  }

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final action = widget.action;
    final bottom = math.max(20.0, MediaQuery.viewPaddingOf(context).bottom);
    final tabCount = widget.destinations.length;
    final scheme = context.theme.colors;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Padding(
        padding: .fromLTRB(20, _kBarTopPadding, 20, bottom),
        child: SizedBox(
          height: _kBarHeight,
          child: BackdropGroup(
            backdropKey: _backdropKey,
            child: CustomMultiChildLayout(
              delegate: _NavBarLayout(
                tabCount: tabCount,
                textDirection: Directionality.of(context),
              ),
              children: [
                LayoutId(
                  id: _NavBarSlot.track,
                  child: MGlassContainer.pill(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _SlidingPillPainter(
                          position: _position,
                          tabCount: tabCount,
                          textDirection: Directionality.of(context),
                          color: scheme.selected,
                        ),
                      ),
                    ),
                  ),
                ),
                for (var index = 0; index < tabCount; index++)
                  LayoutId(
                    id: index,
                    child: _Tab(
                      destination: widget.destinations[index],
                      selected: index == widget.selectedIndex,
                      onTap: () => widget.onDestinationSelected(index),
                    ),
                  ),
                if (action != null)
                  LayoutId(
                    id: _NavBarSlot.action,
                    child: _ActionButton(action: action),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _NavBarSlot { track, action }

class _NavBarLayout extends MultiChildLayoutDelegate {
  _NavBarLayout({required this.tabCount, required this.textDirection});

  static double insetFor(Size size) => math.min(4.0, size.shortestSide / 2);
  static const _actionGap = 8.0;

  final int tabCount;
  final TextDirection textDirection;

  @override
  void performLayout(Size size) {
    final hasAction = hasChild(_NavBarSlot.action);
    final actionSize = hasAction ? size.shortestSide : 0.0;
    final gap = hasAction ? math.min(_actionGap, size.width - actionSize) : 0.0;
    final trackWidth = size.width - actionSize - gap;
    final rtl = textDirection == .rtl;
    final trackLeft = rtl ? actionSize + gap : 0.0;
    layoutChild(
      _NavBarSlot.track,
      BoxConstraints.tightFor(width: trackWidth, height: size.height),
    );
    positionChild(_NavBarSlot.track, Offset(trackLeft, 0));

    if (hasAction) {
      layoutChild(
        _NavBarSlot.action,
        BoxConstraints.tight(Size.square(actionSize)),
      );
      positionChild(
        _NavBarSlot.action,
        Offset(
          rtl ? 0 : size.width - actionSize,
          (size.height - actionSize) / 2,
        ),
      );
    }

    if (tabCount == 0) return;
    final inset = insetFor(Size(trackWidth, size.height));
    final contentWidth = trackWidth - inset * 2;
    final tabWidth = contentWidth / tabCount;
    final tabHeight = size.height - inset * 2;
    final tabsLeft = trackLeft + inset;
    final tabConstraints = BoxConstraints.tightFor(
      width: tabWidth,
      height: tabHeight,
    );
    for (var index = 0; index < tabCount; index++) {
      final column = rtl ? tabCount - 1 - index : index;
      layoutChild(index, tabConstraints);
      positionChild(index, Offset(tabsLeft + column * tabWidth, inset));
    }
  }

  @override
  bool shouldRelayout(_NavBarLayout oldDelegate) =>
      tabCount != oldDelegate.tabCount ||
      textDirection != oldDelegate.textDirection;
}

class _SlidingPillPainter extends CustomPainter {
  _SlidingPillPainter({
    required this.position,
    required this.tabCount,
    required this.textDirection,
    required Color color,
  }) : _fill = Paint()..color = color,
       super(repaint: position);

  final AnimationController position;
  final int tabCount;
  final TextDirection textDirection;
  final Paint _fill;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || tabCount == 0) return;
    final inset = _NavBarLayout.insetFor(size);
    final contentWidth = size.width - inset * 2;
    final tabWidth = contentWidth / tabCount;
    final tabHeight = size.height - inset * 2;
    final rtl = textDirection == TextDirection.rtl;
    final stretch = math.min(position.velocity.abs() * 0.02, 0.2);
    final width = math.min(tabWidth * (1 + stretch), size.width);
    final height = tabHeight / (1 + stretch);
    final column = rtl ? tabCount - 1 - position.value : position.value;
    final overhang = inset / 2;
    final left = (column * tabWidth - (width - tabWidth) / 2).clamp(
      -overhang,
      math.max(-overhang, contentWidth - width + overhang),
    );
    final rect = Rect.fromLTWH(
      inset + left,
      (size.height - height) / 2,
      width,
      height,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(rect.shortestSide / 2)),
      _fill,
    );
  }

  @override
  bool shouldRepaint(_SlidingPillPainter old) =>
      old.position != position ||
      old.tabCount != tabCount ||
      old.textDirection != textDirection ||
      old._fill.color != _fill.color;
}

class _Tab extends StatelessWidget {
  final MGlassNavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  const _Tab({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final label = theme.typography.labelSmall;
    final inheritedStyle = DefaultTextStyle.of(context).style;
    final labelStyle = (selected ? label.emphasized : label).text.copyWith(
      color: selected ? theme.colors.accentText : theme.colors.textMuted,
      height: inheritedStyle.height,
      letterSpacing: inheritedStyle.letterSpacing,
    );
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: MInkWell(
        semanticButton: false,
        onTap: onTap,
        shape: const StadiumBorder(),
        hoverColor: MColors.transparent,
        pressedColor: MColors.transparent,
        child: ExcludeSemantics(
          child: SizedBox.expand(
            child: FittedBox(
              fit: .scaleDown,
              child: Column(
                mainAxisSize: .min,
                spacing: 2.0,
                children: [
                  IconTheme.merge(
                    data: IconThemeData(
                      size: 25,
                      color: selected
                          ? theme.colors.accentText
                          : theme.colors.textMuted,
                    ),
                    child: destination.icon,
                  ),
                  Text(
                    destination.label,
                    maxLines: 1,
                    overflow: .ellipsis,
                    textAlign: .center,
                    style: labelStyle,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatefulWidget {
  final MNavAction action;

  const _ActionButton({required this.action});

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton>
    with SingleTickerProviderStateMixin {
  static const _pressedScale = 0.96;
  static final _spring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 550,
    ratio: 0.8,
  );

  late final _scale = AnimationController.unbounded(vsync: this, value: 1);

  void _press() {
    _scale.animateTo(
      _pressedScale,
      duration: const Duration(milliseconds: 75),
      curve: Curves.easeOutCubic,
    );
  }

  void _release() {
    _scale.animateWith(
      SpringSimulation(
        _spring,
        _scale.value,
        1,
        0,
        snapToEnd: true,
        tolerance: const Tolerance(distance: 0.0001, velocity: 0.001),
      ),
    );
  }

  void _tap() {
    if (_scale.value >= 1) _scale.value = (1 + _pressedScale) / 2;
    _release();
    widget.action.onPressed?.call();
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final action = widget.action;
    final onPressed = action.onPressed;
    final tooltip = action.tooltip;
    final animate =
        onPressed != null && !MediaQuery.disableAnimationsOf(context);
    Widget button = Listener(
      onPointerDown: animate ? (_) => _press() : null,
      onPointerUp: animate ? (_) => _release() : null,
      onPointerCancel: animate ? (_) => _release() : null,
      child: MInkWell(
        semanticButton: false,
        enabled: onPressed != null,
        onTap: animate ? _tap : onPressed,
        shape: const CircleBorder(),
        hoverColor: MColors.transparent,
        pressedColor: MColors.transparent,
        child: ExcludeSemantics(
          child: ScaleTransition(
            scale: animate ? _scale : const AlwaysStoppedAnimation(1.0),
            child: MGlassContainer.circle(
              child: IconTheme.merge(
                data: IconThemeData(
                  size: 24,
                  color: onPressed == null
                      ? theme.disabledForeground
                      : theme.colors.accentText,
                ),
                child: Center(child: action.icon),
              ),
            ),
          ),
        ),
      ),
    );
    if (tooltip != null) {
      button = MTooltip(
        message: tooltip,
        excludeFromSemantics: true,
        child: button,
      );
    }
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      label: tooltip,
      child: button,
    );
  }
}
