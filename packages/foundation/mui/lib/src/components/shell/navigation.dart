import 'dart:async' show unawaited;
import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

import '../../foundation/visible_focus_node.dart';

class MNavDestination {
  const MNavDestination({
    required this.icon,
    required this.label,
    this.selectedIcon,
    this.badge,
    this.showBadgeOnRail = true,
    this.shortcut,
  });

  final Widget icon;
  final Widget? selectedIcon;
  final String label;
  final Widget? badge;
  final bool showBadgeOnRail;
  final ShortcutActivator? shortcut;

  Widget iconFor(bool selected, {bool showBadge = true}) {
    final glyph = selected ? selectedIcon ?? icon : icon;
    return badge != null && showBadge && showBadgeOnRail
        ? MBadge(label: badge, child: glyph)
        : glyph;
  }
}

const _kSidebarMorphDuration = Duration(milliseconds: 240);
const _kSidebarMorphCurve = Cubic(0.22, 1.0, 0.36, 1.0);

class MNavRail extends StatelessWidget {
  const MNavRail({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.newAction,
    this.groupHeadings = const {},
    this.footer,
  }) : _columnKey = null;

  const MNavRail._internal({
    required this._columnKey,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.newAction,
    this.groupHeadings = const {},
    this.footer,
  });

  static const width = 52.0;
  final Key? _columnKey;
  final List<MNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final MNavAction? newAction;

  /// Rail groups use short dividers in place of the sidebar labels.
  final Map<int, String> groupHeadings;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => _NavigationColumn(
    key: _columnKey,
    expansion: 0.0,
    groupHeadings: groupHeadings,
    destinations: destinations,
    selectedIndex: selectedIndex,
    onDestinationSelected: onDestinationSelected,
    newAction: newAction,
    footer: footer,
  );
}

class MSidebar extends StatefulWidget {
  const MSidebar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.newAction,
    this.collapsed = false,
    this.groupHeadings = const {},
    this.footer,
    this.collapsedFooter,
  });

  static const width = 240.0;
  final List<MNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final MNavAction? newAction;
  final bool collapsed;
  final Map<int, String> groupHeadings;
  final Widget? footer;
  final Widget? collapsedFooter;

  @override
  State<MSidebar> createState() => _MSidebarState();
}

class _MSidebarState extends State<MSidebar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: widget.collapsed ? 0.0 : 1.0,
  );
  final _columnKey = GlobalKey();

  bool get _disableAnimations =>
      context
          .getInheritedWidgetOfExactType<MediaQuery>()
          ?.data
          .disableAnimations ??
      false;

  void _animateTo(bool expanded) {
    final target = expanded ? 1.0 : 0.0;
    if (_disableAnimations || _controller.value == target) {
      _controller.value = target;
      return;
    }
    unawaited(
      _controller.animateTo(
        target,
        duration: _kSidebarMorphDuration,
        curve: _kSidebarMorphCurve,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) && _controller.isAnimating) {
      _controller.value = widget.collapsed ? 0.0 : 1.0;
    }
  }

  @override
  void didUpdateWidget(MSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.collapsed != widget.collapsed) {
      _animateTo(!widget.collapsed);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) {
      final t = _controller.value;
      if (t == 0.0) {
        return MNavRail._internal(
          columnKey: _columnKey,
          destinations: widget.destinations,
          selectedIndex: widget.selectedIndex,
          onDestinationSelected: widget.onDestinationSelected,
          newAction: widget.newAction,
          groupHeadings: widget.groupHeadings,
          footer: widget.collapsedFooter ?? widget.footer,
        );
      }
      return _NavigationColumn(
        key: _columnKey,
        expansion: t,
        destinations: widget.destinations,
        selectedIndex: widget.selectedIndex,
        onDestinationSelected: widget.onDestinationSelected,
        newAction: widget.newAction,
        groupHeadings: widget.groupHeadings,
        footer: widget.footer,
      );
    },
  );
}

class _NavigationColumn extends StatefulWidget {
  const _NavigationColumn({
    super.key,
    required this.expansion,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.groupHeadings = const {},
    this.newAction,
    this.footer,
  });
  final double expansion;
  final List<MNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Map<int, String> groupHeadings;
  final MNavAction? newAction;
  final Widget? footer;

  @override
  State<_NavigationColumn> createState() => _NavigationColumnState();
}

class _NavigationColumnState extends State<_NavigationColumn> {
  final _nodes = <FocusNode>[];
  int _tabIndex = 0;

  void _syncNodes() {
    while (_nodes.length > widget.destinations.length) {
      _nodes.removeLast().dispose();
    }
    while (_nodes.length < widget.destinations.length) {
      _nodes.add(visibleFocusNode());
    }
    _setTabIndex(widget.selectedIndex);
  }

  void _setTabIndex(int index) {
    final valid = index >= 0 && index < _nodes.length ? index : 0;
    _tabIndex = valid;
    for (var item = 0; item < _nodes.length; item++) {
      _nodes[item].skipTraversal = item != valid;
    }
  }

  @override
  void initState() {
    super.initState();
    _syncNodes();
  }

  @override
  void didUpdateWidget(_NavigationColumn oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedIndex != oldWidget.selectedIndex ||
        widget.destinations.length != _nodes.length) {
      _syncNodes();
    }
  }

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  KeyEventResult _navigate(FocusNode node, KeyEvent event) {
    final delta = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => -1,
      LogicalKeyboardKey.arrowDown => 1,
      _ => 0,
    };
    if (delta == 0 ||
        _nodes.isEmpty ||
        !SingleActivator(event.logicalKey)
            .accepts(event, HardwareKeyboard.instance)) {
      return KeyEventResult.ignored;
    }
    final focused = _nodes.indexWhere((item) => item.hasPrimaryFocus);
    final index = ((focused < 0 ? _tabIndex : focused) + delta) % _nodes.length;
    _setTabIndex(index);
    _nodes[index].requestFocus();
    return KeyEventResult.handled;
  }

  Widget _groupHeader(BuildContext context, int index, String heading) {
    final t = widget.expansion;
    if (t == 0.0) {
      return const SizedBox(
        height: 13,
        child: Center(child: SizedBox(width: 20, child: MDivider())),
      );
    }
    final expandedHeight = index == 0 ? 20.0 : 28.0;
    final labelStyle = context.theme.typography.labelSmall.textMuted;
    final labelOpacity = ((t - 0.35) / 0.65).clamp(0.0, 1.0);
    final dividerOpacity = (1.0 - t * 2.5).clamp(0.0, 1.0);
    const fullInner = MSidebar.width - 16.0;
    return SizedBox(
      height: lerpDouble(13.0, expandedHeight, t),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (dividerOpacity > 0)
            Opacity(
              opacity: dividerOpacity,
              child: const Center(
                child: SizedBox(width: 20, child: MDivider()),
              ),
            ),
          if (labelOpacity > 0)
            ClipRect(
              child: OverflowBox(
                alignment: AlignmentDirectional.bottomStart,
                minWidth: fullInner,
                maxWidth: fullInner,
                minHeight: expandedHeight,
                maxHeight: expandedHeight,
                child: Align(
                  alignment: AlignmentDirectional.bottomStart,
                  child: Opacity(
                    opacity: labelOpacity,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 2),
                      child: Semantics(
                        header: true,
                        child: Text(
                          heading,
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: labelStyle,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _morphRow({
    required double itemSize,
    required double labelOpacity,
    required Widget icon,
    required Widget label,
    Widget? trailing,
  }) {
    const fullInner = MSidebar.width - 16.0;
    return ClipRect(
      child: OverflowBox(
        alignment: AlignmentDirectional.centerStart,
        minWidth: fullInner,
        maxWidth: fullInner,
        child: SizedBox(
          width: fullInner,
          height: itemSize,
          child: Row(
            children: [
              SizedBox.square(
                dimension: itemSize,
                child: Center(child: icon),
              ),
              Expanded(
                child: Opacity(
                  opacity: labelOpacity,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: Row(
                      spacing: 8,
                      children: [
                        Expanded(child: label),
                        ?trailing,
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, int index) {
    final theme = context.theme;
    final colors = theme.colors;
    final destination = widget.destinations[index];
    final selected = widget.selectedIndex == index;
    final t = widget.expansion;
    final isCollapsed = t == 0.0;
    final preferRail = t < 0.5;
    final itemSize = theme.density.controlMd;
    final radius = BorderRadius.circular(MuiRadius.forHeight(itemSize));
    final labelOpacity = ((t - 0.28) / 0.72).clamp(0.0, 1.0);
    return MTooltip(
      message: preferRail || destination.shortcut != null
          ? destination.label
          : '',
      excludeFromSemantics: true,
      beside: true,
      shortcut: destination.shortcut,
      child: Semantics(
        button: true,
        selected: selected,
        label: isCollapsed ? destination.label : null,
        child: MInkWell(
          semanticButton: false,
          focusNode: _nodes[index],
          focusIndicator: preferRail ? .ring : .inset,
          borderRadius: radius,
          backgroundColor: selected ? colors.selected : MColors.transparent,
          hoverColor: selected ? colors.fillHover : colors.fill,
          pressedColor: selected ? colors.fillPressed : colors.fillHover,
          onTap: () {
            _setTabIndex(index);
            widget.onDestinationSelected(index);
          },
          child: SizedBox(
            width: double.infinity,
            height: itemSize,
            child: IconTheme.merge(
              data: IconThemeData(size: theme.density.iconLg),
              child: isCollapsed
                  ? Center(child: destination.iconFor(selected))
                  : _morphRow(
                      itemSize: itemSize,
                      labelOpacity: labelOpacity,
                      icon: destination.iconFor(selected, showBadge: false),
                      label: Text(
                        destination.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: destination.badge,
                    ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final t = widget.expansion;
    final isCollapsed = t == 0.0;
    final preferRail = t < 0.5;
    final action = widget.newAction;
    final actionEnabled = action?.onPressed != null;
    final actionFill = actionEnabled ? colors.accent : theme.disabledFill;
    final actionInk = actionEnabled
        ? colors.onAccent
        : theme.disabledForeground;
    final itemSize = theme.density.controlMd;
    final radius = BorderRadius.circular(MuiRadius.forHeight(itemSize));
    final padding = MediaQuery.paddingOf(context);
    final ltr = Directionality.of(context) == TextDirection.ltr;
    final inset = ltr ? padding.left : padding.right;
    final railSidePad = ((MNavRail.width - itemSize) / 2).clamp(0.0, 24.0);
    final sidePad = lerpDouble(railSidePad, 8.0, t)!;
    final outerWidth = lerpDouble(MNavRail.width, MSidebar.width, t)! + inset;
    final labelOpacity = ((t - 0.28) / 0.72).clamp(0.0, 1.0);

    return FocusTraversalGroup(
      child: SizedBox(
        width: outerWidth,
        child: MSurface(
          color: colors.fillSubtle,
          radius: 0,
          clipBehavior: Clip.none,
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              sidePad + inset,
              8 + padding.top,
              sidePad,
              8 + padding.bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                if (action != null)
                  MTooltip(
                    message: preferRail ? (action.tooltip ?? '') : '',
                    shortcut: preferRail ? action.shortcut : null,
                    beside: true,
                    child: MInkWell(
                      enabled: actionEnabled,
                      borderRadius: radius,
                      onTap: action.onPressed,
                      backgroundColor: actionFill,
                      hoverColor: colors.accentHover,
                      pressedColor: colors.accentPressed,
                      child: SizedBox(
                        width: double.infinity,
                        height: itemSize,
                        child: IconTheme.merge(
                          data: IconThemeData(
                            color: actionInk,
                            size: theme.density.iconLg,
                          ),
                          child: isCollapsed
                              ? Center(child: action.icon)
                              : _morphRow(
                                  itemSize: itemSize,
                                  labelOpacity: labelOpacity,
                                  icon: action.icon,
                                  label: Text(
                                    action.tooltip ?? '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.typography.labelLarge
                                        .withColor(actionInk),
                                  ),
                                  trailing: switch (action.shortcut) {
                                    final shortcut? => Text(
                                      MKeys.label(
                                        shortcut,
                                        platform: theme.platform,
                                      ),
                                      style: theme.typography.labelSmall
                                          .withColor(
                                            actionInk.withValues(alpha: 0.72),
                                          ),
                                    ),
                                    null => null,
                                  },
                                ),
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: Focus(
                    canRequestFocus: false,
                    skipTraversal: true,
                    onKeyEvent: _navigate,
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 4,
                        children: [
                          for (
                            var index = 0;
                            index < widget.destinations.length;
                            index++
                          ) ...[
                            if (widget.groupHeadings[index] case final heading?)
                              _groupHeader(context, index, heading),
                            _item(context, index),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                ?widget.footer,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
