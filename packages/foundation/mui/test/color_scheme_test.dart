import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/themes/color/contrast.dart';
import 'package:mui/src/themes/color/radix_scales.dart';

Map<String, int> _structuralOf(MuiColors s) => {
  'background': s.background.toARGB32(),
  'thumb': s.thumb.toARGB32(),
  'raised': s.raised.toARGB32(),
  'overlay': s.overlay.toARGB32(),
  'fillSubtle': s.fillSubtle.toARGB32(),
  'fill': s.fill.toARGB32(),
  'fillRaised': s.fillRaised.toARGB32(),
  'fillStrong': s.fillStrong.toARGB32(),
  'fillStronger': s.fillStronger.toARGB32(),
  'text': s.text.toARGB32(),
  'textMuted': s.textMuted.toARGB32(),
  'border': s.border.toARGB32(),
  'divider': s.divider.toARGB32(),
  'inverse': s.inverse.toARGB32(),
  'onInverse': s.onInverse.toARGB32(),
  'selected': s.selected.toARGB32(),
  'onSelected': s.onSelected.toARGB32(),
};

bool _isGray(Color color) {
  final argb = color.toARGB32();
  final r = (argb >> 16) & 0xFF;
  final g = (argb >> 8) & 0xFF;
  final b = argb & 0xFF;
  return r == g && g == b;
}

void main() {
  group('resolveColorScheme', () {
    for (final brightness in Brightness.values) {
      final neutral = resolveColorScheme(brightness, MuiAccent.gray);

      test('$brightness 表面与文字在任何强调色下都是同一套灰阶', () {
        for (final accent in MuiAccent.values) {
          final colors = resolveColorScheme(brightness, accent);
          expect(_structuralOf(colors), _structuralOf(neutral));
        }
        for (final entry in _structuralOf(neutral).entries) {
          expect(
            _isGray(Color(entry.value)),
            isTrue,
            reason: '${entry.key} 不是灰',
          );
        }
        expect(_isGray(neutral.accent), isTrue);
      });

      test('$brightness structural and status text retain contrast', () {
        for (final level in [0.0, 1.0]) {
          final c = resolveColorScheme(
            brightness,
            MuiAccent.gray,
            contrastLevel: level,
          );
          void pair(String name, Color a, Color b, double minimum) {
            expect(
              contrastRatio(a.toARGB32(), b.toARGB32()),
              greaterThanOrEqualTo(minimum),
              reason: '$name, contrast $level',
            );
          }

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
          final minimum = level == 1 ? 7.0 : 4.5;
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
            pair('$status text', colors.text, c.background, 4.5);
            pair('$status subtle', colors.onSubtle, colors.subtle, 4.5);
          }
        }
      });

      test('$brightness uses official accent roles for every preset', () {
        expect(
          MuiAccent.values.map((a) => a.name),
          radixAccents.map((s) => s.name),
        );
        expect(buildMuiTheme(brightness: brightness).colors, neutral);
        for (final accent in MuiAccent.values) {
          final scale = radixAccents[accent.index];
          final steps =
              (brightness == Brightness.light ? scale.light : scale.dark).solid;
          expect(accent.swatch, scale.light.solid[8]);
          for (final level in [0.0, 0.5, 1.0]) {
            final colors = resolveColorScheme(
              brightness,
              accent,
              contrastLevel: level,
            );
            expect(colors.accent, steps[8]);
            expect(colors.onAccent, scale.contrast);
            expect(colors.accentHover, steps[9]);
            expect(colors.accentText, Color.lerp(steps[10], steps[11], level));
            expect(colors.focus, steps[7]);
            expect(colors.accentSubtle, steps[2]);
            expect(colors.onAccentSubtle, steps[11]);
            expect(colors.selection, steps[4]);
          }
        }
      });
    }

    test('contrastLevel 拉开文字与表面的对比', () {
      for (final accent in [MuiAccent.gray, MuiAccent.blue]) {
        final standard = resolveColorScheme(.light, accent);
        final high = resolveColorScheme(.light, accent, contrastLevel: 1);
        expect(
          contrastRatio(high.textMuted.toARGB32(), high.background.toARGB32()),
          greaterThan(
            contrastRatio(
              standard.textMuted.toARGB32(),
              standard.background.toARGB32(),
            ),
          ),
        );
      }
    });
  });

  group('状态色', () {
    for (final brightness in Brightness.values) {
      test('$brightness 状态色与图表使用固定 Radix 色阶', () {
        final neutral = resolveColorScheme(brightness, MuiAccent.gray);
        for (final accent in MuiAccent.values) {
          final colors = resolveColorScheme(brightness, accent);
          expect(colors.chartIncoming, neutral.chartIncoming);
          expect(colors.chartOutgoing, neutral.chartOutgoing);
          for (final status in MuiStatus.values) {
            expect(colors.status(status), neutral.status(status));
          }
        }
        List<Color> steps(RadixColor scale) => brightness == Brightness.light
            ? scale.light.solid
            : scale.dark.solid;
        expect(neutral.chartIncoming, steps(radixTeal)[8]);
        expect(neutral.chartOutgoing, steps(radixViolet)[8]);
        for (final level in [0.0, 0.5, 1.0]) {
          final roles = resolveColorScheme(
            brightness,
            MuiAccent.gray,
            contrastLevel: level,
          );
          for (final (status, scale) in [
            (MuiStatus.danger, radixRed),
            (MuiStatus.success, radixGrass),
            (MuiStatus.warning, radixAmber),
            (MuiStatus.info, radixBlue),
          ]) {
            final palette = roles.status(status);
            final colors = steps(scale);
            final text = Color.lerp(colors[10], colors[11], level)!;
            expect(palette.solid, colors[8]);
            expect(palette.onSolid, scale.contrast);
            expect(palette.subtle, colors[2]);
            expect(palette.text.toARGB32(), text.toARGB32());
            expect(palette.onSubtle, colors[11]);
            expect(palette.border, palette.text);
          }
        }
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
  });
}
