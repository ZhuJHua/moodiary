import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/themes/color/radix_scales.dart';
import 'package:mui/src/themes/colors.dart' show lerpPremultiplied;

import 'support/contrast.dart';

double _ratio(MuiColors c, Color fg, Color surface) {
  final base = Color.alphaBlend(surface, c.background);
  return contrastRatio(Color.alphaBlend(fg, base).toARGB32(), base.toARGB32());
}

void main() {
  group('resolveColorScheme', () {
    test(
      'defaults to gray and differentiates monochrome vs colored accents',
      () {
        expect(
          MuiAccent.values.map((a) => a.name),
          radixAccents.map((s) => s.name),
        );
        for (final b in Brightness.values) {
          final gray = resolveColorScheme(b, .gray);
          final blue = resolveColorScheme(b, .blue);
          final blueHc = resolveColorScheme(b, .blue, contrastLevel: 1);
          expect(buildMuiTheme(brightness: b).colors, gray);
          expect((gray.accentSoft, gray.accentText), (gray.fill, gray.text));
          expect(
            (gray.chipSelected, gray.onChipSelected),
            (gray.accent, gray.onAccent),
          );
          expect(
            (blue.chipSelected, blue.onChipSelected),
            (blue.accentSoft, blue.onAccentSoft),
          );
          expect(
            gray.accentPressed,
            isNot(anyOf(gray.accent, gray.accentHover)),
          );
          expect(blue.fillSubtle, isNot(gray.fillSubtle));
          expect(
            (gray.switchThumb, blue.switchThumb, blueHc.switchThumb),
            (
              b == Brightness.dark ? gray.onAccent : MColors.white,
              MColors.white,
              b == Brightness.dark ? blueHc.onAccent : MColors.white,
            ),
          );
          for (final s in MuiStatus.values) {
            expect(blue.status(s), gray.status(s));
          }
        }
      },
    );

    test(
      'meets contrast invariants across all presets, brightnesses, and levels',
      () {
        for (final b in Brightness.values) {
          for (final accent in MuiAccent.values) {
            for (final level in [0.0, 0.5, 1.0]) {
              final c = resolveColorScheme(b, accent, contrastLevel: level);
              final hc = level >= 0.5 || accent == .gray;
              final tile = Color.alphaBlend(c.thumb, c.sunken);
              expect(_ratio(c, c.text, tile), greaterThanOrEqualTo(7));
              expect(
                _ratio(c, c.onSunkenSelected, c.sunkenSelected),
                greaterThanOrEqualTo(hc ? 7 : 4.5),
              );
              for (final (surface, ratio) in [(tile, 1.15), (c.sunken, 1.04)]) {
                expect(
                  _ratio(c, c.sunkenSelected, surface),
                  greaterThanOrEqualTo(ratio),
                  reason: '$b $accent $level',
                );
              }
              for (final bg in [
                c.background,
                c.fillSubtle,
                c.fill,
                c.fillHover,
                c.fillPressed,
                c.raised,
                c.overlay,
              ]) {
                expect(_ratio(c, c.text, bg), greaterThanOrEqualTo(7));
              }
              expect(
                _ratio(c, c.onSelected, c.selected),
                greaterThanOrEqualTo(7),
              );
              expect(
                _ratio(c, c.onAccent, c.accent),
                greaterThanOrEqualTo(hc ? 7 : 2.9),
              );
              expect(
                _ratio(c, c.accent, c.background),
                greaterThanOrEqualTo(2.9),
                reason: '$b $accent',
              );
              expect(
                _ratio(c, c.onAccentSoft, c.accentSoft),
                greaterThanOrEqualTo(level == 1.0 || accent == .gray ? 7 : 3.9),
              );
              expect(
                _ratio(c, c.accentText, c.background),
                greaterThanOrEqualTo(4.5),
              );
              for (final status in MuiStatus.values) {
                final s = c.status(status);
                expect(
                  _ratio(c, s.onSolid, s.solid),
                  greaterThanOrEqualTo(level >= 0.5 ? 7 : 3),
                );
                expect(
                  _ratio(c, s.onSubtle, s.subtle),
                  greaterThanOrEqualTo(level == 1.0 ? 7 : 4.2),
                );
              }
            }
            final lo = resolveColorScheme(b, accent);
            final hi = resolveColorScheme(b, accent, contrastLevel: 1);
            expect(
              _ratio(lo, hi.textMuted, lo.background),
              greaterThan(_ratio(lo, lo.textMuted, lo.background)),
            );
            expect(
              _ratio(lo, hi.border, lo.background),
              greaterThan(_ratio(lo, lo.border, lo.background)),
            );
            for (final surface in [hi.background, hi.raised]) {
              expect(
                _ratio(hi, hi.focus, surface),
                greaterThanOrEqualTo(3),
                reason: '$b $accent',
              );
            }
          }
        }
      },
    );
  });

  group('MuiThemeData value semantics and lerp', () {
    test('equality covers fonts, tokens, and color copyWith', () {
      const font = MuiFontConfig(family: 'X', wghtAxis: {'Bold': 650});
      final a = buildMuiTheme(brightness: .light, font: font);
      final b = buildMuiTheme(brightness: .light, font: font);
      expect(a, b);
      expect(a.hashCode, b.hashCode);

      final base = buildMuiTheme(brightness: .light);
      for (final other in [
        buildMuiTheme(brightness: .dark),
        buildMuiTheme(brightness: .light, radii: const MuiRadii(lg: 20)),
        buildMuiTheme(brightness: .light, spacing: const MuiSpacing(xs: 5)),
        buildMuiTheme(brightness: .light, borders: const MuiBorders(ring: 2)),
        buildMuiTheme(
          brightness: .light,
          states: const MuiStateTokens(hoverOpacity: 0.2),
        ),
      ]) {
        expect(base, isNot(other));
      }

      final c = resolveColorScheme(.light, .blue);
      final tinted = c.copyWith(fillTint: MColors.black);
      expect(tinted, isNot(c));
      expect(tinted.copyWith(), tinted);
      expect(
        MuiColors.lerp(c, tinted, .5).fillTint,
        Color.lerp(c.fillTint, MColors.black, .5),
      );
    });

    test(
      'lerp blends colors and shadows and switches discrete fields at 0.5',
      () {
        final light = buildMuiTheme(brightness: .light);
        final dark = buildMuiTheme(
          brightness: .dark,
          density: const MuiDensity.pointer(),
          onMedia: MColors.black,
        );
        expect(MuiThemeData.lerp(light, dark, 0), same(light));
        expect(MuiThemeData.lerp(light, dark, 1), same(dark));
        for (final t in [0.25, 0.5, 0.75]) {
          final mid = MuiThemeData.lerp(light, dark, t);
          expect(mid.brightness, t < 0.5 ? light.brightness : dark.brightness);
          expect(mid.density, t < 0.5 ? light.density : dark.density);
          expect(
            mid.colors.background,
            Color.lerp(light.colors.background, dark.colors.background, t),
          );
          expect(
            mid.typography.bodyMedium.onMedia.color,
            Color.lerp(light.colors.onMedia, dark.colors.onMedia, t),
          );
          expect(
            mid.elevations.high,
            BoxShadow.lerpList(light.elevations.high, dark.elevations.high, t),
          );
          expect(
            mid.status(.danger),
            MuiStatusColors.lerp(
              light.status(.danger),
              dark.status(.danger),
              t,
            ),
          );
        }
      },
    );

    test('lerpPremultiplied composites monotonically between opaque fillSubtle and translucent fill', () {
      for (final brightness in Brightness.values) {
        final c = resolveColorScheme(brightness, .indigo);
        double compositedLuma(Color fg) =>
            Color.alphaBlend(fg, c.background).computeLuminance();
        final start = compositedLuma(c.fillSubtle);
        final end = compositedLuma(c.fill);
        final mid = compositedLuma(
          lerpPremultiplied(c.fillSubtle, c.fill, 0.5),
        );
        expect(mid, closeTo((start + end) / 2, 0.002));
      }
    });
  });

  group('MuiTypography', () {
    MuiTypography typo([MuiFontConfig font = const MuiFontConfig()]) =>
        buildMuiTheme(brightness: .light, font: font).typography;

    test(
      'syncs fontWeight and wght axis and preserves geometry when emphasized',
      () {
        const font = MuiFontConfig(
          family: 'X',
          wghtAxis: {
            'Regular': 380,
            'Medium': 520,
            'SemiBold': 610,
            'Bold': 680,
          },
        );
        final t = typo(font);
        expect(t.bodyMedium.text.fontVariations, [
          const FontVariation('wght', 380),
        ]);
        expect(t.bodyMedium.emphasized.text.fontWeight, FontWeight.w600);
        expect(t.bodyMedium.emphasized.text.fontVariations, [
          const FontVariation('wght', 610),
        ]);
        expect(t.headlineLarge.emphasized.text.fontVariations, [
          const FontVariation('wght', 680),
        ]);
        expect(t.labelLarge.text.fontVariations, [
          const FontVariation('wght', 520),
        ]);

        final plain = typo();
        for (final level in MuiTypography.levels) {
          final base = plain.byLevel(level).text;
          final emp = plain.byLevel(level).emphasized.text;
          final expected = base.fontSize! >= 22
              ? FontWeight.w700
              : FontWeight.w600;
          expect(base.inherit, isFalse);
          expect(
            (emp.fontSize, emp.height, emp.letterSpacing),
            (base.fontSize, base.height, base.letterSpacing),
          );
          expect(emp.fontWeight, expected);
          expect(emp.fontVariations, [
            FontVariation('wght', expected.value.toDouble()),
          ]);
        }
      },
    );

    test(
      'color accessors replace color only and copyWith recolors typography',
      () {
        final start = buildMuiTheme(brightness: .light);
        final end = buildMuiTheme(brightness: .dark, accent: .blue);
        final role = start.typography.titleLarge;
        expect(role.textMuted.color, start.colors.textMuted);
        expect(role.dangerText.color, start.colors.danger.text);
        expect(role.textMuted.fontSize, role.text.fontSize);

        final custom = end.copyWith(
          typography: MuiTypography(
            colors: end.colors,
            platform: end.platform,
            font: const MuiFontConfig(
              family: 'Diary',
              wghtAxis: {'Regular': 350},
            ),
          ),
        );
        final recolored = custom.copyWith(colors: start.colors);
        expect(recolored.typography.bodySmall.text.color, start.colors.text);
        expect(recolored.typography.bodySmall.accentText.fontVariations, [
          const FontVariation('wght', 350),
        ]);
      },
    );

    test('selects platform font families, iOS optical sizing, and custom overrides', () {
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      for (final (platform, family) in const [
        (TargetPlatform.android, 'Roboto'),
        (TargetPlatform.windows, 'Segoe UI Variable'),
        (TargetPlatform.macOS, '.AppleSystemUIFont'),
      ]) {
        debugDefaultTargetPlatformOverride = platform;
        expect(typo().bodyMedium.text.fontFamily, family);
        if (platform == TargetPlatform.windows) {
          expect(typo().bodyMedium.text.fontFamilyFallback, [
            'Segoe UI',
            'Microsoft YaHei UI',
            'Segoe UI Emoji',
          ]);
        }
      }
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final ios = typo();
      for (final level in MuiTypography.levels) {
        final style = ios.byLevel(level).text;
        expect(
          style.fontFamily,
          style.fontSize! >= 22
              ? 'CupertinoSystemDisplay'
              : 'CupertinoSystemText',
        );
      }
      expect(
        typo(const MuiFontConfig(family: 'Custom')).bodyMedium.text.fontFamily,
        'Custom',
      );
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      final macMono = typo().bodySmall.mono.text;
      expect(macMono.fontFamily, '.AppleSystemUIFontMonospaced');
      expect(macMono.fontFamilyFallback, [
        'Menlo',
        'PingFang SC',
        'Apple Color Emoji',
      ]);
      expect(macMono.letterSpacing, 0);
    });
  });
}
