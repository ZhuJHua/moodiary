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
    this.footer,
  });

  static const width = 72.0;
  final List<MNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final MGlassNavAction? newAction;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => _NavigationColumn(
    rail: true,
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
  final MGlassNavAction? newAction;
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
  final MGlassNavAction? newAction;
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
    _tabIndex = index;
    for (var item = 0; item < _nodes.length; item++) {
      _nodes[item].skipTraversal = item != index;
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
    if (delta == 0 || event is KeyUpEvent || _nodes.isEmpty) {
      return KeyEventResult.ignored;
    }
    final focused = _nodes.indexWhere((item) => item.hasPrimaryFocus);
    final index = ((focused < 0 ? _tabIndex : focused) + delta) % _nodes.length;
    _setTabIndex(index);
    _nodes[index].requestFocus();
    return KeyEventResult.handled;
  }

  Widget _item(BuildContext context, int index) {
    final destination = widget.destinations[index];
    final selected = widget.selectedIndex == index;
    final rail = widget.rail;
    final radius = BorderRadius.circular(MuiRadius.forHeight(rail ? 36 : 32));
    return MTooltip(
      message: destination.label,
      shortcut: destination.shortcut,
      child: Semantics(
        button: true,
        selected: selected,
        label: rail ? destination.label : null,
        child: MInkWell(
          focusNode: _nodes[index],
          focusIndicator: rail ? .ring : .highlight,
          borderRadius: radius,
          onTap: () {
            _setTabIndex(index);
            widget.onDestinationSelected(index);
          },
          child: Container(
            width: rail ? 48 : double.infinity,
            height: rail ? 36 : null,
            constraints: const BoxConstraints(minHeight: 32),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? context.theme.colors.secondaryContainer : null,
              borderRadius: radius,
            ),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final action = widget.newAction;
    final radius = BorderRadius.circular(MuiRadius.forHeight(40));
    return SizedBox(
      width: widget.rail ? MNavRail.width : MSidebar.width,
      child: Material(
        color: colors.surfaceContainerLow,
        textStyle: context.theme.typography.bodyMedium.onSurface,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: widget.rail
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            spacing: 8,
            children: [
              if (action != null)
                MTooltip(
                  message: action.tooltip ?? '',
                  child: MInkWell(
                    borderRadius: radius,
                    onTap: action.onPressed,
                    child: Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: radius,
                      ),
                      child: action.icon,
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
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Semantics(
                                header: true,
                                child: Text(
                                  heading,
                                  style: context
                                      .theme
                                      .typography
                                      .labelSmall
                                      .onSurface,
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
    );
  }
}
