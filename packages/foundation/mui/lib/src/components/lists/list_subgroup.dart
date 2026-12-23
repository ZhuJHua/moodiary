import 'package:flutter/foundation.dart' show internal;
import 'package:mui/mui.dart';

class MListSubgroup extends StatelessWidget {
  const MListSubgroup({
    super.key,
    required this.parent,
    required this.children,
  });

  final Widget parent;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    children: [
      parent,
      if (children.isNotEmpty)
        ListSubgroupScope(
          child: Column(mainAxisSize: .min, children: children),
        ),
    ],
  );
}

@internal
class ListSubgroupScope extends InheritedWidget {
  const ListSubgroupScope({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ListSubgroupScope>() != null;

  @override
  bool updateShouldNotify(ListSubgroupScope oldWidget) => false;
}
