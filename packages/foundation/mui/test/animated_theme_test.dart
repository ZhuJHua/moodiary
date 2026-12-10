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
      context.theme.colors.accent,
      Color.lerp(light.colors.accent, dark.colors.accent, .5),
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
        colors.accent,
        Color.lerp(light.colors.accent, dark.colors.accent, fraction),
      );
      expect(
        colors.background,
        Color.lerp(light.colors.background, dark.colors.background, fraction),
      );
      expect(
        colors.text,
        Color.lerp(light.colors.text, dark.colors.text, fraction),
      );
      expect(IconTheme.of(context).color, colors.text);
      expect(DefaultSelectionStyle.of(context).cursorColor, colors.accentText);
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

  for (final brightness in Brightness.values) {
    testWidgets(
      '$brightness accent switch interpolates matching gray and contrast',
      (tester) async {
        final cool = buildMuiTheme(
          brightness: brightness,
          accent: MuiAccent.blue,
        );
        final warm = buildMuiTheme(
          brightness: brightness,
          accent: MuiAccent.amber,
        );
        final high = buildMuiTheme(
          brightness: brightness == Brightness.light
              ? Brightness.dark
              : Brightness.light,
          accent: MuiAccent.amber,
          contrastLevel: 1,
        );
        MuiColors visible() =>
            tester.element(find.byWidget(_probe)).theme.colors;
        expect(cool.colors.fillSubtle, isNot(warm.colors.fillSubtle));
        await _show(tester, cool);
        for (final (from, to) in [(cool, warm), (warm, high)]) {
          await _show(tester, to);
          await tester.pump(const Duration(milliseconds: 500));
          final mid = visible();
          expect(
            mid.fillSubtle,
            Color.lerp(from.colors.fillSubtle, to.colors.fillSubtle, .5),
          );
          expect(
            mid.border,
            Color.lerp(from.colors.border, to.colors.border, .5),
          );
          expect(
            mid.onAccentSoft,
            Color.lerp(from.colors.onAccentSoft, to.colors.onAccentSoft, .5),
          );
          await tester.pumpAndSettle();
          expect(visible(), to.colors);
        }
      },
    );
  }

  testWidgets('a new target starts from the currently visible color', (
    tester,
  ) async {
    final light = buildMuiTheme(brightness: .light);
    final dark = buildMuiTheme(brightness: .dark);
    final blue = buildMuiTheme(brightness: .light, accent: MuiAccent.blue);
    Color accent() => tester.element(find.byWidget(_probe)).theme.colors.accent;

    await _show(tester, light);
    await _show(tester, dark);
    await tester.pump(const Duration(milliseconds: 250));
    final visible = accent();
    expect(visible, Color.lerp(light.colors.accent, dark.colors.accent, .25));
    await _show(tester, blue);
    expect(accent(), visible);
    await tester.pump(const Duration(milliseconds: 500));
    expect(accent(), Color.lerp(visible, blue.colors.accent, .5));
    await tester.pumpAndSettle();
    expect(accent(), blue.colors.accent);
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
        visible().colors.background,
        Color.lerp(light.colors.background, dark.colors.background, .25),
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

  testWidgets('a density-only switch resizes a row on the first frame', (
    tester,
  ) async {
    const touch = MuiDensity.touch();
    const pointer = MuiDensity.pointer();
    final row = find.byType(MListTile);
    for (final (density, tileHeight) in [
      (touch, 56),
      (pointer, 48),
      (touch, 56),
    ]) {
      final data = buildMuiTheme(brightness: .light, density: density);
      await tester.pumpWidget(
        MuiTestApp(
          home: AnimatedMuiTheme(
            data: data,
            duration: const Duration(seconds: 1),
            child: const Column(children: [MListTile(title: 'Row')]),
          ),
        ),
      );
      expect(tester.element(row).theme.tokens.density, density);
      expect(tester.getSize(row).height, tileHeight);
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.getSize(row).height, tileHeight);
    }
  });

  testWidgets('density switch applies mui button geometry on the same frame', (
    tester,
  ) async {
    final touch = buildMuiTheme(brightness: .light);
    final pointer = buildMuiTheme(
      brightness: .light,
      density: const MuiDensity.pointer(),
    );
    Future<void> show(MuiThemeData data) => tester.pumpWidget(
      MuiTestApp(
        theme: data,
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

    await show(touch);
    verify(40);
    await show(pointer);
    verify(32);
    await tester.pump(const Duration(milliseconds: 100));
    verify(32);
  });

  testWidgets('only density-only changes skip theme animation', (tester) async {
    final touch = buildMuiTheme(brightness: .light);
    final pointer = buildMuiTheme(
      brightness: .light,
      density: const MuiDensity.pointer(),
    );
    Future<void> pump(MuiThemeData data) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: AnimatedMuiTheme(data: data, child: const SizedBox()),
      ),
    );
    MuiThemeData current() => tester.element(find.byType(SizedBox)).theme;

    await pump(touch);
    await pump(pointer);
    expect(current(), pointer);

    await pump(touch);
    final otherPlatform = touch.platform == TargetPlatform.macOS
        ? TargetPlatform.iOS
        : TargetPlatform.macOS;
    await pump(pointer.copyWith(platform: otherPlatform));
    expect(current().platform, touch.platform);
    await tester.pumpAndSettle();
    expect(current().platform, otherPlatform);

    await pump(touch);
    await tester.pumpAndSettle();
    final darkPointer = buildMuiTheme(
      brightness: .dark,
      density: const MuiDensity.pointer(),
    );
    await pump(darkPointer);
    expect(current().colors.background, touch.colors.background);
    await tester.pumpAndSettle();
    expect(current().colors.background, darkPointer.colors.background);

    await pump(touch);
    await tester.pumpAndSettle();
    final redPointer = buildMuiTheme(
      brightness: .light,
      density: const MuiDensity.pointer(),
      accent: MuiAccent.red,
    );
    await pump(redPointer);
    expect(current().colors.accent, touch.colors.accent);
    await tester.pumpAndSettle();
    expect(current().colors.accent, redPointer.colors.accent);
  });
}
