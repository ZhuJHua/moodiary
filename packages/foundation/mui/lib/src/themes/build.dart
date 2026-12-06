import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:mui/src/themes/color_scheme.dart';
import 'package:mui/src/themes/colors.dart';
import 'package:mui/src/themes/density.dart';
import 'package:mui/src/themes/mui_tokens.dart';
import 'package:mui/src/themes/theme_data.dart';
import 'package:mui/src/themes/tokens.dart';
import 'package:mui/src/themes/typography.dart';

SystemUiOverlayStyle systemOverlayStyleOf(Brightness brightness) {
  final icons = brightness == Brightness.dark
      ? Brightness.light
      : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: MColors.transparent,
    statusBarBrightness: brightness,
    statusBarIconBrightness: icons,
    systemStatusBarContrastEnforced: false,
    systemNavigationBarColor: MColors.transparent,
    systemNavigationBarIconBrightness: icons,
    systemNavigationBarContrastEnforced: false,
  );
}

MuiThemeData buildMuiTheme({
  required Brightness brightness,
  MuiAccent accent = const MuiAccent.neutral(),
  MuiFontConfig font = const MuiFontConfig(),
  MuiRadii radii = const MuiRadii(),
  MuiDensity density = const MuiDensity.touch(),
  MuiSpacing spacing = const MuiSpacing(),
  MuiMotion motion = const MuiMotion(),
  MuiBorders borders = const MuiBorders(),
  MuiElevations? elevations,
  MuiStateTokens states = const MuiStateTokens(),
  Color onMedia = const Color(0xFFFFFFFF),
  double contrastLevel = 0,
  TargetPlatform? platform,
}) {
  final roles = resolveColorRoles(
    brightness,
    accent,
    contrastLevel: contrastLevel,
  );
  final tokens = MuiTokens(
    onMedia: onMedia,
    dim: roles.dim,
    success: roles.status[MuiStatus.success]!,
    info: roles.status[MuiStatus.info]!,
    warning: roles.status[MuiStatus.warning]!,
    font: font,
    radii: radii,
    density: density,
    spacing: spacing,
    motion: motion,
    borders: borders,
    elevations: elevations ?? MuiElevations.of(brightness),
    states: states,
  );

  return MuiThemeData(
    colors: roles.scheme,
    tokens: tokens,
    platform: platform ?? defaultTargetPlatform,
  );
}
