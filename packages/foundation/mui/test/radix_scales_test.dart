import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mui/src/themes/color/radix_scales.dart';

void main() {
  test('keeps the official sRGB solids, alpha, surfaces and contrast', () {
    expect(radixBlue.light.solid[8], const Color(0xFF0090FF));
    expect(radixBlue.light.alpha[3], const Color(0x2A009EFF));
    expect(radixBlue.light.surface, const Color(0xCCF1F9FF));
    expect(radixBlue.dark.surface, const Color(0x8011213D));
    expect(radixBlue.contrast, const Color(0xFFFFFFFF));
    expect(radixAmber.contrast, const Color(0xFF21201C));
    expect(radixSky.contrast, const Color(0xFF1C2024));
    expect(radixGray.dark.solid.first, const Color(0xFF111111));
    expect(radixMauve.light.solid.last, const Color(0xFF211F26));
  });

  test('lists the accent and gray presets in order', () {
    expect(
      radixAccents.map((c) => c.name).join(' '),
      'tomato red ruby crimson pink plum purple violet iris indigo blue cyan '
      'teal jade green grass brown orange sky mint lime yellow amber gold bronze gray',
    );
    expect(
      radixGrays.map((c) => c.name).join(' '),
      'gray mauve slate sage olive sand',
    );
  });

  test('every light and dark scale has twelve solid and alpha steps', () {
    for (final color in {...radixAccents, ...radixGrays}) {
      for (final scale in [color.light, color.dark]) {
        expect(scale.solid, hasLength(12), reason: color.name);
        expect(scale.alpha, hasLength(12), reason: color.name);
      }
    }
  });

  test('pairs every accent with its Radix Themes gray', () {
    final groups = {
      radixMauve: 'tomato red ruby crimson pink plum purple violet',
      radixSlate: 'iris indigo blue sky cyan',
      radixSage: 'teal jade mint green',
      radixOlive: 'grass lime',
      radixSand: 'yellow amber orange brown gold bronze',
      radixGray: 'gray',
    };
    final expected = {
      for (final group in groups.entries)
        for (final name in group.value.split(' ')) name: group.key,
    };
    for (final accent in radixAccents) {
      expect(
        matchingGray(accent),
        same(expected[accent.name]),
        reason: accent.name,
      );
    }
  });
}
