import 'package:flutter/widgets.dart';

class MNavAction {
  final Widget icon;
  final String? tooltip;
  final VoidCallback? onPressed;

  const MNavAction({required this.icon, this.tooltip, this.onPressed});
}
