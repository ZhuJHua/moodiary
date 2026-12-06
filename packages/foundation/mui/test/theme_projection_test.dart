import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as liquid;
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  test(
    'typography overrides participate in equality, copying and interpolation',
    () {
      final start = buildMuiTheme(brightness: .light);
      final end = buildMuiTheme(brightness: .dark, onMedia: MColors.black);
      MuiTypography override() => MuiTypography(
        colors: end.colors,
        onMedia: end.onMedia,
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
      final recolored = custom.copyWith(
        colors: start.colors,
        tokens: start.tokens,
      );
      expect(
        recolored.typography.bodySmall.onSurface.color,
        start.colors.onSurface,
      );
      expect(recolored.typography.bodySmall.onMedia.color, start.onMedia);
      expect(recolored.typography.bodySmall.primary.fontVariations, [
        const FontVariation('wght', 350),
      ]);
      for (final t in [.25, .5, .75]) {
        final frame = MuiThemeData.lerp(start, custom, t);
        for (final name in MuiTypography.levels) {
          final first = start.typography.byLevel(name);
          final last = custom.typography.byLevel(name);
          final current = frame.typography.byLevel(name);
          expect(
            current.primary,
            TextStyle.lerp(first.primary, last.primary, t),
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
  testWidgets('glass follows the local mui brightness on iOS', (tester) async {
    final probe = GlobalKey();
    await tester.pumpWidget(
      MuiTestApp(
        theme: buildMuiTheme(brightness: .light),
        home: MGlassApp(
          child: MuiTheme(
            data: buildMuiTheme(brightness: .dark),
            child: SizedBox(key: probe),
          ),
        ),
      ),
    );
    final context = probe.currentContext!;
    expect(MediaQuery.platformBrightnessOf(context), Brightness.light);
    expect(liquid.GlassTheme.brightnessOf(context), Brightness.dark);
    await tester.pumpWidget(const SizedBox());
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('density switch applies mui button geometry on the same frame', (
    tester,
  ) async {
    final touch = buildMuiTheme(brightness: .light);
    final pointer = buildMuiTheme(
      brightness: .light,
      density: const MuiDensity.pointer(),
    );
    Future<void> show(MuiThemeData data, AnimationStyle? style) =>
        tester.pumpWidget(
          MuiTestApp(
            theme: data,
            themeAnimationStyle: style,
            home: Center(
              child: MButton(onPressed: () {}, label: 'Action'),
            ),
          ),
        );
    void verify(double height) {
      final ink = find.descendant(
        of: find.byType(MButton),
        matching: find.byType(MInkWell),
      );
      expect(tester.getSize(ink).height, height);
    }

    await show(touch, null);
    verify(40);
    await show(pointer, MuiThemeAnimation.forDensityChange(touch, pointer));
    verify(32);
    await tester.pump(const Duration(milliseconds: 100));
    verify(32);
  });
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
        final style = theme.typography.byLevel(entry.key).onSurface;
        expect(
          (style.fontSize, style.height, style.letterSpacing, style.fontWeight),
          entry.value,
          reason: entry.key,
        );
        expect(style.color, theme.colors.onSurface, reason: entry.key);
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
        final base = typography.byLevel(level).onSurface;
        final emphasized = typography.byLevel(level).emphasized.onSurface;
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

  testWidgets('链式用法：context.theme.typography.titleLarge.onSurfaceVariant', (
    tester,
  ) async {
    final mui = buildMuiTheme(brightness: Brightness.light);
    late TextStyle style;
    late TextStyle emphasized;
    await tester.pumpWidget(
      MuiTestApp(
        theme: mui,
        home: Builder(
          builder: (context) {
            style = context.theme.typography.titleLarge.onSurfaceVariant;
            emphasized = context.theme.typography.bodyMedium.emphasized.primary;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(style.color, mui.colors.onSurfaceVariant);
    expect(style.fontSize, 22);
    expect(style.fontWeight, FontWeight.w400);

    expect(emphasized.color, mui.colors.primary);
    expect(emphasized.fontSize, 14);
    expect(emphasized.fontWeight, FontWeight.w600);
    expect(emphasized.fontVariations, [const FontVariation('wght', 600)]);
  });

  testWidgets('MuiTestApp exposes its mui theme to descendants', (
    tester,
  ) async {
    final mui = buildMuiTheme(brightness: Brightness.light);
    late MuiThemeData seen;
    await tester.pumpWidget(
      MuiTestApp(
        theme: mui,
        home: Builder(
          builder: (context) {
            seen = MuiTheme.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(seen.colors, mui.colors);
    expect(seen.tokens, mui.tokens);
    expect(seen.colors.primary, const Color(0xFF000000));
  });
}
