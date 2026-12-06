import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m3_color_utilities/m3_color_utilities.dart' as mcu;
import 'package:mui/mui.dart';

Map<String, int> _structuralOf(MuiColors s) => {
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
      final neutral = buildMuiTheme(brightness: brightness).colors;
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
        ).colors;
        expect(
          colors.harmonize(fill),
          Color(
            mcu.Blend.harmonize(fill.toARGB32(), colors.primary.toARGB32()),
          ),
        );
      }
    }
  });

  test('all color, dim and status roles retain their previous ARGB values', () {
    const expected = <(Brightness, MuiColorStyle?), String>{
      (Brightness.light, null):
          'ff000000 ffe2e2e2 ff3b3b3b ffffffff ff5e5e5e ff474747 ffffffff ffe2e2e2 '
          'ff5e5e5e ffffffff ffd4d4d4 ff1b1b1b ffc6c6c6 ffababab ff1b1b1b ff3b3b3b '
          'ff3b3b3b ffe2e2e2 ff747474 ffffffff ff5e5e5e ff474747 ffffffff ffe2e2e2 '
          'ffba1a1a ffffffff ffffdad6 ff410002 '
          'fff9f9f9 ff1b1b1b ffdadada fff9f9f9 ffffffff fff3f3f3 ffeeeeee ffe8e8e8 ffe2e2e2 ff474747 '
          'ff777777 ffc6c6c6 ff303030 fff1f1f1 ffc6c6c6 ff000000 ff000000 ff000000 '
          'ff303030 ff4e4e4e ff4e4e4e ffa0000c '
          'ff0053db ffffffff ffdbe1ff ff00174b '
          'ff006d40 ffffffff ff55ffa7 ff002110 '
          'ff825500 ffffffff ffffddb4 ff291800',
      (Brightness.light, .tonalSpot):
          'ff4a5e8b fff9f8ff ffb7ccff ff2e436e ffb7ccff ffa9bef0 ff192f59 ff384c78 '
          'ff585f72 fff9f8ff ffdbe2f9 ff4a5264 ffdbe2f9 ffcdd4eb ff383f51 ff545b6e '
          'ff695780 fffef6ff ffe5ceff ff55436b ffe5ceff ffd7c0f0 ff413057 ff5e4c75 '
          'ffa83836 fffff7f6 fffa746f ff6e0a12 '
          'fffaf9fe ff2f323a ffd8d9e4 fffaf9fe ffffffff fff3f3fa ffededf6 ffe7e7f1 ffe1e2ed ff5c5f68 '
          'ff787a84 ffb0b1bc ff0d0e12 ff9d9ca2 ffb7ccff ff000000 ff000000 ff4a5e8b '
          'ff3e527e ff4c5366 ff5d4b74 ff67040d '
          'ff2159c4 fff9f8ff ff719aff ff00307c '
          'ff006c55 ffe4fff3 ff00b28e ff003d2f '
          'ff904e00 fffff7f4 ffea840c ff542b00',
      (Brightness.light, .neutral):
          'ff5a5e6c fff7f7ff ffdee2f2 ff4d515f ffdee2f2 ffd0d4e4 ff3a3f4c ff575b69 '
          'ff5e5f65 fff9f8ff ffe2e2e9 ff505157 ffe2e2e9 ffd4d4db ff3e3f45 ff5a5b61 '
          'ff5f5c78 fffcf7ff ffd6d0f1 ff494661 ffd6d0f1 ffc8c3e3 ff36334d ff534f6b '
          'ff9f403d fffff7f6 fffe8983 ff752121 '
          'fffcf8f9 ff323235 ffdbd9dd fffcf8f9 ffffffff fff6f3f4 fff0edef ffeae7ea ffe4e2e5 ff5f5f61 '
          'ff7b7a7d ffb3b1b4 ff0e0e0f ff9e9c9d ffeaedfe ff000000 ff000000 ff5a5e6c '
          'ff4e525f ff525359 ff53506b ff4e0309 '
          'ff395bae fff9f8ff ff89a8ff ff0f3a8c '
          'ff006c55 ffe4fff3 ff35bf9b ff004838 '
          'ff904e00 fffff7f4 fff1953f ff623300',
      (Brightness.light, .vibrant):
          'ff0057c0 fff0f2ff ff709fff ff002151 ff709fff ff5690ff ff000000 ff002963 '
          'ff3c53b7 fff2f1ff ffc7cfff ff253da2 ffc7cfff ffb5c0ff ff06278f ff3047ac '
          'ff893b91 ffffeefa fffba1ff ff65186f fffba1ff ffec94f0 ff4a0054 ff702379 '
          'ffb31b25 ffffefee fffb5151 ff570008 '
          'fff7f5ff ff242c51 ffcbd2ff fff7f5ff ffffffff fff0efff ffe5e7ff ffdde1ff ffd6dbff ff525981 '
          'ff6d759e ffa3abd7 ff030a2f ff939bc6 ff508dff ff000000 ff000000 ff0057c0 '
          'ff004ba8 ff2f46ab ff7c2e84 ff9f0519 '
          'ff0054c8 fff0f2ff ff5389ff ff00245e '
          'ff006851 ffc4ffe8 ff00a17f ff002e22 '
          'ff8b4b00 fffff0e6 ffd57600 ff3f1f00',
      (Brightness.light, .expressive):
          'ff345da9 fff9f8ff ffa6c0ff ff003983 ffa6c0ff ff90b2ff ff00255b ff11428d '
          'ff3e6757 ffe5fff2 ffcdfbe6 ff396252 ffcdfbe6 ffbfecd8 ff264f41 ff436c5d '
          'ff006d4c ffe6ffef ff8cfbc9 ff006042 ff8cfbc9 ff7eecbb ff004b33 ff006b4a '
          'ffac3434 fffff7f6 fff56965 ff65000b '
          'fffaf9ff ff203256 ffccdaff fffaf9ff ffffffff fff1f3ff ffe9edff ffe1e8ff ffd8e2ff ff4d5f86 '
          'ff697aa3 ffa0b2dd ff050e20 ff949db5 ff87adff ff000000 ff000000 ff345da9 '
          'ff26519c ff325b4c ff005f42 ff70030f '
          'ff0a58ce fff9f8ff ff6392ff ff002a6d '
          'ff006c55 ffe4fff3 ff00aa87 ff003629 '
          'ff914e00 fffff7f4 ffe17c00 ff4a2500',
      (Brightness.dark, null):
          'ffffffff ff1b1b1b ffd4d4d4 ff000000 ff5e5e5e ff474747 ffffffff ffe2e2e2 '
          'ffc6c6c6 ff1b1b1b ff474747 ffe2e2e2 ffc6c6c6 ffababab ff1b1b1b ff3b3b3b '
          'ffe2e2e2 ff1b1b1b ff919191 ff000000 ff5e5e5e ff474747 ffffffff ffe2e2e2 '
          'ffffb4ab ff690005 ff93000a ffffdad6 '
          'ff131313 ffe2e2e2 ff131313 ff393939 ff0e0e0e ff1b1b1b ff1f1f1f ff2a2a2a ff353535 ffc6c6c6 '
          'ff919191 ff474747 ffe2e2e2 ff303030 ff5e5e5e ff000000 ff000000 ffffffff '
          'ffd4d4d4 ffb0b0b0 ffc6c6c6 ffff9286 '
          'ffb4c5ff ff002a78 ff003ea8 ffdbe1ff '
          'ff00e38b ff00391f ff00522f ff55ffa7 '
          'ffffba54 ff452b00 ff633f00 ffffddb4',
      (Brightness.dark, .tonalSpot):
          'ffb7c6ee ff314060 ff435274 ffdae3ff ffbfcef6 ffb2c1e8 ff233252 ff404e70 '
          'ffbfc6dc ff394052 ff343b4d ffb8bfd5 ffdbe2f9 ffcdd4eb ff383f51 ff545b6e '
          'fff0dfff ff5d4b74 ffe5ceff ff55436b ffe5ceff ffd7c0f0 ff413057 ff5e4c75 '
          'fffa746f ff490006 ff871f21 ffff9993 '
          'ff0d0e12 ffe3e5f0 ff0d0e12 ff292c34 ff000000 ff111318 ff17191f ff1d1f26 ff23262d ffa9abb5 '
          'ff73757f ff454850 fffaf9fe ff545559 ff505f81 ff000000 ff000000 ffb7c6ee '
          'ffa9b8df ffb1b8ce ffe5ceff ffc54d4a '
          'ff719aff ff001d4f ff00419f ff97b3ff '
          'ff00b28e ff00251c ff00513f ff00cda3 '
          'ffea840c ff351900 ff6d3a00 ffff9e43',
      (Brightness.dark, .neutral):
          'ffc2c6d6 ff3b404d ff424754 ffccd0e0 ffdee2f2 ffd0d4e4 ff3a3f4c ff575b69 '
          'ff9d9da4 ff1e2025 ff3a3b41 ffbfbfc5 ffe2e2e9 ffd4d4db ff3e3f45 ff5a5b61 '
          'ffe4dfff ff524f6a ffd6d0f1 ff494661 ffd6d0f1 ffc8c3e3 ff36334d ff534f6b '
          'ffee7d77 ff490106 ff7f2927 ffff9993 '
          'ff0e0e0f ffe7e5e8 ff0e0e0f ff2b2c2f ff000000 ff131314 ff19191b ff1f1f21 ff252628 ffacaaad '
          'ff767578 ff48484a fffcf8f9 ff565556 ff5a5f6c ff000000 ff000000 ffc2c6d6 '
          'ffb4b8c8 ff9d9da4 ffd6d0f1 ffbb5551 '
          'ff799cf2 ff001d50 ff174293 ff97b3ff '
          'ff1fb28f ff00261c ff00513f ff44caa5 '
          'ffe18934 ff351900 ff6d3a00 fffd9f48',
      (Brightness.dark, .vibrant):
          'ff87adff ff002c68 ff709fff ff002151 ff709fff ff5690ff ff000000 ff002963 '
          'ff8197ff ff001662 ff243ca1 ffc6ceff ffc7cfff ffb5c0ff ff06278f ff3047ac '
          'ffffb7ff ff702379 fffba1ff ff65186f fffba1ff ffec94f0 ff4a0054 ff702379 '
          'ffff716c ff490006 ff9f0519 ffffa8a3 '
          'ff030a2f ffe1e4ff ff030a2f ff1a2760 ff000000 ff050f38 ff0a1542 ff101b4c ff152156 ffa1a9d5 '
          'ff6c739d ff3e466c fffbf8ff ff4b537a ff005ac7 ff000000 ff000000 ff87adff '
          'ff006ef1 ff8197ff fffba1ff ffd7383b '
          'ff719bff ff001d4f ff0047ad ffa6beff '
          'ff00b38e ff00251c ff005945 ff00d8ac '
          'ffec8300 ff351900 ff773f00 ffffad65',
      (Brightness.dark, .expressive):
          'ffabc3fe ff233d6f ff2c4678 ffbdd0ff ffabc3fe ff9db6ef ff092859 ff2d4678 '
          'ffb2ccc0 ff2e453c ff132a22 ff90aa9e ffdcf7e9 ffcee9db ff364d43 ff52695f '
          'ffcdffe3 ff006949 ff8cfbc9 ff006042 ff8cfbc9 ff7eecbb ff004b33 ff006b4a '
          'ffff716c ff490006 ff8a1a1e ffff9993 '
          'ff080e1b ffdde5ff ff080e1b ff1e2c49 ff000000 ff0b1323 ff10192c ff151f35 ff19253f ff9fabcb '
          'ff697593 ff3c4863 fffaf9ff ff4f5565 ff465e92 ff000000 ff000000 ffabc3fe '
          'ff9db6ef ffa5bfb2 ff8cfbc9 ffc94947 '
          'ff729bff ff001c50 ff0040a0 ff97b3ff '
          'ff00b38e ff00251c ff00513f ff00cda3 '
          'ffec8300 ff351900 ff6d3a00 ffff9e43',
    };
    for (final entry in expected.entries) {
      final (brightness, style) = entry.key;
      final theme = buildMuiTheme(
        brightness: brightness,
        accent: style == null
            ? const MuiAccent.neutral()
            : MuiAccent.seeded(const Color(0xff2e59a7), style: style),
      );
      final colors = theme.colors;
      final actual = <String, Color>{
        'primary': colors.primary,
        'onPrimary': colors.onPrimary,
        'primaryContainer': colors.primaryContainer,
        'onPrimaryContainer': colors.onPrimaryContainer,
        'primaryFixed': colors.primaryFixed,
        'primaryFixedDim': colors.primaryFixedDim,
        'onPrimaryFixed': colors.onPrimaryFixed,
        'onPrimaryFixedVariant': colors.onPrimaryFixedVariant,
        'secondary': colors.secondary,
        'onSecondary': colors.onSecondary,
        'secondaryContainer': colors.secondaryContainer,
        'onSecondaryContainer': colors.onSecondaryContainer,
        'secondaryFixed': colors.secondaryFixed,
        'secondaryFixedDim': colors.secondaryFixedDim,
        'onSecondaryFixed': colors.onSecondaryFixed,
        'onSecondaryFixedVariant': colors.onSecondaryFixedVariant,
        'tertiary': colors.tertiary,
        'onTertiary': colors.onTertiary,
        'tertiaryContainer': colors.tertiaryContainer,
        'onTertiaryContainer': colors.onTertiaryContainer,
        'tertiaryFixed': colors.tertiaryFixed,
        'tertiaryFixedDim': colors.tertiaryFixedDim,
        'onTertiaryFixed': colors.onTertiaryFixed,
        'onTertiaryFixedVariant': colors.onTertiaryFixedVariant,
        'error': colors.error,
        'onError': colors.onError,
        'errorContainer': colors.errorContainer,
        'onErrorContainer': colors.onErrorContainer,
        'surface': colors.surface,
        'onSurface': colors.onSurface,
        'surfaceDim': colors.surfaceDim,
        'surfaceBright': colors.surfaceBright,
        'surfaceContainerLowest': colors.surfaceContainerLowest,
        'surfaceContainerLow': colors.surfaceContainerLow,
        'surfaceContainer': colors.surfaceContainer,
        'surfaceContainerHigh': colors.surfaceContainerHigh,
        'surfaceContainerHighest': colors.surfaceContainerHighest,
        'onSurfaceVariant': colors.onSurfaceVariant,
        'outline': colors.outline,
        'outlineVariant': colors.outlineVariant,
        'inverseSurface': colors.inverseSurface,
        'onInverseSurface': colors.onInverseSurface,
        'inversePrimary': colors.inversePrimary,
        'shadow': colors.shadow,
        'scrim': colors.scrim,
        'surfaceTint': colors.surfaceTint,
        'dim.primary': theme.dim.primary,
        'dim.secondary': theme.dim.secondary,
        'dim.tertiary': theme.dim.tertiary,
        'dim.error': theme.dim.error,
        for (final status in [
          MuiStatus.info,
          MuiStatus.success,
          MuiStatus.warning,
        ]) ...{
          '$status.color': theme.status(status).color,
          '$status.onColor': theme.status(status).onColor,
          '$status.container': theme.status(status).container,
          '$status.onContainer': theme.status(status).onContainer,
        },
      };
      final frozen = entry.value.split(' ');
      expect(actual.length, frozen.length);
      for (final (index, role) in actual.entries.indexed) {
        expect(
          role.value.toARGB32(),
          int.parse(frozen[index], radix: 16),
          reason: '$brightness $style ${role.key}',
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
      final theme = buildMuiTheme(
        brightness: .dark,
        accent: const MuiAccent.seeded(Color(0xFF2E59A7)),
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
          mid.colors.surface,
          Color.lerp(light.colors.surface, dark.colors.surface, fraction),
        );
        expect(
          mid.dim.primary,
          Color.lerp(light.dim.primary, dark.dim.primary, fraction),
        );
        expect(
          mid.typography.bodyMedium.onMedia.color,
          Color.lerp(light.onMedia, dark.onMedia, fraction),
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
