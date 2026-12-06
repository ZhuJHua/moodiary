import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_models/moodiary_models.dart';

// sRGB -> linear RGB -> OKLab, with Euclidean deltaE scaled by 100.
(double, double, double) _oklab(Color color) {
  double linear(double c) =>
      c <= .04045 ? c / 12.92 : math.pow((c + .055) / 1.055, 2.4).toDouble();
  final r = linear(color.r), g = linear(color.g), b = linear(color.b);
  final l = math.pow(
    .4122214708 * r + .5363325363 * g + .0514459929 * b,
    1 / 3,
  );
  final m = math.pow(
    .2119034982 * r + .6806995451 * g + .1073969566 * b,
    1 / 3,
  );
  final s = math.pow(
    .0883024619 * r + .2817188376 * g + .6299787005 * b,
    1 / 3,
  );
  return (
    .2104542553 * l + .7936177850 * m - .0040720468 * s,
    1.9779984951 * l - 2.4285922050 * m + .4505937099 * s,
    .0259040371 * l + .7827717662 * m - .8086757660 * s,
  );
}

double _deltaE(Color first, Color second) {
  final (l1, a1, b1) = _oklab(first);
  final (l2, a2, b2) = _oklab(second);
  return 100 *
      math.sqrt(
        math.pow(l1 - l2, 2) + math.pow(a1 - a2, 2) + math.pow(b1 - b2, 2),
      );
}

double _contrast(Color a, Color b) {
  final la = Color(a.toARGB32()).computeLuminance();
  final lb = Color(b.toARGB32()).computeLuminance();
  return (math.max(la, lb) + .05) / (math.min(la, lb) + .05);
}

void main() {
  for (final brightness in Brightness.values) {
    final colors = buildMuiTheme(brightness: brightness).colors;
    for (final palette in MoodPalette.values) {
      test(
        '$palette $brightness glyphs and day labels contrast with every fill',
        () {
          for (final mood in DiaryMood.values) {
            final fill = palette.color(mood, colors);
            expect(
              _contrast(fill, palette.onColor(mood, colors)),
              greaterThanOrEqualTo(3),
              reason: '$mood glyph',
            );
            expect(
              _contrast(fill, palette.textColor(mood, colors)),
              greaterThanOrEqualTo(4.5),
              reason: '$mood day label',
            );
          }
        },
      );
      test('$palette $brightness keeps adjacent moods distinct', () {
        final fills = [
          for (final mood in DiaryMood.values) palette.color(mood, colors),
        ];
        for (var i = 1; i < fills.length; i++) {
          expect(
            _deltaE(fills[i - 1], fills[i]),
            greaterThan(13),
            reason: '${DiaryMood.values[i - 1]} -> ${DiaryMood.values[i]}',
          );
        }
      });
      test('$palette $brightness keeps its colors across accents', () {
        for (final swatch in kAccentSwatches) {
          final seeded = buildMuiTheme(
            brightness: brightness,
            accent: MuiAccent.seeded(swatch),
          ).colors;
          for (final mood in DiaryMood.values) {
            expect(
              palette.color(mood, seeded),
              palette.color(mood, colors),
              reason: '$mood $swatch',
            );
          }
        }
      });
    }
  }
}
