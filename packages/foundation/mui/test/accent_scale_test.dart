import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/themes/color/accent_scale.dart';
import 'package:mui/src/themes/color/oklab.dart';
import 'package:mui/src/themes/color/radix_accent.dart';
import 'package:mui/src/themes/color/radix_scales.dart';

const _belowCutoff = 0xFF4F4B5D;
const _aboveCutoff = 0xFF535643;
final _random = math.Random(0x524144);
final _seeds = <int>{
  for (final template in [
    radixRed,
    radixOrange,
    radixAmber,
    radixYellow,
    radixGreen,
    radixTeal,
    radixBlue,
    radixIndigo,
    radixViolet,
  ])
    template.light.solid[8].toARGB32(),
  for (final swatch in kAccentSwatches) swatch.toARGB32(),
  0xFFA72126,
  0xFFC2703A,
  0xFFECD452,
  0xFF4F794A,
  0xFF2E59A7,
  0xFF45465E,
  0xFFFFFFFF,
  0xFF000000,
  0xFF808182,
  0xFFFFFFAA,
  0xFF000040,
  0xFFB46060,
  _belowCutoff,
  _aboveCutoff,
  for (var i = 0; i < 500; i++) 0xFF000000 | _random.nextInt(1 << 24),
};

void main() {
  test('sRGB primaries and OKLab distances use Ottosson’s unit lightness', () {
    final red = OkLab.fromArgb(0xFFFF0000);
    expect(red.l, closeTo(.62795536, 1e-7));
    expect(red.a, closeTo(.22486306, 1e-7));
    expect(red.b, closeTo(.12584630, 1e-7));
    expect(const OkLab(0, 0, 0).deltaE(const OkLab(0, .3, .4)), .5);
    for (final seed in {..._seeds, 0xFF0000FF, 0xFF00FF00, 0xFFFF0000}) {
      final lab = OkLab.fromArgb(seed);
      expect(lab.lch.lab.deltaE(lab), lessThan(1e-12));
      expect(lab.lch.toArgb(), seed, reason: seed.toRadixString(16));
    }
  });
  test(
    'gamut mapping keeps lightness and hue and reaches the sRGB boundary',
    () {
      for (final hue in [-2.0, -1.0, 0.0, 1.0, 2.0]) {
        final argb = OkLch(.65, .6, hue).toArgb();
        final mapped = OkLab.fromArgb(argb).lch;
        expect(mapped.l, closeTo(.65, .002));
        expect(mapped.h, closeTo(hue, .015));
        expect(mapped.c, lessThan(.6));
        expect(
          [
            argb >> 16 & 255,
            argb >> 8 & 255,
            argb & 255,
          ].any((v) => v == 0 || v == 255),
          isTrue,
        );
      }
    },
  );
  test('WCAG ratios use linearized 8-bit sRGB', () {
    expect(contrastRatio(0xFFFFFFFF, 0xFF000000), 21);
    expect(contrastRatio(0xFFFF0000, 0xFFFF0000), 1);
    expect(contrastRatio(0xFF777777, 0xFFFFFFFF), closeTo(4.47809, .00001));
    expect(contrastRatio(0xFF000000, 0xFFFF0000), closeTo(5.252, 1e-10));
  });
  test('triangle projection handles exact matches, coincident samples and obtuse angles', () {
    expect(triangleMix(0, 1, 1), 0);
    expect(triangleMix(1, 1, 0), 0);
    expect(triangleMix(0, 0, 0), 0);
    expect(triangleMix(1, 0, 1), 0);
    expect(triangleMix(1, 2, 1), 0);
    expect(triangleMix(1, 1, 1), .5);
    expect(triangleMix(1, 2, 3), .25);
  });
  test('quantized near-neutral seeds straddle the chroma cutoff', () {
    expect(OkLab.fromArgb(_belowCutoff).lch.c, closeTo(.0299, 1e-7));
    expect(OkLab.fromArgb(_aboveCutoff).lch.c, closeTo(.0301, 1e-7));
    expect(const MuiAccent.seeded(Color(_belowCutoff)).isNeutral, isTrue);
    expect(const MuiAccent.seeded(Color(_aboveCutoff)).isNeutral, isFalse);
  });
  test('page and ink guards use the corrected solid', () {
    final blue = resolveColorScheme(
      .dark,
      const MuiAccent.seeded(Color(0xFF000040)),
    );
    // Lifted from the page to the template's step 9, then darkened for white.
    expect(blue.accent, const Color(0xFF4271DE));
    expect(blue.onAccent, MColors.white);
    final amber = resolveColorScheme(
      .light,
      const MuiAccent.seeded(Color(0xFFFFC53D)),
    );
    expect(amber.accent, const Color(0xFFBE8D00));
    expect(amber.onAccent, const Color(0xFF2B2009));
    for (final mode in Brightness.values) {
      final rose = resolveColorScheme(
        mode,
        const MuiAccent.seeded(Color(0xFFB46060)),
      );
      // White misses 4.5:1 by a hair, so a slight darkening keeps it.
      expect(rose.accent, const Color(0xFFB25E5F));
      expect(rose.onAccent, MColors.white);
    }
  });
  test('presets darken a little for a white label or keep a dark one', () {
    String hex(Color c) => c.toARGB32().toRadixString(16);
    for (final mode in Brightness.values) {
      for (final (seed, solid) in [
        (0xFFE5484D, 0xFFD93B43),
        (0xFFF76B15, 0xFFC85200),
        (0xFF30A46C, 0xFF008854),
        (0xFF12A594, 0xFF008577),
        (0xFF0090FF, 0xFF0078D6),
        (0xFF3E63DD, 0xFF3E63DD),
        (0xFF6E56CF, 0xFF6E56CF),
      ]) {
        final c = resolveColorScheme(mode, MuiAccent.seeded(Color(seed)));
        expect(hex(c.accent), hex(Color(solid)), reason: '$mode $seed');
        expect(c.onAccent, MColors.white, reason: '$mode $seed');
      }
      final amber = resolveColorScheme(
        mode,
        const MuiAccent.seeded(Color(0xFFFFC53D)),
      );
      expect(amber.onAccent, const Color(0xFF2B2009), reason: '$mode');
    }
  });
  for (final mode in Brightness.values) {
    final dark = mode == Brightness.dark;
    for (final contrast in [0.0, 1.0]) {
      test(
        '$mode contrast $contrast preserves the scale and adjacent WCAG pairs',
        () {
          for (final seed in _seeds) {
            final accent = MuiAccent.seeded(Color(seed));
            final c = resolveColorScheme(mode, accent, contrastLevel: contrast);
            final scale = radixAccent(dark)
                .generate(seed: seed, contrastLevel: contrast);
            final steps = scale.steps;
            final id = '${seed.toRadixString(16)} $mode $contrast';
            expect(steps, hasLength(12), reason: id);
            for (final value in steps) {
              expect(
                value,
                inInclusiveRange(0xFF000000, 0xFFFFFFFF),
                reason: id,
              );
            }
            for (final i in [0, 1, 2, 3, 4, 5, 6, 10]) {
              final difference =
                  OkLab.fromArgb(steps[i + 1]).l - OkLab.fromArgb(steps[i]).l;
              expect(
                dark ? difference : -difference,
                greaterThanOrEqualTo(0),
                reason: '$id steps ${i + 1}/${i + 2}',
              );
            }
            final nearPage =
                100 * OkLab.fromArgb(seed).deltaE(OkLab.fromArgb(steps.first)) <
                25;
            final lowContrast =
                contrastRatio(seed, c.background.toARGB32()) < 3;
            if (accent.isNeutral) {
              expect(steps[8], dark ? 0xFFFFFFFF : 0xFF000000, reason: id);
            } else if (!nearPage) {
              final seedL = OkLab.fromArgb(seed).lch.l;
              final solidL = OkLab.fromArgb(steps[8]).lch.l;
              if (steps[8] == seed) {
                expect(lowContrast, isFalse, reason: id);
              } else if (!lowContrast) {
                // The only other correction darkens towards a white label.
                expect(scale.foreground, 0xFFFFFFFF, reason: id);
                expect(solidL, lessThan(seedL), reason: id);
                expect(
                  seedL - solidL,
                  lessThanOrEqualTo(whiteLabelBudget + .002),
                  reason: id,
                );
              }
            }
            expect(c.accent, Color(steps[8]), reason: id);
            expect(c.onAccent, Color(scale.foreground), reason: id);
            if (contrastRatio(steps[8], c.fillStronger.toARGB32()) >= 3) {
              expect(c.focus, c.accent, reason: id);
            }
            final text = accent.isNeutral
                ? steps[8]
                : steps[contrast == 1 ? 11 : 10];
            final textSurfaces = [
              c.background,
              c.raised,
              c.fill,
              c.fillStrong,
              c.fillStronger,
            ];
            if (textSurfaces.every(
              (surface) => contrastRatio(text, surface.toARGB32()) >= 4.5,
            )) {
              expect(c.accentText, Color(text), reason: id);
            }
            expect(c.accentHover, Color(steps[9]), reason: id);
            expect(
              (OkLab.fromArgb(steps[9]).l - OkLab.fromArgb(steps[8]).l).abs(),
              greaterThanOrEqualTo(.015),
              reason: '$id hover stays visible',
            );
            expect(c.selection, Color(steps[4]), reason: id);
            expect(c.onAccentSubtle, Color(steps[11]), reason: id);
            expect(c.accentSubtle, Color(steps[2]), reason: id);
            void pair(String name, Color a, Color b, double required) {
              final ratio = contrastRatio(a.toARGB32(), b.toARGB32());
              expect(
                ratio,
                greaterThanOrEqualTo(required),
                reason: '$id $name',
              );
            }

            pair('button', c.onAccent, c.accent, 4.5);
            pair('hover/pressed button', c.onAccent, c.accentHover, 4.5);
            pair('accent on page', c.accent, c.background, 3);
            for (final surface in [c.background, c.raised, c.fillStronger]) {
              pair('focus', c.focus, surface, 3);
            }
            for (final surface in textSurfaces) {
              pair('accent text', c.accentText, surface, 4.5);
            }
            pair('accent subtle', c.onAccentSubtle, c.accentSubtle, 4.5);
            final overlay = Color.alphaBlend(c.overlay, c.background);
            final fills = [
              c.background,
              c.fillSubtle,
              c.fill,
              c.fillStrong,
              c.fillStronger,
            ];
            final surfaces = [
              c.background,
              c.fillSubtle,
              c.fill,
              c.fillStrong,
              c.raised,
              overlay,
            ];
            final minimum = contrast == 1 ? 7.0 : 4.5;
            for (final surface in fills) {
              pair('text', c.text, surface, 7);
            }
            for (final surface in [c.raised, overlay, c.selected]) {
              pair('text', c.text, surface, minimum);
            }
            for (final surface in surfaces) {
              pair('muted text', c.textMuted, surface, minimum);
            }
            pair(
              'muted text on fillStronger',
              c.textMuted,
              c.fillStronger,
              minimum,
            );
            pair('border', c.border, c.background, 3);
            pair('selected', c.onSelected, c.selected, minimum);
            for (final status in MuiStatus.values) {
              final colors = c.status(status);
              pair('$status solid', colors.onSolid, colors.solid, 4.5);
              pair('$status text', colors.text, c.background, 4.5);
              pair('$status subtle', colors.onSubtle, colors.subtle, 4.5);
            }
          }
        },
      );
    }
  }
}
