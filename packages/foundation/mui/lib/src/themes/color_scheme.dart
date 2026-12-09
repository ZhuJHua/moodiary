import 'package:flutter/widgets.dart';
import 'package:mui/src/themes/color/accent_scale.dart';
import 'package:mui/src/themes/color/oklab.dart';
import 'package:mui/src/themes/color/radix_accent.dart';
import 'package:mui/src/themes/color/radix_scales.dart';
import 'package:mui/src/themes/colors.dart';
import 'package:mui/src/themes/value.dart';

/// Radix step 9 swatches. Gray has its own neutral accent.
final kAccentSwatches = List<Color>.unmodifiable([
  for (final scale in const [
    radixRed,
    radixOrange,
    radixAmber,
    radixGreen,
    radixTeal,
    radixBlue,
    radixIndigo,
    radixViolet,
  ])
    scale.light[8],
]);

@immutable
class MuiAccent with MuiValue {
  const MuiAccent.neutral() : seed = null;

  const MuiAccent.seeded(Color this.seed);

  final Color? seed;

  /// A gray seed is neutral too: it has no hue to build an accent from.
  bool get isNeutral =>
      seed == null || OkLab.fromArgb(seed!.toARGB32()).lch.c < neutralChroma;

  @override
  List<Object?> get props => [seed];
}

MuiColors resolveColorScheme(
  Brightness brightness,
  MuiAccent accent, {
  double contrastLevel = 0,
  Color onMedia = MColors.white,
}) {
  final dark = brightness == Brightness.dark;
  final grays = grayScale(dark);
  Color gray(int step) => Color(grays[step - 1]);
  Color text(Color normal, Color high) =>
      Color.lerp(normal, high, contrastLevel.clamp(0, 1))!;

  final background = dark ? gray(1) : MColors.white;
  final fill = gray(3);
  final fillStrong = gray(dark ? 4 : 3);
  final stronger = gray(dark ? 5 : 4);
  final scale = radixAccent(dark)
      .generate(seed: accent.seed?.toARGB32(), contrastLevel: contrastLevel);
  Color step(int n) => Color(scale.steps[n - 1]);
  final ink = text(step(11), step(12));
  final solid = scale.steps[8];
  List<Color> mode(RadixScale scale) => dark ? scale.dark : scale.light;
  MuiStatusColors status(RadixScale scale) {
    final steps = mode(scale);
    final radixSolid = steps[8].toARGB32();
    final solid = solidForWhiteLabel(
      radixSolid,
      origin: radixSolid,
      background: background.toARGB32(),
    );
    final ink = text(steps[10], steps[11]);
    return MuiStatusColors(
      solid: Color(solid),
      onSolid: Color(foregroundFor(solid, OkLab.fromArgb(solid).lch)),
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
    fillTrack: gray(4),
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
    onAccent: Color(scale.foreground),
    accentHover: step(10),
    accentText: scale.neutral
        ? step(9)
        : Color(
            guardContrast(
              ink.toARGB32(),
              [
                background.toARGB32(),
                fill.toARGB32(),
                fillStrong.toARGB32(),
                stronger.toARGB32(),
              ],
              4.5,
              dark: dark,
            ),
          ),
    accentSubtle: step(3),
    onAccentSubtle: step(12),
    selection: step(5),
    // A seed can clear the page threshold but disappear against a control.
    focus: Color(guardContrast(solid, [stronger.toARGB32()], 3, dark: dark)),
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
