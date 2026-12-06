import 'package:mui/mui.dart';

enum ThemeAccentMode { neutral, system, custom }

MuiColorStyle colorStyleOf(String? name) => MuiColorStyle.values.firstWhere(
  (style) => style.name == name,
  orElse: () => MuiColorStyle.tonalSpot,
);
