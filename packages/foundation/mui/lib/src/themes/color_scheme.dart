import 'package:flutter/widgets.dart';
import 'package:mui/src/themes/color/radix_scales.dart';
import 'package:mui/src/themes/colors.dart';

/// Radix Themes accent presets, in palette order.
enum MuiAccent {
  tomato,
  red,
  ruby,
  crimson,
  pink,
  plum,
  purple,
  violet,
  iris,
  indigo,
  blue,
  cyan,
  teal,
  jade,
  green,
  grass,
  brown,
  orange,
  sky,
  mint,
  lime,
  yellow,
  amber,
  gold,
  bronze,
  gray;

  static MuiAccent fromName(String? name) =>
      values.firstWhere((accent) => accent.name == name, orElse: () => gray);

  RadixColor get _scale => radixAccents[index];
  Color get swatch => _scale.light.solid[8];
}

MuiColors resolveColorScheme(
  Brightness brightness,
  MuiAccent accent, {
  double contrastLevel = 0,
  Color onMedia = MColors.white,
}) {
  final dark = brightness == Brightness.dark;
  RadixScale mode(RadixColor scale) => dark ? scale.dark : scale.light;
  final scale = accent._scale;
  final gray = mode(matchingGray(scale));
  final accentPalette = mode(scale);
  final level = contrastLevel.clamp(0.0, 1.0);
  Color contrast(Color normal, Color high) => Color.lerp(normal, high, level)!;
  Color ink(RadixScale palette) =>
      contrast(palette.alpha[10], palette.solid[11]);
  Color border(RadixScale palette) =>
      contrast(palette.alpha[6], palette.alpha[7]);

  final background = dark ? gray.solid[0] : MColors.white;
  final raised = dark ? gray.solid[1] : MColors.white;

  MuiStatusColors status(RadixColor scale) {
    final palette = mode(scale);
    return MuiStatusColors(
      solid: palette.solid[8],
      solidHover: palette.solid[9],
      onSolid: scale.contrast,
      subtle: palette.alpha[2],
      subtleHover: palette.alpha[3],
      subtlePressed: palette.alpha[4],
      onSubtle: ink(palette),
      text: ink(palette),
      border: border(palette),
    );
  }

  return MuiColors(
    brightness: brightness,
    background: background,
    fillSubtle: gray.solid[1],
    fillTint: gray.alpha[1],
    fill: gray.alpha[2],
    fillHover: gray.alpha[3],
    fillPressed: gray.alpha[4],
    raised: raised,
    overlay: raised.withValues(alpha: .9),
    onMedia: onMedia,
    selected: gray.alpha[4],
    onSelected: gray.solid[11],
    thumb: dark ? gray.alpha[2] : background,
    text: contrast(gray.solid[11], dark ? MColors.white : MColors.black),
    textMuted: contrast(gray.solid[10], gray.solid[11]),
    border: border(gray),
    borderHover: gray.alpha[7],
    divider: contrast(gray.alpha[5], gray.alpha[6]),
    accent: accentPalette.solid[8],
    onAccent: scale.contrast,
    accentHover: accentPalette.solid[9],
    accentText: ink(accentPalette),
    accentSoftSubtle: accentPalette.alpha[1],
    accentSoft: accentPalette.alpha[2],
    accentSoftHover: accentPalette.alpha[3],
    accentSoftPressed: accentPalette.alpha[4],
    onAccentSoft: ink(accentPalette),
    accentBorder: border(accentPalette),
    accentBorderHover: accentPalette.alpha[7],
    selection: accentPalette.alpha[4],
    focus: accentPalette.solid[7],
    inverse: gray.solid[11],
    onInverse: gray.solid[0],
    scrim: MColors.black,
    shadow: MColors.black,
    chartIncoming: mode(radixTeal).solid[8],
    chartOutgoing: mode(radixViolet).solid[8],
    chartLow: gray.solid[3],
    chartHigh: accentPalette.solid[10],
    danger: status(radixRed),
    success: status(radixGrass),
    warning: status(radixAmber),
    info: status(radixBlue),
  );
}
