import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

import '../../foundation/visible_focus_node.dart';

class MNavDestination {
  const MNavDestination({
    required this.icon,
    required this.label,
    this.selectedIcon,
    this.badge,
    this.shortcut,
  });

  final Widget icon;
  final Widget? selectedIcon;
  final String label;
  final Widget? badge;
  final ShortcutActivator? shortcut;

  Widget iconFor(bool selected, {bool showBadge = true}) {
    final glyph = selected ? selectedIcon ?? icon : icon;
    return badge != null && showBadge
        ? MBadge(label: badge, child: glyph)
        : glyph;
  }
}

class MNavRail extends StatelessWidget {
  const MNavRail({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.newAction,
    this.groupHeadings = const {},
    this.footer,
  });

  static const width = 72.0;
  final List<MNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final MNavAction? newAction;

  /// Rail groups use short dividers in place of the sidebar labels.
  final Map<int, String> groupHeadings;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => _NavigationColumn(
    rail: true,
    groupHeadings: groupHeadings,
    destinations: destinations,
    selectedIndex: selectedIndex,
    onDestinationSelected: onDestinationSelected,
    newAction: newAction,
    footer: footer,
  );
}

class MSidebar extends StatelessWidget {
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
  Widget build(BuildContext context) => collapsed
      ? MNavRail(
          destinations: destinations,
          selectedIndex: selectedIndex,
          onDestinationSelected: onDestinationSelected,
          newAction: newAction,
          groupHeadings: groupHeadings,
          footer: collapsedFooter,
        )
      : _NavigationColumn(
          rail: false,
          destinations: destinations,
          selectedIndex: selectedIndex,
          onDestinationSelected: onDestinationSelected,
          newAction: newAction,
          groupHeadings: groupHeadings,
          footer: footer,
        );
}

class _NavigationColumn extends StatefulWidget {
  const _NavigationColumn({
    required this.rail,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.groupHeadings = const {},
    this.newAction,
    this.footer,
  });
  final bool rail;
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

  Widget _item(BuildContext context, int index) {
    final colors = context.theme.colors;
    final destination = widget.destinations[index];
    final selected = widget.selectedIndex == index;
    final rail = widget.rail;
    final radius = BorderRadius.circular(MuiRadius.forHeight(rail ? 36 : 32));
    return MTooltip(
      message: rail || destination.shortcut != null ? destination.label : '',
      excludeFromSemantics: true,
      beside: true,
      shortcut: destination.shortcut,
      child: Semantics(
        button: true,
        selected: selected,
        label: rail ? destination.label : null,
        child: MInkWell(
          semanticButton: false,
          focusNode: _nodes[index],
          focusIndicator: rail ? .ring : .inset,
          borderRadius: radius,
          backgroundColor: selected ? colors.selected : MColors.transparent,
          hoverColor: selected ? colors.fillHover : colors.fill,
          pressedColor: selected ? colors.fillPressed : colors.fillHover,
          onTap: () {
            _setTabIndex(index);
            widget.onDestinationSelected(index);
          },
          child: Container(
            width: rail ? 48 : double.infinity,
            height: rail ? 36 : null,
            constraints: const BoxConstraints(minHeight: 32),
            alignment: Alignment.center,
            child: IconTheme.merge(
              data: IconThemeData(size: context.theme.density.iconLg),
              child: rail
                  ? destination.iconFor(selected)
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        spacing: 8,
                        children: [
                          destination.iconFor(selected, showBadge: false),
                          Expanded(child: Text(destination.label)),
                          ?destination.badge,
                        ],
                      ),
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
    final action = widget.newAction;
    final actionEnabled = action?.onPressed != null;
    final actionFill = actionEnabled ? colors.accent : theme.disabledFill;
    final actionInk = actionEnabled
        ? colors.onAccent
        : theme.disabledForeground;
    final label = widget.rail ? null : action?.tooltip;
    final actionHeight = theme.density.controlMd;
    final radius = BorderRadius.circular(MuiRadius.forHeight(actionHeight));
    final padding = MediaQuery.paddingOf(context);
    final ltr = Directionality.of(context) == TextDirection.ltr;
    final inset = ltr ? padding.left : padding.right;
    return FocusTraversalGroup(
      child: SizedBox(
        width: (widget.rail ? MNavRail.width : MSidebar.width) + inset,
        child: MSurface(
          color: colors.fillSubtle,
          radius: 0,
          clipBehavior: Clip.none,
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              8 + inset,
              8 + padding.top,
              8,
              8 + padding.bottom,
            ),
            child: Column(
              crossAxisAlignment: widget.rail
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              spacing: 8,
              children: [
                if (action != null)
                  MTooltip(
                    message: label == null ? action.tooltip ?? '' : '',
                    beside: true,
                    child: MInkWell(
                      enabled: actionEnabled,
                      borderRadius: radius,
                      onTap: action.onPressed,
                      backgroundColor: actionFill,
                      hoverColor: colors.accentHover,
                      pressedColor: colors.accentPressed,
                      child: Container(
                        width: label == null ? actionHeight : double.infinity,
                        height: actionHeight,
                        alignment: Alignment.center,
                        padding: label == null
                            ? null
                            : const EdgeInsets.symmetric(horizontal: 8),
                        child: IconTheme.merge(
                          data: IconThemeData(
                            color: actionInk,
                            size: theme.density.iconLg,
                          ),
                          child: label == null
                              ? action.icon
                              : Row(
                                  spacing: 8,
                                  children: [
                                    action.icon,
                                    Expanded(
                                      child: Text(
                                        label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.typography.labelLarge
                                            .withColor(actionInk),
                                      ),
                                    ),
                                  ],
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
                        spacing: 4,
                        children: [
                          for (
                            var index = 0;
                            index < widget.destinations.length;
                            index++
                          ) ...[
                            if (widget.groupHeadings[index] case final heading?)
                              if (widget.rail)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 5),
                                  child: SizedBox(width: 28, child: MDivider()),
                                )
                              else
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      8,
                                      index == 0 ? 4 : 12,
                                      8,
                                      0,
                                    ),
                                    child: Semantics(
                                      header: true,
                                      child: Text(
                                        heading,
                                        style: context
                                            .theme
                                            .typography
                                            .labelSmall
                                            .textMuted,
                                      ),
                                    ),
                                  ),
                                ),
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
