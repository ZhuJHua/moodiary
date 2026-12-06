import 'dart:math' as math;

import 'package:mui/src/themes/color/oklab.dart';

const _black = 0xFF000000;
const _white = 0xFFFFFFFF;
const neutralChroma = .03;

// Cache cylindrical and Cartesian coordinates so distance searches avoid trig.
typedef _Sample = ({OkLab lab, OkLch lch});
_Sample _sample(OkLab color) => (lab: color, lch: color.lch);

_Sample _closest(OkLab seed, List<_Sample> scale) {
  var closest = scale.first;
  var distance = double.infinity;
  for (final sample in scale) {
    final d = seed.deltaE(sample.lab);
    if (d < distance) {
      closest = sample;
      distance = d;
    }
  }
  return closest;
}

typedef AccentScale = ({List<int> steps, int foreground, bool neutral});

/// Radix mixes half the ratio of the two lengths on either side of the
/// projected seed. Squared distances give the same ratio without tangents.
double triangleMix(double toA, double toB, double ab) {
  if (toA == 0 || ab == 0) return 0;
  final diff = toB * toB - toA * toA;
  final denominator = ab * ab + diff;
  if (denominator <= 0) return 0;
  return (.5 * (ab * ab - diff) / denominator).clamp(0, .5);
}

// Radix tapers the background offset with a cubic Bézier curve. Light mode
// starts at white (a virtual step before step one), so its offset is zero.
void _transposeDarkScale(List<OkLch> scale, double backgroundL) {
  final start = scale.first.l;
  final offset = start - backgroundL;
  final ratio = backgroundL / start;
  final controlX = (1 - 3 * math.max(0, ratio - 1)).clamp(0.0, 1.0);
  double weight(double x) {
    if (x == 0 || x == 1) return x;
    var low = 0.0, high = 1.0;
    for (var i = 0; i < 18; i++) {
      final t = (low + high) / 2;
      final bezierX = 3 * (1 - t) * t * controlX + t * t * t;
      if (bezierX < x) {
        low = t;
      } else {
        high = t;
      }
    }
    final t = (low + high) / 2;
    return t * t * t;
  }

  for (var i = 0; i < scale.length; i++) {
    final color = scale[i];
    scale[i] = color.withLightness(
      color.l - offset * weight(1 - i / (scale.length - 1)),
    );
  }
}

int foregroundFor(int solid, OkLch seed) {
  if (contrastRatio(_white, solid) >= 4.5) return _white;
  final ink = OkLch(.25, math.max(.08 * seed.c, .04), seed.h).toArgb();
  if (contrastRatio(ink, solid) >= 4.5) return ink;
  // Black and white always bracket 4.5:1; retain the stronger fallback.
  return contrastRatio(_black, solid) >= contrastRatio(_white, solid)
      ? _black
      : _white;
}

/// How far a solid may darken from the color the user picked to carry a white
/// label. Blue, green, teal, red and orange fit; amber and other light seeds
/// would turn muddy, so they keep their color with a dark label.
const whiteLabelBudget = .12;

/// White labels read as the default on solid fills, unlike the Radix
/// generator, which keeps the seed and accepts white below 4.5:1. Darken only
/// the lightness to the lightest byte color that gives white 4.5:1, within
/// [whiteLabelBudget] of [origin], and only while the solid keeps 3:1 on
/// [background]. Otherwise return [solid] unchanged.
int solidForWhiteLabel(
  int solid, {
  required int origin,
  required int background,
}) {
  bool white(int color) => contrastRatio(_white, color) >= 4.5;
  if (white(solid)) return solid;
  final lch = OkLab.fromArgb(solid).lch;
  final floor = OkLab.fromArgb(origin).lch.l - whiteLabelBudget;
  if (floor >= lch.l) return solid;
  final atFloor = lch.withLightness(floor).toArgb();
  if (!white(atFloor)) return solid;
  final result = _bisectLightness(lch, floor, atFloor, white);
  // Darker only loses contrast against a dark page, so the lightest passing
  // color is the only one worth checking.
  return contrastRatio(result, background) >= 3 ? result : solid;
}

// Unlike Radix, validate contrast after quantization. Keep the last passing
// byte color while bisecting L towards the nearest passing lightness.
int guardContrast(
  int color,
  List<int> surfaces,
  double minimum, {
  required bool dark,
}) {
  bool passes(int ink) =>
      surfaces.every((surface) => contrastRatio(ink, surface) >= minimum);
  if (passes(color)) return color;
  final lch = OkLab.fromArgb(color).lch;
  return _bisectLightness(
    lch,
    dark ? 1.0 : 0.0,
    dark ? _white : _black,
    passes,
  );
}

int _bisectLightness(
  OkLch lch,
  double passed,
  int result,
  bool Function(int) passes,
) {
  var failed = lch.l;
  for (var i = 0; i < 16; i++) {
    final mid = (failed + passed) / 2;
    final candidate = lch.withLightness(mid).toArgb();
    if (passes(candidate)) {
      passed = mid;
      result = candidate;
    } else {
      failed = mid;
    }
  }
  return result;
}

// The fixed signed hover step avoids the discontinuity of the Radix formula.
int _hover(int solid, int foreground, bool dark) {
  final base = OkLab.fromArgb(solid).lch;
  final preferred = dark ? .04 : -.04;
  int shifted(double step) => base.withLightness(base.l + step).toArgb();

  // A step of .04 can round back to black in both directions.
  final reverse = shifted(-preferred) == solid ? -2 * preferred : -preferred;
  // Halving at most once keeps hover visible; a lighter dark-mode hover that
  // would cost a white label its contrast darkens instead.
  for (final direction in [preferred, reverse]) {
    for (var step = direction; step.abs() >= .02 - 1e-9; step /= 2) {
      final color = shifted(step);
      if (color == solid) break;
      if (contrastRatio(color, foreground) >= 4.5) return color;
    }
  }
  return solid;
}

class AccentGenerator {
  AccentGenerator(this.dark, Iterable<Iterable<int>> templates)
    : _samples = [
        for (final template in templates)
          [for (final argb in template) _sample(OkLab.fromArgb(argb))],
      ];
  final bool dark;
  final List<List<_Sample>> _samples;

  List<_Sample> _mixTemplates(OkLab seed) {
    final matches =
        <({List<_Sample> scale, _Sample closest, double distance})>[];
    for (final scale in _samples) {
      final nearest = _closest(seed, scale);
      matches.add((
        scale: scale,
        closest: nearest,
        distance: seed.deltaE(nearest.lab),
      ));
    }
    matches.sort((a, b) => a.distance.compareTo(b.distance));
    final a = matches[0], b = matches[1];
    final weight = triangleMix(
      a.distance,
      b.distance,
      a.closest.lab.deltaE(b.closest.lab),
    );
    if (weight == 0) return a.scale;
    return [
      for (var i = 0; i < 12; i++)
        _sample(a.scale[i].lab.mix(b.scale[i].lab, weight)),
    ];
  }

  AccentScale generate({required int? seed, double contrastLevel = 0}) {
    final grays = grayScale(dark);
    final background = dark ? grays[0] : _white;
    final lab = OkLab.fromArgb(seed ?? _black);
    final source = lab.lch;
    if (seed == null || source.c < neutralChroma) {
      final solid = dark ? _white : _black;
      // Dark neutral ink runs from #1B1B1B to black at high contrast.
      final inkByte = (0x1B * (1 - contrastLevel.clamp(0, 1))).round();
      final neutralForeground = dark ? _black | (inkByte * 0x010101) : _white;
      final steps = [...grays]
        ..[8] = solid
        ..[9] = _hover(solid, neutralForeground, dark);
      return (steps: steps, foreground: neutralForeground, neutral: true);
    }
    final mixed = _mixTemplates(lab);
    final nearest = _closest(lab, mixed);
    final chromaRatio = nearest.lch.c == 0 ? 0.0 : source.c / nearest.lch.c;
    final scale = [
      for (var i = 0; i < 12; i++)
        OkLch(
          mixed[i].lab.l,
          math.min(1.5 * source.c, mixed[i].lch.c * chromaRatio),
          source.h,
        ),
    ];
    if (dark) _transposeDarkScale(scale, OkLab.fromArgb(background).l);
    final steps = [for (final color in scale) color.toArgb()];
    final close = lab.deltaE(OkLab.fromArgb(steps[0])) * 100 < 25;
    final origin = close ? steps[8] : seed | 0xff000000;
    steps[8] = solidForWhiteLabel(
      guardContrast(origin, [background], 3, dark: dark),
      origin: origin,
      background: background,
    );
    final foreground = foregroundFor(steps[8], source);
    steps[9] = _hover(steps[8], foreground, dark);
    final cap = math.max(
      OkLab.fromArgb(steps[7]).lch.c,
      OkLab.fromArgb(steps[8]).lch.c,
    );
    for (final i in [10, 11]) {
      steps[i] = OkLch(
        scale[i].l,
        math.min(cap, scale[i].c),
        source.h,
      ).toArgb();
    }
    // Raised coincides with background in light mode and fill in dark mode.
    steps[10] = guardContrast(
      steps[10],
      [background, grays[2], grays[3], if (dark) grays[4]],
      4.5,
      dark: dark,
    );
    return (steps: steps, foreground: foreground, neutral: false);
  }
}

List<int> grayScale(bool dark) => dark ? _darkGrays : _lightGrays;

/// The Radix `gray` scale: 1-2 backgrounds, 3-5 component fills, 6-8 borders,
/// 9-10 solid fills, 11-12 text.
const _lightGrays = [
  0xFFFCFCFC,
  0xFFF9F9F9,
  0xFFF0F0F0,
  0xFFE8E8E8,
  0xFFE0E0E0,
  0xFFD9D9D9,
  0xFFCECECE,
  0xFFBBBBBB,
  0xFF8D8D8D,
  0xFF838383,
  0xFF646464,
  0xFF202020,
];
const _darkGrays = [
  0xFF111111,
  0xFF191919,
  0xFF222222,
  0xFF2A2A2A,
  0xFF313131,
  0xFF3A3A3A,
  0xFF484848,
  0xFF606060,
  0xFF6E6E6E,
  0xFF7B7B7B,
  0xFFB4B4B4,
  0xFFEEEEEE,
];
