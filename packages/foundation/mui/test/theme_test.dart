import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as liquid;
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

const _probe = Text('Probe');

Future<void> _showAnimated(WidgetTester tester, MuiThemeData data) =>
    tester.pumpWidget(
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
  group('MuiTheme', () {
    testWidgets('root delegates follow the locale', (tester) async {
      const probe = Text('probe');
      Future<String> copyLabel(String language) async {
        await tester.pumpWidget(
          MuiTestApp(locale: Locale(language), home: probe),
        );
        await tester.pumpAndSettle();
        return WidgetsLocalizations.of(tester.element(find.byWidget(probe)))
            .copyButtonLabel;
      }

      expect(await copyLabel('en'), equalsIgnoringCase('Copy'));
      expect(await copyLabel('zh'), '复制');
      expect(DateFormat.MMMM('zh').format(DateTime(2026, 5)), '五月');
    });

    testWidgets('a subtree without a theme falls back to default light', (
      tester,
    ) async {
      const probe = SizedBox();
      await tester.pumpWidget(probe);
      final theme = tester.element(find.byWidget(probe)).theme;
      expect(theme.brightness, Brightness.light);
      expect(theme.colors, buildMuiTheme(brightness: .light).colors);
    });

    testWidgets('local theme sets icon and selection colors across overlays', (
      tester,
    ) async {
      final navigator = GlobalKey<NavigatorState>();
      const probe = SizedBox(key: ValueKey('local'));
      final dark = buildMuiTheme(brightness: .dark, accent: MuiAccent.teal);
      await tester.pumpWidget(
        MuiTestApp(
          navigatorKey: navigator,
          home: MuiTheme(data: dark, child: probe),
        ),
      );
      final themes = InheritedTheme.capture(
        from: tester.element(find.byWidget(probe)),
        to: navigator.currentContext,
      );
      const overlayProbe = SizedBox(key: ValueKey('overlay'));
      final overlay = OverlayEntry(builder: (_) => themes.wrap(overlayProbe));
      navigator.currentState!.overlay!.insert(overlay);
      await tester.pumpAndSettle();
      for (final widget in [probe, overlayProbe]) {
        final context = tester.element(find.byWidget(widget));
        expect(context.theme, dark);
        expect(IconTheme.of(context).color, dark.colors.text);
        final selection = DefaultSelectionStyle.of(context);
        expect(selection.cursorColor, dark.colors.accentText);
        expect(selection.selectionColor, dark.colors.selection);
      }
      overlay.remove();
      overlay.dispose();
    });

    testWidgets('glass follows the local mui brightness on iOS', (
      tester,
    ) async {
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
  });

  group('AnimatedMuiTheme', () {
    testWidgets('interpolates theme and derived colors over themeSwitch', (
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
      final colors = context.theme.colors;
      expect(
        colors.accent,
        Color.lerp(light.colors.accent, dark.colors.accent, .5),
      );
      expect(
        colors.background,
        Color.lerp(light.colors.background, dark.colors.background, .5),
      );
      expect(IconTheme.of(context).color, colors.text);
      expect(DefaultSelectionStyle.of(context).cursorColor, colors.accentText);

      await tester.pump(const Duration(milliseconds: 400));
      expect(context.theme, dark);
    });

    testWidgets('retargeting starts from the currently visible color', (
      tester,
    ) async {
      final light = buildMuiTheme(brightness: .light);
      final dark = buildMuiTheme(brightness: .dark);
      final blue = buildMuiTheme(brightness: .light, accent: MuiAccent.blue);
      Color accent() =>
          tester.element(find.byWidget(_probe)).theme.colors.accent;

      await _showAnimated(tester, light);
      await _showAnimated(tester, dark);
      await tester.pump(const Duration(milliseconds: 250));
      final visible = accent();
      expect(visible, Color.lerp(light.colors.accent, dark.colors.accent, .25));

      await _showAnimated(tester, blue);
      expect(accent(), visible);
      await tester.pump(const Duration(milliseconds: 500));
      expect(accent(), Color.lerp(visible, blue.colors.accent, .5));
      await tester.pumpAndSettle();
      expect(accent(), blue.colors.accent);
    });

    testWidgets(
      'reduced motion finishes active transition and skips future ones',
      (tester) async {
        final light = buildMuiTheme(brightness: .light);
        final dark = buildMuiTheme(brightness: .dark);
        final dispatcher = tester.platformDispatcher;
        addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
        MuiThemeData visible() => tester.element(find.byWidget(_probe)).theme;

        await _showAnimated(tester, light);
        await _showAnimated(tester, dark);
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          visible().colors.background,
          Color.lerp(light.colors.background, dark.colors.background, .25),
        );

        dispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        await tester.pump();
        expect(visible(), dark);

        await _showAnimated(tester, light);
        expect(visible(), light);
      },
    );

    testWidgets(
      'density-only switch applies immediately while color changes animate',
      (tester) async {
        final touch = buildMuiTheme(brightness: .light);
        final pointer = buildMuiTheme(
          brightness: .light,
          density: const MuiDensity.pointer(),
        );
        final darkPointer = buildMuiTheme(
          brightness: .dark,
          density: const MuiDensity.pointer(),
        );
        Future<void> show(MuiThemeData data) => tester.pumpWidget(
          MuiTestApp(
            theme: data,
            home: const Column(children: [MListTile(title: 'Row')]),
          ),
        );
        final row = find.byType(MListTile);

        await show(touch);
        expect(tester.getSize(row).height, 56);

        // Density-only change snaps on the first frame.
        await show(pointer);
        expect(tester.element(row).theme, pointer);
        expect(tester.getSize(row).height, 48);

        // Changing brightness alongside density still animates.
        await show(darkPointer);
        expect(
          tester.element(row).theme.colors.background,
          pointer.colors.background,
        );
        await tester.pumpAndSettle();
        expect(
          tester.element(row).theme.colors.background,
          darkPointer.colors.background,
        );
      },
    );
  });
}
