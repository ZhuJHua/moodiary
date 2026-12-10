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
  List<Color> mode(RadixColor scale) =>
      dark ? scale.dark.solid : scale.light.solid;
  final grays = mode(radixGray);
  Color gray(int step) => grays[step - 1];
  Color text(Color normal, Color high) =>
      Color.lerp(normal, high, contrastLevel.clamp(0, 1))!;

  final background = dark ? gray(1) : MColors.white;
  final fill = gray(3);
  final fillStrong = gray(dark ? 4 : 3);
  final stronger = gray(dark ? 5 : 4);
  final scale = accent._scale;
  final steps = mode(scale);
  Color step(int n) => steps[n - 1];

  MuiStatusColors status(RadixColor scale) {
    final steps = mode(scale);
    final ink = text(steps[10], steps[11]);
    return MuiStatusColors(
      solid: steps[8],
      onSolid: scale.contrast,
      subtle: steps[2],
      // Step 11 misses 4.5:1 on step 3 for amber and blue.
      onSubtle: steps[11],
      text: ink,
      border: ink,
    );
  }

  return MuiColors(
    brightness: brightness,
    background: background,
    fillSubtle: gray(2),
    fill: fill,
    fillStrong: fillStrong,
    fillStronger: stronger,
    fillRaised: gray(dark ? 4 : 2),
    raised: dark ? fill : background,
    overlay: (dark ? fillStrong : background).withValues(alpha: .9),
    onMedia: onMedia,
    selected: gray(dark ? 6 : 5),
    onSelected: gray(12),
    thumb: dark ? gray(6) : MColors.white,
    text: text(gray(12), dark ? MColors.white : MColors.black),
    textMuted: text(gray(11), gray(12)),
    border: text(gray(9), gray(11)),
    divider: text(gray(6), gray(9)),
    accent: step(9),
    onAccent: scale.contrast,
    accentHover: step(10),
    accentText: text(step(11), step(12)),
    accentSubtle: step(3),
    onAccentSubtle: step(12),
    selection: step(5),
    focus: step(8),
    inverse: gray(12),
    onInverse: gray(1),
    scrim: MColors.black,
    shadow: MColors.black,
    chartIncoming: mode(radixTeal)[8],
    chartOutgoing: mode(radixViolet)[8],
    danger: status(radixRed),
    success: status(radixGrass),
    warning: status(radixAmber),
    info: status(radixBlue),
  );
}
