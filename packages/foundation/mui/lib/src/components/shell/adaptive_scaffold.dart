import 'package:mui/mui.dart';

class MAdaptiveScaffold extends StatelessWidget {
  const MAdaptiveScaffold({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.body,
    this.newAction,
    this.collapsed = false,
    this.groupHeadings = const {},
    this.footer,
    this.collapsedFooter,
    this.bottomInset,
  }) : assert(selectedIndex >= 0 && selectedIndex < destinations.length);
  final List<MNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget body;
  final MGlassNavAction? newAction;
  final bool collapsed;
  final Map<int, String> groupHeadings;
  final Widget? footer;
  final Widget? collapsedFooter;
  final double? bottomInset;

  @override
  Widget build(BuildContext context) {
    final window = MWindowClass.of(context);
    final compact = window == MWindowClass.compact;
    return MSnackbarHost(
      bottomInset: bottomInset ?? (compact ? MGlassNavBar.barExtent : 0),
      child: Scaffold(
        extendBody: compact,
        body: Row(
          children: [
            switch (window) {
              MWindowClass.compact => const SizedBox.shrink(),
              MWindowClass.medium || MWindowClass.expanded => MNavRail(
                destinations: destinations,
                selectedIndex: selectedIndex,
                onDestinationSelected: onDestinationSelected,
                newAction: newAction,
                footer: collapsedFooter,
              ),
              MWindowClass.large || MWindowClass.xlarge => MSidebar(
                destinations: destinations,
                selectedIndex: selectedIndex,
                onDestinationSelected: onDestinationSelected,
                newAction: newAction,
                collapsed: collapsed,
                groupHeadings: groupHeadings,
                footer: footer,
                collapsedFooter: collapsedFooter,
              ),
            },
            Expanded(child: body),
          ],
        ),
        bottomNavigationBar: compact
            ? MGlassNavBar(
                destinations: [
                  for (final (index, destination) in destinations.indexed)
                    MGlassNavDestination(
                      icon: destination.iconFor(index == selectedIndex),
                      label: destination.label,
                    ),
                ],
                selectedIndex: selectedIndex,
                onDestinationSelected: onDestinationSelected,
                action: newAction,
              )
            : null,
      ),
    );
  }
}
