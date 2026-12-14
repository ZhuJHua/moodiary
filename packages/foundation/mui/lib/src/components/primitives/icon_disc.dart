import 'package:flutter/foundation.dart' show internal;
import 'package:mui/mui.dart';

@internal
class IconDisc extends StatelessWidget {
  const IconDisc({
    super.key,
    required this.icon,
    required this.size,
    required this.iconSize,
    required this.isDestructive,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: .circle,
        color: isDestructive ? colors.danger.subtle : colors.selected,
      ),
      child: Icon(
        icon,
        size: iconSize,
        color: isDestructive ? colors.danger.onSubtle : colors.onSelected,
      ),
    );
  }
}
