import 'package:material_ui/material_ui.dart';
import 'package:mui/src/themes/color_scheme.dart';
import 'package:mui/src/themes/density.dart';
import 'package:mui/src/themes/mui_tokens.dart';
import 'package:mui/src/themes/tokens.dart';
import 'package:mui/src/themes/typography.dart';
import 'package:mui/src/themes/value.dart';

@immutable
class MuiThemeData with MuiValue {
  MuiThemeData(this.raw)
    : tokens = raw.extension<MuiTokens>() ?? MuiTokens.fallback(raw.brightness);

  final ThemeData raw;

  final MuiTokens tokens;

  Brightness get brightness => raw.brightness;

  bool get isDark => brightness == Brightness.dark;

  ColorScheme get colors => raw.colorScheme;

  late final MuiTypography typography = MuiTypography(
    raw.textTheme,
    raw.colorScheme,
    tokens.onMedia,
    tokens.font,
  );

  Color get onMedia => tokens.onMedia;

  MuiDimColors get dim => tokens.dim;

  Color get overlay => colors.surfaceContainerLowest.withValues(alpha: 0.9);

  Color get success => tokens.success.color;
  Color get info => tokens.info.color;
  Color get warning => tokens.warning.color;
  MuiStatusColors status(MuiStatus status) => tokens.status(status);

  MuiFontConfig get font => tokens.font;
  MuiRadii get radii => tokens.radii;
  MuiDensity get density => tokens.density;
  double containerRadius(MuiContainer role) => tokens.containerRadius(role);
  MuiSpacing get spacing => tokens.spacing;
  MuiMotion get motion => tokens.motion;
  MuiBorders get borders => tokens.borders;
  MuiElevations get elevations => tokens.elevations;
  MuiStateTokens get states => tokens.states;

  @override
  List<Object?> get props => [raw, tokens];
}
