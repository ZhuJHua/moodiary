import 'package:flutter/widgets.dart';

class MNavAction {
  final Widget icon;
  final String? tooltip;
  final VoidCallback? onPressed;
  final ShortcutActivator? shortcut;

  const MNavAction({
    required this.icon,
    this.tooltip,
    this.onPressed,
    this.shortcut,
  });
}
