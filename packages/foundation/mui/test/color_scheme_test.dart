import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/themes/color/radix_scales.dart';

import 'support/contrast.dart';

void main() {
  group('resolveColorScheme', () {
    for (final brightness in Brightness.values) {
      final dark = brightness == Brightness.dark;
      RadixScale mode(RadixColor scale) => dark ? scale.dark : scale.light;
      test(
        '$brightness pairs structural colors and accent roles for every preset',
        () {
          expect(
            MuiAccent.values.map((a) => a.name),
            radixAccents.map((s) => s.name),
          );
          expect(
            buildMuiTheme(brightness: brightness).colors,
            resolveColorScheme(brightness, MuiAccent.gray),
          );
          for (final accent in MuiAccent.values) {
            final scale = radixAccents[accent.index];
            final g = mode(matchingGray(scale));
            final a = mode(scale);
            final page = dark ? g.solid[0] : MColors.white;
            final panel = dark ? g.solid[1] : MColors.white;
            final monochrome = accent == MuiAccent.gray;
            final high = resolveColorScheme(
              brightness,
              accent,
              contrastLevel: 1,
            );
            expect(accent.swatch, scale.light.solid[8]);
            for (final level in [0.0, 0.5, 1.0]) {
              final highContrast = level >= 0.5;
              final c = resolveColorScheme(
                brightness,
                accent,
                contrastLevel: level,
              );
              Color mix(Color normal, Color high) =>
                  Color.lerp(normal, high, level)!;
              expect(c.brightness, brightness);
              expect(c.background, page);
              expect(c.fillSubtle, g.solid[1]);
              expect(c.fillTint, g.alpha[1]);
              expect(c.fill, g.alpha[2]);
              expect(c.fillHover, g.alpha[3]);
              expect(c.fillPressed, g.alpha[4]);
              expect(c.selected, g.alpha[4]);
              expect(c.onSelected, g.solid[11]);
              expect(c.raised, panel);
              expect(c.overlay, panel.withValues(alpha: .9));
              expect(c.thumb, dark ? g.alpha[2] : page);
              expect(c.divider, mix(g.alpha[5], g.alpha[6]));
              expect(c.border, mix(g.alpha[6], g.alpha[7]));
              expect(c.borderHover, g.alpha[7]);
              expect(c.textMuted, mix(g.solid[10], g.solid[11]));
              expect(
                c.text,
                mix(g.solid[11], dark ? MColors.white : MColors.black),
              );
              expect(c.inverse, g.solid[11]);
              expect(c.onInverse, g.solid[0]);
              expect(c.onMedia, MColors.white);
              expect(c.scrim, MColors.black);
              expect(c.shadow, MColors.black);
              final expectedSolid = monochrome || highContrast
                  ? a.solid[11]
                  : a.solid[8];
              final expectedOnSolid = monochrome || highContrast
                  ? g.solid[0]
                  : scale.contrast;
              final expectedHover = monochrome || highContrast
                  ? high.accentHover
                  : a.solid[9];
              Color expectedPressed(Color fill) =>
                  fill.computeLuminance() < 0.05
                  ? Color.alphaBlend(
                      MColors.white.withValues(alpha: 0.18),
                      fill,
                    )
                  : Color.alphaBlend(
                      MColors.black.withValues(alpha: 0.16),
                      fill,
                    );
              expect(c.accent, expectedSolid);
              expect(c.onAccent, expectedOnSolid);
              expect(c.accentHover, expectedHover);
              expect(c.accentPressed, expectedPressed(expectedSolid));
              expect(c.accentSoftSubtle, a.alpha[1]);
              expect(c.accentSoft, a.alpha[2]);
              expect(c.accentSoftHover, a.alpha[3]);
              expect(c.accentSoftPressed, a.alpha[4]);
              final expectedInk = monochrome
                  ? g.solid[11]
                  : mix(a.alpha[10], a.solid[11]);
              expect(c.onAccentSoft, expectedInk);
              expect(c.accentText, expectedInk);
              expect(c.accentBorder, mix(a.alpha[6], a.alpha[7]));
              expect(c.accentBorderHover, a.alpha[7]);
              expect(c.focus, a.solid[7]);
              expect(c.selection, a.alpha[4]);
              expect(c.chartLow, g.solid[3]);
              expect(c.chartHigh, a.solid[10]);
              expect(c.chartIncoming, mode(radixTeal).solid[8]);
              expect(c.chartOutgoing, mode(radixViolet).solid[8]);
              for (final (status, fixed) in [
                (MuiStatus.danger, radixRed),
                (MuiStatus.success, radixGrass),
                (MuiStatus.warning, radixAmber),
                (MuiStatus.info, radixBlue),
              ]) {
                final palette = mode(fixed);
                final statusSolid = highContrast
                    ? palette.solid[11]
                    : palette.solid[8];
                expect(
                  c.status(status),
                  MuiStatusColors(
                    solid: statusSolid,
                    solidHover: highContrast
                        ? high.status(status).solidHover
                        : palette.solid[9],
                    solidPressed: expectedPressed(statusSolid),
                    onSolid: highContrast ? g.solid[0] : fixed.contrast,
                    subtle: palette.alpha[2],
                    subtleHover: palette.alpha[3],
                    subtlePressed: palette.alpha[4],
                    onSubtle: mix(palette.alpha[10], palette.solid[11]),
                    text: mix(palette.alpha[10], palette.solid[11]),
                    border: mix(palette.alpha[6], palette.alpha[7]),
                  ),
                );
              }
            }
          }
        },
      );

      test('$brightness high contrast solid hover uses the Radix filter', () {
        final c = resolveColorScheme(brightness, .blue, contrastLevel: 1);
        expect(c.accentHover.toARGB32(), dark ? 0xFFD2FFFF : 0xFF1E4277);
        expect(c.danger.solidHover.toARGB32(), dark ? 0xFFFFE8F3 : 0xFF772532);
      });

      test(
        '$brightness monochrome gray accentPressed is clearly distinct from rest and hover',
        () {
          final c = resolveColorScheme(brightness, .gray);
          expect(c.accentPressed, isNot(c.accent));
          expect(c.accentPressed, isNot(c.accentHover));
          expect(c.chipSelectedPressed, c.accentPressed);
          // Rest (#EEEEEE / #202020) -> pressed (#C8C8C8 / #484848): >30 channel steps.
          final delta = (c.accent.r - c.accentPressed.r).abs() * 255;
          expect(delta, greaterThan(30));
        },
      );

      test('$brightness contrast on composited control and panel surfaces', () {
        for (final accent in MuiAccent.values) {
          for (final level in [0.0, 0.5, 1.0]) {
            final c = resolveColorScheme(
              brightness,
              accent,
              contrastLevel: level,
            );
            final highContrast = level >= 0.5 || accent == MuiAccent.gray;
            double ratio(Color foreground, Color surface) {
              final base = Color.alphaBlend(surface, c.background);
              return contrastRatio(
                Color.alphaBlend(foreground, base).toARGB32(),
                base.toARGB32(),
              );
            }

            for (final surface in [
              c.background,
              c.fillSubtle,
              c.fill,
              c.fillHover,
              c.fillPressed,
              c.raised,
              c.overlay,
            ]) {
              expect(
                ratio(c.text, surface),
                greaterThanOrEqualTo(7),
                reason: '$brightness $accent level=$level text on $surface',
              );
            }
            expect(ratio(c.onSelected, c.selected), greaterThanOrEqualTo(7));
            // Radix official step-9 solids use APCA (orange white-on-orange is
            // 2.97 WCAG), while high-contrast and monochrome gray hit AAA (>=7).
            expect(
              ratio(c.onAccent, c.accent),
              greaterThanOrEqualTo(highContrast ? 7 : 2.9),
              reason: '$brightness $accent level=$level onAccent/accent',
            );
            // Radix step-11 on step-3 soft tint (~4.0+ WCAG across all 26
            // light presets); monochrome gray and full high-contrast hit AAA (>=7).
            expect(
              ratio(c.onAccentSoft, c.accentSoft),
              greaterThanOrEqualTo(
                level == 1.0 || accent == MuiAccent.gray ? 7 : 3.9,
              ),
              reason:
                  '$brightness $accent level=$level onAccentSoft/accentSoft',
            );
            expect(
              ratio(c.accentText, c.background),
              greaterThanOrEqualTo(4.5),
              reason: '$brightness $accent level=$level accentText/background',
            );
            for (final status in MuiStatus.values) {
              final s = c.status(status);
              expect(
                ratio(s.onSolid, s.solid),
                greaterThanOrEqualTo(level >= 0.5 ? 7 : 3),
                reason:
                    '$brightness $accent level=$level $status onSolid/solid',
              );
              expect(
                ratio(s.onSubtle, s.subtle),
                greaterThanOrEqualTo(level == 1.0 ? 7 : 4.2),
                reason:
                    '$brightness $accent level=$level $status onSubtle/subtle',
              );
            }
          }

          final c = resolveColorScheme(brightness, accent);
          final high = resolveColorScheme(brightness, accent, contrastLevel: 1);
          double ratio(Color foreground, Color surface) {
            final base = Color.alphaBlend(surface, c.background);
            return contrastRatio(
              Color.alphaBlend(foreground, base).toARGB32(),
              base.toARGB32(),
            );
          }

          expect(
            ratio(high.textMuted, c.background),
            greaterThan(ratio(c.textMuted, c.background)),
          );
          expect(
            ratio(high.border, c.background),
            greaterThan(ratio(c.border, c.background)),
          );
          for (final status in MuiStatus.values) {
            final normal = c.status(status);
            final stronger = high.status(status);
            expect(
              ratio(stronger.onSubtle, stronger.subtle),
              greaterThan(ratio(normal.onSubtle, normal.subtle)),
            );
          }
        }

        final gray = resolveColorScheme(brightness, MuiAccent.gray);
        expect(gray.accentSoft, gray.fill);
        expect(gray.accentText, gray.onAccentSoft);
        expect(gray.accentText, gray.text);
      });
    }
  });

  group('值语义', () {
    test('带 Map 字段（wghtAxis）也相等', () {
      const font = MuiFontConfig(family: 'X', wghtAxis: {'Bold': 650});
      final a = buildMuiTheme(brightness: Brightness.light, font: font);
      final b = buildMuiTheme(brightness: Brightness.light, font: font);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test(
      'Radix interaction tokens support copying, equality and interpolation',
      () {
        final colors = resolveColorScheme(.light, .blue);
        final tinted = colors.copyWith(fillTint: MColors.black);
        expect(tinted.fillTint, MColors.black);
        expect(tinted, isNot(colors));
        expect(tinted.copyWith(), tinted);
        expect(
          MuiColors.lerp(colors, tinted, .5).fillTint,
          Color.lerp(colors.fillTint, MColors.black, .5),
        );
        final other = colors.copyWith(accentSoftSubtle: MColors.black);
        expect(other, isNot(colors));
        expect(other.accentSoftSubtle, MColors.black);
        expect(
          MuiColors.lerp(colors, other, .5).accentSoftSubtle,
          Color.lerp(colors.accentSoftSubtle, MColors.black, .5),
        );
        final danger = colors.danger;
        final solid = danger.copyWith(solidHover: MColors.black);
        final soft = danger.copyWith(subtleHover: MColors.white);
        expect(solid, isNot(danger));
        expect(soft, isNot(danger));
        expect(solid.solidHover, MColors.black);
        expect(soft.subtleHover, MColors.white);
        final pressed = danger.copyWith(subtlePressed: MColors.black);
        expect(pressed, isNot(danger));
        expect(pressed.subtlePressed, MColors.black);
        expect(
          MuiStatusColors.lerp(danger, pressed, .5).subtlePressed,
          Color.lerp(danger.subtlePressed, MColors.black, .5),
        );
        final mix = MuiStatusColors.lerp(solid, soft, .5);
        expect(
          mix.solidHover,
          Color.lerp(MColors.black, danger.solidHover, .5),
        );
        expect(
          mix.subtleHover,
          Color.lerp(danger.subtleHover, MColors.white, .5),
        );
      },
    );

    test('任一 token 变化都会打破相等', () {
      final base = buildMuiTheme(brightness: Brightness.light);
      expect(base, isNot(buildMuiTheme(brightness: Brightness.dark)));
      for (final variant in [
        buildMuiTheme(
          brightness: Brightness.light,
          radii: const MuiRadii(lg: 20),
        ),
        buildMuiTheme(
          brightness: Brightness.light,
          spacing: const MuiSpacing(xs: 5),
        ),
        buildMuiTheme(
          brightness: Brightness.light,
          borders: const MuiBorders(ring: 2),
        ),
        buildMuiTheme(
          brightness: Brightness.light,
          states: const MuiStateTokens(hoverOpacity: 0.2),
        ),
      ]) {
        expect(base, isNot(variant));
      }
    });

    test('theme interpolation blends semantic colors and shadows and switches geometry at halfway', () {
      final light = buildMuiTheme(brightness: .light);
      final dark = buildMuiTheme(
        brightness: .dark,
        density: const MuiDensity.pointer(),
        onMedia: MColors.black,
      );
      expect(MuiThemeData.lerp(light, dark, 0), same(light));
      expect(MuiThemeData.lerp(light, dark, 1), same(dark));
      for (final fraction in [0.25, 0.5, 0.75]) {
        final mid = MuiThemeData.lerp(light, dark, fraction);
        expect(
          mid.brightness,
          fraction < 0.5 ? light.brightness : dark.brightness,
        );
        expect(mid.density, fraction < 0.5 ? light.density : dark.density);
        expect(
          mid.colors.background,
          Color.lerp(light.colors.background, dark.colors.background, fraction),
        );
        expect(
          mid.colors.accentHover,
          Color.lerp(
            light.colors.accentHover,
            dark.colors.accentHover,
            fraction,
          ),
        );
        expect(
          mid.typography.bodyMedium.onMedia.color,
          Color.lerp(light.colors.onMedia, dark.colors.onMedia, fraction),
        );
        expect(
          mid.elevations.high,
          BoxShadow.lerpList(
            light.elevations.high,
            dark.elevations.high,
            fraction,
          ),
        );
        for (final status in MuiStatus.values) {
          expect(
            mid.status(status),
            MuiStatusColors.lerp(
              light.status(status),
              dark.status(status),
              fraction,
            ),
          );
        }
      }
    });
  });

  group('MuiTypography', () {
    MuiTypography typo({MuiFontConfig font = const MuiFontConfig()}) =>
        buildMuiTheme(brightness: Brightness.light, font: font).typography;

    test('字重与 fontVariations 一致 —— 只改一个在可变字体下会被吃掉', () {
      const font = MuiFontConfig(
        family: 'X',
        wghtAxis: {'Regular': 380, 'Medium': 520, 'Bold': 680},
      );
      final t = typo(font: font);
      expect(t.bodyMedium.text.fontWeight, FontWeight.w400);
      expect(t.bodyMedium.text.fontVariations, [
        const FontVariation('wght', 380),
      ]);
      expect(t.headlineLarge.text.fontWeight, FontWeight.w400);
      expect(t.headlineLarge.emphasized.text.fontVariations, [
        const FontVariation('wght', 680),
      ]);
      expect(t.labelLarge.text.fontVariations, [
        const FontVariation('wght', 520),
      ]);
    });

    test('强调档的 fontWeight 与 fontVariations 一起动', () {
      const font = MuiFontConfig(wghtAxis: {'SemiBold': 610});
      final role = typo(font: font).bodyMedium;
      expect(role.text.fontWeight, FontWeight.w400);
      expect(role.emphasized.text.fontWeight, FontWeight.w600);
      expect(role.emphasized.text.fontVariations, [
        const FontVariation('wght', 610),
      ]);
      expect(role.emphasized.text.fontSize, role.text.fontSize);
      expect(role.emphasized.text.height, role.text.height);
    });

    test('链式取色只换颜色', () {
      final colors = resolveColorScheme(.light, MuiAccent.gray);
      final role = typo().titleLarge;
      expect(role.text.color, colors.text);
      expect(role.textMuted.color, colors.textMuted);
      expect(role.dangerText.color, colors.danger.text);
      expect(
        role.text.copyWith(color: const Color(0xFF123456)).color,
        const Color(0xFF123456),
      );
      expect(role.textMuted.fontSize, role.text.fontSize);
      expect(role.textMuted.letterSpacing, role.text.letterSpacing);
    });

    test('字体族按平台选择，iOS 按 22px 切光学尺寸', () {
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      const expected = {
        TargetPlatform.android: 'Roboto',
        TargetPlatform.fuchsia: 'Roboto',
        TargetPlatform.linux: 'Roboto',
        TargetPlatform.windows: 'Segoe UI',
        TargetPlatform.macOS: '.AppleSystemUIFont',
      };
      for (final entry in expected.entries) {
        debugDefaultTargetPlatformOverride = entry.key;
        final t = typo();
        for (final level in MuiTypography.levels) {
          expect(
            t.byLevel(level).text.fontFamily,
            entry.value,
            reason: '${entry.key} 的 $level 字体族不对',
          );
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
          reason: 'iOS 的 $level 光学尺寸选错了',
        );
      }
    });

    test('宿主给了自定义字体就盖掉平台默认', () {
      final t = typo(font: const MuiFontConfig(family: 'X'));
      for (final level in MuiTypography.levels) {
        expect(t.byLevel(level).text.fontFamily, 'X', reason: level);
      }
    });

    test('相等只看 (font, colors)', () {
      expect(typo(), typo());
      expect(typo().hashCode, typo().hashCode);
      expect(typo(), isNot(typo(font: const MuiFontConfig(family: 'X'))));
    });

    test(
      'typography overrides participate in equality, copying and interpolation',
      () {
        final start = buildMuiTheme(brightness: .light);
        final end = buildMuiTheme(brightness: .dark, onMedia: MColors.black);
        MuiTypography override() => MuiTypography(
          colors: end.colors,
          platform: end.platform,
          font: const MuiFontConfig(
            family: 'Diary',
            wghtAxis: {
              'Regular': 350,
              'Medium': 525,
              'SemiBold': 645,
              'Bold': 710,
            },
          ),
        );
        final custom = end.copyWith(typography: override());
        expect(custom.font, override().font);
        expect(custom, isNot(end));
        final equal = end.copyWith(typography: override());
        expect(custom, equal);
        expect(custom.hashCode, equal.hashCode);
        expect(custom.copyWith(), custom);
        final recolored = custom.copyWith(colors: start.colors);
        expect(recolored.typography.bodySmall.text.color, start.colors.text);
        expect(
          recolored.typography.bodySmall.onMedia.color,
          start.colors.onMedia,
        );
        expect(recolored.typography.bodySmall.accentText.fontVariations, [
          const FontVariation('wght', 350),
        ]);
        for (final t in [.25, .5, .75]) {
          final frame = MuiThemeData.lerp(start, custom, t);
          for (final name in MuiTypography.levels) {
            final first = start.typography.byLevel(name);
            final last = custom.typography.byLevel(name);
            final current = frame.typography.byLevel(name);
            expect(
              current.accentText,
              TextStyle.lerp(first.accentText, last.accentText, t),
              reason: '$name $t',
            );
            expect(
              current.emphasized.onMedia,
              TextStyle.lerp(
                first.emphasized.onMedia,
                last.emphasized.onMedia,
                t,
              ),
              reason: '$name emphasized $t',
            );
          }
        }
      },
    );

    for (final brightness in Brightness.values) {
      test('$brightness typography preserves the type scale', () {
        const expected = <String, (double, double, double, FontWeight)>{
          'displayLarge': (57, 1.12, -0.25, .w400),
          'displayMedium': (45, 1.16, 0, .w400),
          'displaySmall': (36, 1.22, 0, .w400),
          'headlineLarge': (32, 1.25, 0, .w400),
          'headlineMedium': (28, 1.29, 0, .w400),
          'headlineSmall': (24, 1.33, 0, .w400),
          'titleLarge': (22, 1.27, 0, .w400),
          'titleMedium': (16, 1.50, 0.15, .w500),
          'titleSmall': (14, 1.43, 0.1, .w500),
          'bodyLarge': (16, 1.50, 0.5, .w400),
          'bodyMedium': (14, 1.43, 0.25, .w400),
          'bodySmall': (12, 1.33, 0.4, .w400),
          'labelLarge': (14, 1.43, 0.1, .w500),
          'labelMedium': (12, 1.33, 0.5, .w500),
          'labelSmall': (11, 1.45, 0.5, .w500),
        };
        final theme = buildMuiTheme(brightness: brightness);
        expect(MuiTypography.levels, expected.keys.toList());
        for (final entry in expected.entries) {
          final style = theme.typography.byLevel(entry.key).text;
          expect(
            (
              style.fontSize,
              style.height,
              style.letterSpacing,
              style.fontWeight,
            ),
            entry.value,
            reason: entry.key,
          );
          expect(style.color, theme.colors.text, reason: entry.key);
          expect(style.fontVariations, [
            FontVariation('wght', entry.value.$4.value.toDouble()),
          ], reason: entry.key);
          expect(style.inherit, isFalse, reason: entry.key);
        }
      });

      test('$brightness 强调档：只加字重，几何一动不动', () {
        final mui = buildMuiTheme(brightness: brightness);
        for (final level in MuiTypography.levels) {
          final typography = mui.typography;
          final base = typography.byLevel(level).text;
          final emphasized = typography.byLevel(level).emphasized.text;
          expect(emphasized.fontSize, base.fontSize, reason: '$level 字号被改了');
          expect(emphasized.height, base.height, reason: '$level 行高被改了');
          expect(
            emphasized.letterSpacing,
            base.letterSpacing,
            reason: '$level 字距被改了',
          );
          final expected = base.fontSize! >= 22
              ? FontWeight.w700
              : FontWeight.w600;
          expect(emphasized.fontWeight, expected, reason: '$level 强调档字重不对');
          expect(emphasized.fontVariations, [
            FontVariation('wght', expected.value.toDouble()),
          ], reason: '$level 强调档的 wght 轴没跟上');
        }
      });
    }

    test('switchThumb and chipSelected tokens resolve explicitly and lerp', () {
      final darkGray = resolveColorScheme(Brightness.dark, MuiAccent.gray);
      final darkBlue = resolveColorScheme(Brightness.dark, MuiAccent.blue);
      final darkBlueHc = resolveColorScheme(
        Brightness.dark,
        MuiAccent.blue,
        contrastLevel: 1,
      );
      final lightAmber = resolveColorScheme(Brightness.light, MuiAccent.amber);

      expect(darkGray.switchThumb, darkGray.onAccent);
      expect(darkBlue.switchThumb, MColors.white);
      expect(darkBlueHc.switchThumb, darkBlueHc.onAccent);
      expect(lightAmber.switchThumb, MColors.white);

      expect(darkGray.chipSelected, darkGray.accent);
      expect(darkGray.onChipSelected, darkGray.onAccent);
      expect(darkBlue.chipSelected, darkBlue.accentSoft);
      expect(darkBlue.onChipSelected, darkBlue.onAccentSoft);

      final mid = MuiColors.lerp(darkGray, darkBlue, 0.5);
      expect(
        mid.switchThumb,
        Color.lerp(darkGray.switchThumb, darkBlue.switchThumb, 0.5),
      );
      expect(
        mid.chipSelected,
        Color.lerp(darkGray.chipSelected, darkBlue.chipSelected, 0.5),
      );
      expect(
        mid.onChipSelected,
        Color.lerp(darkGray.onChipSelected, darkBlue.onChipSelected, 0.5),
      );
    });
  });
}
