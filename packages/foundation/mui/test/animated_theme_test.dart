import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

const _probe = Text('Probe');

Future<void> _show(WidgetTester tester, MuiThemeData data) => tester.pumpWidget(
  MuiTestApp(
    theme: data,
    themeAnimationStyle: const AnimationStyle(
      duration: Duration(seconds: 1),
      curve: Curves.linear,
    ),
    home: _probe,
  ),
);

void main() {
  testWidgets('themeSwitch sets the default transition duration', (
    tester,
  ) async {
    final light = buildMuiTheme(brightness: .light);
    final dark = buildMuiTheme(
      brightness: .dark,
      motion: const MuiMotion(themeSwitch: Duration(milliseconds: 800)),
    );
    await tester.pumpWidget(MuiTestApp(theme: light, home: _probe));
    await tester.pumpWidget(MuiTestApp(theme: dark, home: _probe));
    await tester.pump(const Duration(milliseconds: 400));
    final context = tester.element(find.byWidget(_probe));
    expect(
      context.theme.colors.primary,
      Color.lerp(light.colors.primary, dark.colors.primary, .5),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(context.theme, dark);
  });

  testWidgets('derived colors follow the same frames as mui colors', (
    tester,
  ) async {
    final light = buildMuiTheme(brightness: .light);
    final dark = buildMuiTheme(brightness: .dark);
    void verify(double fraction) {
      expect(find.byType(AnimatedMuiTheme), findsOneWidget);
      final context = tester.element(find.byWidget(_probe));
      final colors = context.theme.colors;
      expect(
        colors.primary,
        Color.lerp(light.colors.primary, dark.colors.primary, fraction),
      );
      expect(
        colors.surface,
        Color.lerp(light.colors.surface, dark.colors.surface, fraction),
      );
      expect(
        colors.onSurface,
        Color.lerp(light.colors.onSurface, dark.colors.onSurface, fraction),
      );
      expect(IconTheme.of(context).color, colors.onSurface);
      expect(DefaultSelectionStyle.of(context).cursorColor, colors.primary);
    }

    await _show(tester, light);
    verify(0);
    await _show(tester, dark);
    await tester.pump(const Duration(milliseconds: 250));
    verify(.25);
    await tester.pump(const Duration(milliseconds: 500));
    verify(.75);
    await tester.pumpAndSettle();
    verify(1);
  });

  testWidgets('a new target starts from the currently visible color', (
    tester,
  ) async {
    final light = buildMuiTheme(brightness: .light);
    final dark = buildMuiTheme(brightness: .dark);
    final seeded = buildMuiTheme(
      brightness: .light,
      accent: const MuiAccent.seeded(Color(0xff0066ff)),
    );
    Color primary() =>
        tester.element(find.byWidget(_probe)).theme.colors.primary;

    await _show(tester, light);
    await _show(tester, dark);
    await tester.pump(const Duration(milliseconds: 250));
    final visible = primary();
    expect(visible, Color.lerp(light.colors.primary, dark.colors.primary, .25));
    await _show(tester, seeded);
    expect(primary(), visible);
    await tester.pump(const Duration(milliseconds: 500));
    expect(primary(), Color.lerp(visible, seeded.colors.primary, .5));
    await tester.pumpAndSettle();
    expect(primary(), seeded.colors.primary);
  });

  testWidgets(
    'enabling reduced motion finishes the current transition and skips the next',
    (tester) async {
      final light = buildMuiTheme(brightness: .light);
      final dark = buildMuiTheme(brightness: .dark);
      final dispatcher = tester.platformDispatcher;
      addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
      MuiThemeData visible() => tester.element(find.byWidget(_probe)).theme;

      await _show(tester, light);
      await _show(tester, dark);
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        visible().colors.surface,
        Color.lerp(light.colors.surface, dark.colors.surface, .25),
      );
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      await tester.pump();
      expect(visible(), dark);
      await _show(tester, light);
      expect(visible(), light);
      await tester.pump(const Duration(milliseconds: 250));
      expect(visible(), light);
    },
  );
}
