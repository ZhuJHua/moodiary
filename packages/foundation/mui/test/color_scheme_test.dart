import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m3_color_utilities/m3_color_utilities.dart' as mcu;
import 'package:mui/mui.dart';

Map<String, int> _structuralOf(ColorScheme s) => {
  'surface': s.surface.toARGB32(),
  'surfaceBright': s.surfaceBright.toARGB32(),
  'surfaceDim': s.surfaceDim.toARGB32(),
  'surfaceContainerLowest': s.surfaceContainerLowest.toARGB32(),
  'surfaceContainerLow': s.surfaceContainerLow.toARGB32(),
  'surfaceContainer': s.surfaceContainer.toARGB32(),
  'surfaceContainerHigh': s.surfaceContainerHigh.toARGB32(),
  'surfaceContainerHighest': s.surfaceContainerHighest.toARGB32(),
  'onSurface': s.onSurface.toARGB32(),
  'onSurfaceVariant': s.onSurfaceVariant.toARGB32(),
  'outline': s.outline.toARGB32(),
  'outlineVariant': s.outlineVariant.toARGB32(),
  'inverseSurface': s.inverseSurface.toARGB32(),
  'onInverseSurface': s.onInverseSurface.toARGB32(),
};

bool _isGray(Color color) {
  final argb = color.toARGB32();
  final r = (argb >> 16) & 0xFF;
  final g = (argb >> 8) & 0xFF;
  final b = argb & 0xFF;
  return r == g && g == b;
}

void main() {
  test('harmonize uses Blend with the primary and leaves low chroma alone', () {
    const fill = Color(0xFFD4382F);
    for (final brightness in Brightness.values) {
      final neutral = buildMuiTheme(brightness: brightness).colorScheme;
      expect(neutral.harmonize(fill), fill);
      final muted = neutral.copyWith(
        primary: Color(mcu.Hct.from(240, 4, 40).toInt()),
      );
      expect(mcu.Hct.fromInt(muted.primary.toARGB32()).chroma, lessThan(6));
      expect(muted.harmonize(fill), fill);
      for (final seed in [
        0xFF2E59A7,
        0xFF6B7A3A,
        0xFFB33C86,
        0xFF6750A4,
        0xFF00897B,
      ]) {
        final colors = buildMuiTheme(
          brightness: brightness,
          accent: MuiAccent.seeded(Color(seed)),
        ).colorScheme;
        expect(
          colors.harmonize(fill),
          Color(
            mcu.Blend.harmonize(fill.toARGB32(), colors.primary.toARGB32()),
          ),
        );
      }
    }
  });

  group('resolveColorScheme', () {
    for (final brightness in Brightness.values) {
      final neutral = resolveColorScheme(brightness, const MuiAccent.neutral());

      test('$brightness 无彩档除 error 家族外全部是灰', () {
        final chromatic = {
          neutral.error.toARGB32(),
          neutral.onError.toARGB32(),
          neutral.errorContainer.toARGB32(),
          neutral.onErrorContainer.toARGB32(),
        };
        for (final entry in _structuralOf(neutral).entries) {
          expect(
            _isGray(Color(entry.value)),
            isTrue,
            reason: '${entry.key} 不是灰',
          );
        }
        expect(_isGray(neutral.primary), isTrue);
        expect(_isGray(neutral.secondary), isTrue);
        expect(_isGray(neutral.tertiary), isTrue);
        final cursor = buildMuiTheme(brightness: brightness)
            .textSelectionTheme
            .cursorColor!;
        expect(_isGray(cursor), isTrue);
        expect(chromatic.length, greaterThan(1));
      });

      test('$brightness 强调色确实改变了 primary', () {
        final accented = resolveColorScheme(
          brightness,
          const MuiAccent.seeded(Color(0xFF2E59A7)),
        );
        expect(accented.primary.toARGB32(), isNot(neutral.primary.toARGB32()));
        expect(_isGray(accented.primary), isFalse);
      });

      test('$brightness ring 与 selection 有定义且 selection 半透明', () {
        for (final accent in [
          const MuiAccent.neutral(),
          const MuiAccent.seeded(Color(0xFF2E59A7)),
        ]) {
          final t = buildMuiTheme(brightness: brightness, accent: accent);
          expect(t.textSelectionTheme.cursorColor!.a, 1.0, reason: '光标必须不透明');
          expect(
            t.textSelectionTheme.selectionColor!.a,
            lessThan(1.0),
            reason: '选中底色必须半透明',
          );
        }
      });
    }

    group('有彩档（系统与自定义共用）', () {
      const seed = Color(0xFF2E59A7);

      test('按 2025 规范的 tonal spot 解算', () {
        for (final brightness in Brightness.values) {
          final scheme = resolveColorScheme(
            brightness,
            const MuiAccent.seeded(seed),
          );
          final spec = mcu.SchemeTonalSpot(
            sourceColorHct: mcu.Hct.fromInt(seed.toARGB32()),
            isDark: brightness == Brightness.dark,
            specVersion: mcu.SpecVersion.spec2025,
          );
          expect(scheme.primary.toARGB32(), spec.primary);
          expect(scheme.onPrimaryContainer.toARGB32(), spec.onPrimaryContainer);
          expect(scheme.surface.toARGB32(), spec.surface);
          expect(scheme.onSurface.toARGB32(), spec.onSurface);
          expect(scheme.outlineVariant.toARGB32(), spec.outlineVariant);
          expect(scheme.errorContainer.toARGB32(), spec.errorContainer);
        }
      });

      test('结构性角色跟着种子染色，不套用灰阶', () {
        for (final brightness in Brightness.values) {
          final scheme = resolveColorScheme(
            brightness,
            const MuiAccent.seeded(seed),
          );
          expect(
            _structuralOf(scheme),
            isNot(
              _structuralOf(
                resolveColorScheme(brightness, const MuiAccent.neutral()),
              ),
            ),
            reason: '有彩档的表面色不该等于无彩档',
          );
          expect(_isGray(scheme.surface), isFalse, reason: 'surface 应带色相');
          expect(_isGray(scheme.tertiary), isFalse, reason: 'tertiary 应带色相');
          expect(scheme.surfaceTint, scheme.primary, reason: '高程染色应为 primary');
        }
      });
    });

    double ratio(Color a, Color b) => mcu.Contrast.ratioOfTones(
      mcu.Hct.fromInt(a.toARGB32()).tone,
      mcu.Hct.fromInt(b.toARGB32()).tone,
    );

    test('默认（无强调色）就是规范的 Monochrome', () {
      for (final brightness in Brightness.values) {
        for (final contrast in [0.0, 0.5, 1.0]) {
          final ours = resolveColorScheme(
            brightness,
            const MuiAccent.neutral(),
            contrastLevel: contrast,
          );
          final mono = mcu.SchemeMonochrome(
            sourceColorHct: mcu.Hct.fromInt(0xFF000000),
            isDark: brightness == Brightness.dark,
            contrastLevel: contrast,
          );
          final label = '$brightness $contrast';
          expect(ours.primary.toARGB32(), mono.primary, reason: label);
          expect(
            ours.secondaryContainer.toARGB32(),
            mono.secondaryContainer,
            reason: label,
          );
          expect(ours.surface.toARGB32(), mono.surface, reason: label);
          expect(
            ours.surfaceContainerLow.toARGB32(),
            mono.surfaceContainerLow,
            reason: label,
          );
          expect(
            ours.onSurfaceVariant.toARGB32(),
            mono.onSurfaceVariant,
            reason: label,
          );
          expect(ours.outline.toARGB32(), mono.outline, reason: label);
          expect(
            ours.errorContainer.toARGB32(),
            mono.errorContainer,
            reason: label,
          );
        }
      }
    });

    test('风格对应 2025 规范的同名变体', () {
      const seed = Color(0xFF2E59A7);
      final source = mcu.Hct.fromInt(seed.toARGB32());
      final expected = {
        MuiColorStyle.tonalSpot: mcu.SchemeTonalSpot(
          sourceColorHct: source,
          isDark: false,
          specVersion: mcu.SpecVersion.spec2025,
        ),
        MuiColorStyle.neutral: mcu.SchemeNeutral(
          sourceColorHct: source,
          isDark: false,
          specVersion: mcu.SpecVersion.spec2025,
        ),
        MuiColorStyle.vibrant: mcu.SchemeVibrant(
          sourceColorHct: source,
          isDark: false,
          specVersion: mcu.SpecVersion.spec2025,
        ),
        MuiColorStyle.expressive: mcu.SchemeExpressive(
          sourceColorHct: source,
          isDark: false,
          specVersion: mcu.SpecVersion.spec2025,
        ),
      };
      for (final entry in expected.entries) {
        final roles = resolveColorRoles(
          .light,
          MuiAccent.seeded(seed, style: entry.key),
        );
        expect(roles.scheme.primary.toARGB32(), entry.value.primary);
        expect(roles.scheme.tertiary.toARGB32(), entry.value.tertiary);
        expect(roles.dim.primary.toARGB32(), entry.value.primaryDim);
      }
    });

    test('Dim 与基色至少差 5 级明度，并在 surfaceContainerHigh 上可读', () {
      double tone(Color c) => mcu.Hct.fromInt(c.toARGB32()).tone;
      for (final brightness in Brightness.values) {
        for (final accent in [
          const MuiAccent.neutral(),
          for (final style in MuiColorStyle.values)
            MuiAccent.seeded(const Color(0xFFB33C86), style: style),
        ]) {
          final roles = resolveColorRoles(brightness, accent);
          final s = roles.scheme;
          final label = '$brightness ${accent.props}';
          expect(
            (tone(roles.dim.primary) - tone(s.primary)).abs(),
            greaterThanOrEqualTo(4.5),
            reason: label,
          );
          expect(
            ratio(roles.dim.primary, s.surfaceContainerHigh),
            greaterThanOrEqualTo(4.4),
            reason: label,
          );
          expect(
            ratio(s.onPrimary, roles.dim.primary),
            greaterThanOrEqualTo(4.5),
            reason: label,
          );
        }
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
          ratio(high.onSurfaceVariant, high.surface),
          greaterThan(ratio(standard.onSurfaceVariant, standard.surface)),
        );
      }
    });
  });

  group('状态色', () {
    double tone(Color c) => mcu.Hct.fromInt(c.toARGB32()).tone;
    double hue(Color c) => mcu.Hct.fromInt(c.toARGB32()).hue;

    for (final brightness in Brightness.values) {
      for (final accent in [
        const MuiAccent.neutral(),
        const MuiAccent.seeded(Color(0xFF2E59A7)),
        const MuiAccent.seeded(Color(0xFFB33C86)),
      ]) {
        test('$brightness ${accent.seed} 四个角色沿用 error 家族的明度', () {
          final roles = resolveColorRoles(brightness, accent);
          final cs = roles.scheme;
          for (final status in MuiStatus.values) {
            final s = roles.status[status]!;
            expect(tone(s.color), closeTo(tone(cs.error), 0.5));
            expect(tone(s.onColor), closeTo(tone(cs.onError), 0.5));
            expect(tone(s.container), closeTo(tone(cs.errorContainer), 0.5));
            expect(
              tone(s.onContainer),
              closeTo(tone(cs.onErrorContainer), 0.5),
            );
          }
        });
      }

      test('$brightness 有彩档的状态色向强调色协调（Blend 最多转 15°，彩度不同再偏一点）', () {
        final neutral = resolveColorRoles(
          brightness,
          const MuiAccent.neutral(),
        ).status;
        final seeded = resolveColorRoles(
          brightness,
          const MuiAccent.seeded(Color(0xFFB33C86)),
        ).status;
        for (final status in MuiStatus.values) {
          final delta =
              (hue(neutral[status]!.color) - hue(seeded[status]!.color)).abs();
          final wrapped = delta > 180 ? 360 - delta : delta;
          expect(wrapped, inInclusiveRange(0.5, 18), reason: '$status');
        }
      });
    }

    test('主题上的状态色与解算结果一致', () {
      final theme = MuiTheme.viewOf(
        buildMuiTheme(
          brightness: .dark,
          accent: const MuiAccent.seeded(Color(0xFF2E59A7)),
        ),
      );
      final roles = resolveColorRoles(
        .dark,
        const MuiAccent.seeded(Color(0xFF2E59A7)),
      );
      expect(theme.status(.success), roles.status[MuiStatus.success]);
      expect(theme.success, roles.status[MuiStatus.success]!.color);
      expect(theme.warning, roles.status[MuiStatus.warning]!.color);
      expect(theme.info, roles.status[MuiStatus.info]!.color);
    });
  });

  group('值语义', () {
    test('带 Map 字段（wghtAxis）仍然相等', () {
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

    test('MuiTokens 深浅两档都挂上了 —— 否则 ThemeData.lerp 不插值', () {
      final light = buildMuiTheme(brightness: Brightness.light);
      final dark = buildMuiTheme(brightness: Brightness.dark);
      expect(light.extension<MuiTokens>(), isNotNull);
      expect(dark.extension<MuiTokens>(), isNotNull);

      final mid = ThemeData.lerp(light, dark, 0.5);
      expect(mid.extension<MuiTokens>(), isNotNull);
      expect(mid.colorScheme.surface, isNot(light.colorScheme.surface));
      expect(mid.colorScheme.surface, isNot(dark.colorScheme.surface));
    });

    test('第三方自建 ThemeData 取到兜底 token，不抛', () {
      final view = MuiTheme.viewOf(ThemeData(brightness: Brightness.light));
      expect(view.radii.md, const MuiRadii().md);
      expect(view.onMedia, const Color(0xFFFFFFFF));
      expect(view.typography.bodyMedium.onSurface.fontSize, isNotNull);
    });
  });

  group('MuiTypography', () {
    MuiTypography typo({MuiFontConfig font = const MuiFontConfig()}) =>
        MuiTheme.viewOf(buildMuiTheme(brightness: Brightness.light, font: font))
            .typography;

    test('字重与 fontVariations 一致 —— 只改一个在可变字体下会被吃掉', () {
      const font = MuiFontConfig(
        family: 'X',
        wghtAxis: {'Regular': 380, 'Medium': 520, 'Bold': 680},
      );
      final t = typo(font: font);
      expect(t.bodyMedium.onSurface.fontWeight, FontWeight.w400);
      expect(t.bodyMedium.onSurface.fontVariations, [
        const FontVariation('wght', 380),
      ]);
      expect(t.headlineLarge.onSurface.fontWeight, FontWeight.w400);
      expect(t.headlineLarge.emphasized.onSurface.fontVariations, [
        const FontVariation('wght', 680),
      ]);
      expect(t.labelLarge.onSurface.fontVariations, [
        const FontVariation('wght', 520),
      ]);
    });

    test('强调档的 fontWeight 与 fontVariations 一起动', () {
      const font = MuiFontConfig(wghtAxis: {'SemiBold': 610});
      final role = typo(font: font).bodyMedium;
      expect(role.onSurface.fontWeight, FontWeight.w400);
      expect(role.emphasized.onSurface.fontWeight, FontWeight.w600);
      expect(role.emphasized.onSurface.fontVariations, [
        const FontVariation('wght', 610),
      ]);
      expect(role.emphasized.onSurface.fontSize, role.onSurface.fontSize);
      expect(role.emphasized.onSurface.height, role.onSurface.height);
    });

    test('链式取色只换颜色', () {
      final colors = resolveColorScheme(.light, const MuiAccent.neutral());
      final role = typo().titleLarge;
      expect(role.onSurface.color, colors.onSurface);
      expect(role.onSurfaceVariant.color, colors.onSurfaceVariant);
      expect(role.error.color, colors.error);
      expect(
        role.onSurface.copyWith(color: const Color(0xFF123456)).color,
        const Color(0xFF123456),
      );
      expect(role.onSurfaceVariant.fontSize, role.onSurface.fontSize);
      expect(role.onSurfaceVariant.letterSpacing, role.onSurface.letterSpacing);
    });

    test('字体族逐平台与 material 对齐，iOS 按 22px 切光学尺寸', () {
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
            t.byLevel(level).onSurface.fontFamily,
            entry.value,
            reason: '${entry.key} 的 $level 字体族不对',
          );
        }
      }
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final ios = typo();
      for (final level in MuiTypography.levels) {
        final style = ios.byLevel(level).onSurface;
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
        expect(t.byLevel(level).onSurface.fontFamily, 'X', reason: level);
      }
    });

    test('相等只看 (font, colors)', () {
      expect(typo(), typo());
      expect(typo().hashCode, typo().hashCode);
      expect(typo(), isNot(typo(font: const MuiFontConfig(family: 'X'))));
    });
  });
}
