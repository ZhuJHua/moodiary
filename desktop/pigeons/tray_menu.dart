import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/app/window/tray_menu.g.dart',
    dartPackageName: 'moodiary_desktop',
    cppHeaderOut: 'windows/runner/tray_menu.g.h',
    cppSourceOut: 'windows/runner/tray_menu.g.cpp',
    cppOptions: CppOptions(namespace: 'moodiary_desktop::tray_menu'),
  ),
)
class TrayMenuPalette {
  TrayMenuPalette({
    required this.raised,
    required this.border,
    required this.divider,
    required this.fillHover,
    required this.fillPressed,
    required this.text,
    required this.textMuted,
    required this.disabledText,
    required this.dangerSubtle,
    required this.dangerSubtlePressed,
    required this.dangerText,
    required this.dark,
  });

  int raised;
  int border;
  int divider;
  int fillHover;
  int fillPressed;
  int text;
  int textMuted;
  int disabledText;
  int dangerSubtle;
  int dangerSubtlePressed;
  int dangerText;
  bool dark;
}

class TrayMenuItemData {
  TrayMenuItemData({
    required this.id,
    required this.isSeparator,
    required this.label,
    required this.icon,
    required this.enabled,
    required this.hoverDestructive,
  });

  int id;
  bool isSeparator;
  String label;
  String icon;
  bool enabled;
  bool hoverDestructive;
}

@HostApi()
abstract class TrayMenuHost {
  @async
  int? show(List<TrayMenuItemData> items, TrayMenuPalette palette);

  void hide();
}
