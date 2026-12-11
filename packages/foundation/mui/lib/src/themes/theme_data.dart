import 'package:flutter/widgets.dart';
import 'package:mui/src/themes/colors.dart';
import 'package:mui/src/themes/density.dart';
import 'package:mui/src/themes/mui_tokens.dart';
import 'package:mui/src/themes/tokens.dart';
import 'package:mui/src/themes/typography.dart';
import 'package:mui/src/themes/value.dart';

@immutable
class MuiThemeData with MuiValue {
  MuiThemeData({
    required this.colors,
    required this.tokens,
    required this.platform,
    MuiTypography? typography,
  }) : typography =
           typography?.copyWith(colors: colors) ??
           MuiTypography(colors: colors, font: tokens.font, platform: platform);

  final MuiColors colors;
  final MuiTypography typography;
  final MuiTokens tokens;
  final TargetPlatform platform;

  Brightness get brightness => colors.brightness;
  bool get isDark => brightness == Brightness.dark;

  MuiThemeData copyWith({
    MuiColors? colors,
    MuiTypography? typography,
    MuiTokens? tokens,
    TargetPlatform? platform,
  }) => MuiThemeData(
    colors: colors ?? this.colors,
    typography:
        typography ??
        this.typography.copyWith(
          platform: platform != this.platform ? platform : null,
          font: tokens != null && tokens.font != this.tokens.font
              ? tokens.font
              : null,
        ),
    tokens: tokens ?? this.tokens,
    platform: platform ?? this.platform,
  );

  static MuiThemeData lerp(MuiThemeData a, MuiThemeData b, double t) {
    if (identical(a, b) || t == 0) return a;
    if (t == 1) return b;
    final colors = MuiColors.lerp(a.colors, b.colors, t);
    final tokens = a.tokens.lerp(b.tokens, t);
    return MuiThemeData(
      colors: colors,
      typography: MuiTypography.lerp(
        a.typography,
        b.typography,
        t,
        colors: colors,
      ),
      tokens: tokens,
      platform: t < 0.5 ? a.platform : b.platform,
    );
  }

  Color get disabledForeground =>
      colors.text.withValues(alpha: states.disabledOpacity);
  Color get disabledFill =>
      colors.text.withValues(alpha: states.disabledContainerOpacity);

  Color get danger => colors.danger.text;
  Color get success => colors.success.text;
  Color get info => colors.info.text;
  Color get warning => colors.warning.text;
  MuiStatusColors status(MuiStatus status) => colors.status(status);

  MuiFontConfig get font => typography.font;
  MuiRadii get radii => tokens.radii;
  MuiDensity get density => tokens.density;
  double containerRadius(MuiContainer role) => tokens.containerRadius(role);
  BorderRadius containerBorderRadius(MuiContainer role) =>
      tokens.containerBorderRadius(role);
  BorderRadius innerRadius(MuiContainer role, double inset) =>
      tokens.innerRadius(role, inset);
  MuiSpacing get spacing => tokens.spacing;
  MuiMotion get motion => tokens.motion;
  MuiBorders get borders => tokens.borders;
  MuiElevations get elevations => tokens.elevations;
  MuiStateTokens get states => tokens.states;

  @override
  List<Object?> get props => [colors, typography, tokens, platform];
}

extension MuiTargetPlatform on TargetPlatform {
  bool get isDesktop => switch (this) {
    TargetPlatform.windows ||
    TargetPlatform.macOS ||
    TargetPlatform.linux => true,
    _ => false,
  };

  bool get isApple =>
      this == TargetPlatform.iOS || this == TargetPlatform.macOS;
}
