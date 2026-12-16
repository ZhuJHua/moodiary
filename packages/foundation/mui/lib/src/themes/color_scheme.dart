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
  final highContrast = level >= 0.5;
  final monochrome = accent == MuiAccent.gray;
  Color contrast(Color normal, Color high) => Color.lerp(normal, high, level)!;
  Color ink(RadixScale palette) =>
      contrast(palette.alpha[10], palette.solid[11]);
  Color border(RadixScale palette) =>
      contrast(palette.alpha[6], palette.alpha[7]);
  // Solid fills and their foregrounds switch polarity between step 9 and high-
  // contrast step 12, so snap at 0.5 instead of lerping through muddy midpoints.
  Color solid(RadixScale palette) =>
      highContrast ? palette.solid[11] : palette.solid[8];
  Color solidHover(RadixScale palette) => highContrast
      ? _highContrastSolidHover(palette.solid[11], dark: dark)
      : palette.solid[9];
  Color onSolid(RadixColor scale) =>
      highContrast ? gray.solid[0] : scale.contrast;

  final accentSolid = monochrome ? gray.solid[11] : solid(accentPalette);
  final onAccent = monochrome ? gray.solid[0] : onSolid(scale);
  final accentHover = monochrome
      ? _highContrastSolidHover(gray.solid[11], dark: dark)
      : solidHover(accentPalette);
  final accentPressed = _solidPressed(accentSolid);
  final accentInk = monochrome ? gray.solid[11] : ink(accentPalette);
  final background = dark ? gray.solid[0] : MColors.white;
  final raised = dark ? gray.solid[1] : MColors.white;

  MuiStatusColors status(RadixColor scale) {
    final palette = mode(scale);
    final fill = solid(palette);
    return MuiStatusColors(
      solid: fill,
      solidHover: solidHover(palette),
      solidPressed: _solidPressed(fill),
      onSolid: onSolid(scale),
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
    switchThumb: dark && (monochrome || highContrast)
        ? onAccent
        : MColors.white,
    text: contrast(gray.solid[11], dark ? MColors.white : MColors.black),
    textMuted: contrast(gray.solid[10], gray.solid[11]),
    border: border(gray),
    borderHover: gray.alpha[7],
    divider: contrast(gray.alpha[5], gray.alpha[6]),
    accent: accentSolid,
    onAccent: onAccent,
    accentHover: accentHover,
    accentPressed: accentPressed,
    accentText: accentInk,
    accentSoftSubtle: accentPalette.alpha[1],
    accentSoft: accentPalette.alpha[2],
    accentSoftHover: accentPalette.alpha[3],
    accentSoftPressed: accentPalette.alpha[4],
    onAccentSoft: accentInk,
    chipSelected: monochrome ? accentSolid : accentPalette.alpha[2],
    chipSelectedHover: monochrome ? accentHover : accentPalette.alpha[3],
    chipSelectedPressed: monochrome ? accentPressed : accentPalette.alpha[4],
    onChipSelected: monochrome ? onAccent : accentInk,
    accentBorder: border(accentPalette),
    accentBorderHover: accentPalette.alpha[7],
    selection: accentPalette.alpha[4],
    focus: contrast(accentPalette.solid[7], accentPalette.solid[10]),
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

Color _solidPressed(Color fill) => fill.computeLuminance() < 0.05
    ? Color.alphaBlend(MColors.white.withValues(alpha: 0.18), fill)
    : Color.alphaBlend(MColors.black.withValues(alpha: 0.16), fill);

Color _highContrastSolidHover(Color color, {required bool dark}) {
  // Radix Themes' high-contrast solid hover filters run in sRGB.
  double contrast(double channel) => (channel - .5) * .88 + .5;
  final r = contrast(color.r);
  final g = contrast(color.g);
  final b = contrast(color.b);
  final luma = .213 * r + .715 * g + .072 * b;
  final saturation = dark ? 1.3 : 1.1;
  final brightness = dark ? 1.18 : 1.1;
  double channel(double value) =>
      ((luma + (value - luma) * saturation) * brightness).clamp(0.0, 1.0);
  return Color.from(
    alpha: color.a,
    red: channel(r),
    green: channel(g),
    blue: channel(b),
  );
}
