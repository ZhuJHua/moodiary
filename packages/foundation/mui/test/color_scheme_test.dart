import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/themes/color/accent_scale.dart';
import 'package:mui/src/themes/color/radix_scales.dart';

Map<String, int> _structuralOf(MuiColors s) => {
  'background': s.background.toARGB32(),
  'thumb': s.thumb.toARGB32(),
  'raised': s.raised.toARGB32(),
  'overlay': s.overlay.toARGB32(),
  'fillSubtle': s.fillSubtle.toARGB32(),
  'fill': s.fill.toARGB32(),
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

double _contrast(Color a, Color b) {
  final first = Color(a.toARGB32()).computeLuminance();
  final second = Color(b.toARGB32()).computeLuminance();
  return first > second
      ? (first + .05) / (second + .05)
      : (second + .05) / (first + .05);
}

void main() {
  group('resolveColorScheme', () {
    for (final brightness in Brightness.values) {
      final neutral = resolveColorScheme(brightness, const MuiAccent.neutral());

      test('$brightness 表面与文字在任何强调色下都是同一套灰阶', () {
        for (final seed in [0xFF2E59A7, 0xFFB33C86]) {
          final seeded = resolveColorScheme(
            brightness,
            MuiAccent.seeded(Color(seed)),
          );
          expect(_structuralOf(seeded), _structuralOf(neutral));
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

      test('$brightness 强调色确实改变了 accent', () {
        final accented = resolveColorScheme(
          brightness,
          const MuiAccent.seeded(Color(0xFF2E59A7)),
        );
        expect(accented.accent.toARGB32(), isNot(neutral.accent.toARGB32()));
        expect(_isGray(accented.accent), isFalse);
      });
    }

    test('灰色种子按黑白灰解算', () {
      for (final brightness in Brightness.values) {
        for (final seed in [0xFF0A0A0A, 0xFF525252, 0xFFA3A3A3]) {
          expect(
            resolveColorScheme(brightness, MuiAccent.seeded(Color(seed))),
            resolveColorScheme(brightness, const MuiAccent.neutral()),
          );
        }
      }
      for (final swatch in kAccentSwatches) {
        expect(MuiAccent.seeded(swatch).isNeutral, isFalse);
      }
    });

    test('黑白灰的主按钮是纯黑底白字', () {
      final s = resolveColorScheme(.light, const MuiAccent.neutral());
      expect(s.accent, MColors.black);
      expect(s.onAccent, MColors.white);
    });

    test('文字在所有表面上可读', () {
      for (final brightness in Brightness.values) {
        for (final accent in [
          const MuiAccent.neutral(),
          const MuiAccent.seeded(Color(0xFF2E59A7)),
        ]) {
          final s = resolveColorScheme(brightness, accent);
          for (final fill in [
            s.background,
            s.fillSubtle,
            s.fill,
            s.fillStrong,
            s.fillStronger,
          ]) {
            expect(_contrast(s.text, fill), greaterThanOrEqualTo(7));
            expect(_contrast(s.textMuted, fill), greaterThanOrEqualTo(4.5));
          }
          expect(_contrast(s.border, s.background), greaterThanOrEqualTo(3));
          expect(
            _contrast(s.onSelected, s.selected),
            greaterThanOrEqualTo(4.5),
          );
        }
      }
    });

    test('悬停沿用主按钮前景，并保持文字对比度', () {
      for (final brightness in Brightness.values) {
        final colors = resolveColorScheme(
          brightness,
          const MuiAccent.seeded(Color(0xFFB33C86)),
        );
        expect(colors.accentHover, isNot(colors.accent));
        expect(
          _contrast(colors.onAccent, colors.accentHover),
          greaterThanOrEqualTo(4.5),
        );
      }
    });

    test('contrastLevel 拉开文字与表面的对比', () {
      for (final accent in [
        const MuiAccent.neutral(),
        const MuiAccent.seeded(Color(0xFF2E59A7)),
      ]) {
        final standard = resolveColorScheme(.light, accent);
        final high = resolveColorScheme(.light, accent, contrastLevel: 1);
        expect(
          _contrast(high.textMuted, high.background),
          greaterThan(_contrast(standard.textMuted, standard.background)),
        );
      }
    });
  });

  group('状态色', () {
    for (final brightness in Brightness.values) {
      test('$brightness 状态色与图表使用固定 Radix 色阶', () {
        final neutral = resolveColorScheme(
          brightness,
          const MuiAccent.neutral(),
        );
        for (final seed in [0xFF2E59A7, 0xFFB33C86]) {
          final seeded = resolveColorScheme(
            brightness,
            MuiAccent.seeded(Color(seed)),
          );
          expect(seeded.chartIncoming, neutral.chartIncoming);
          expect(seeded.chartOutgoing, neutral.chartOutgoing);
          for (final status in MuiStatus.values) {
            expect(seeded.status(status), neutral.status(status));
          }
        }
        List<Color> steps(RadixScale scale) =>
            brightness == Brightness.light ? scale.light : scale.dark;
        expect(neutral.chartIncoming, steps(radixTeal)[8]);
        expect(neutral.chartOutgoing, steps(radixViolet)[8]);
        for (final level in [0.0, 0.5, 1.0]) {
          final roles = resolveColorScheme(
            brightness,
            const MuiAccent.neutral(),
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
            expect(
              palette.solid.toARGB32(),
              solidForWhiteLabel(
                colors[8].toARGB32(),
                origin: colors[8].toARGB32(),
                background: roles.background.toARGB32(),
              ),
            );
            expect(
              palette.onSolid,
              status == MuiStatus.warning
                  ? isNot(MColors.white)
                  : MColors.white,
            );
            expect(palette.subtle, colors[2]);
            expect(palette.text.toARGB32(), text.toARGB32());
            expect(palette.onSubtle, colors[11]);
            expect(palette.border, palette.text);
            expect(
              _contrast(palette.onSolid, palette.solid),
              greaterThanOrEqualTo(4.5),
            );
            expect(
              _contrast(palette.text, roles.background),
              greaterThanOrEqualTo(4.5),
            );
          }
        }
      });
    }

    test('主题上的状态色与解算结果一致', () {
      final theme = buildMuiTheme(
        brightness: .dark,
        accent: const MuiAccent.seeded(Color(0xFF2E59A7)),
      );
      final roles = resolveColorScheme(
        .dark,
        const MuiAccent.seeded(Color(0xFF2E59A7)),
      );
      for (final status in MuiStatus.values) {
        expect(theme.status(status), roles.status(status));
      }
      expect(theme.danger, roles.danger.text);
      expect(theme.success, roles.success.text);
      expect(theme.warning, roles.warning.text);
      expect(theme.info, roles.info.text);
    });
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
      final colors = resolveColorScheme(.light, const MuiAccent.neutral());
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
      debugDefaultTargetPlatformOverride = null;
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
  });
}
