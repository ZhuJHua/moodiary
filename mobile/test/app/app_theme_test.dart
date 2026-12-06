import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mobile/app/di/overrides.dart';
import 'package:moodiary_mobile/app/router/router.dart';
import 'package:moodiary_mobile/main.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';

void expectThemeDefaults(BuildContext context) {
  final theme = context.theme;
  expect(IconTheme.of(context).color, theme.colors.onSurface);
  expect(DefaultSelectionStyle.of(context).cursorColor, theme.colors.primary);
}

void main() {
  Future<ProviderContainer> pumpApp(
    WidgetTester tester,
    Widget page, {
    int? mode,
  }) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    if (mode != null) MoodiaryKVs.themeMode.set(mode);
    final router = GoRouter(
      routes: [moodiaryRoute(path: '/', builder: (_, _) => page)],
    );
    addTearDown(router.dispose);
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        ...buildMobilePortOverrides(),
        appRouterProvider.overrideWithValue(router),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TranslationProvider(child: const Moodiary()),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  for (final (stored, expected, system) in [
    (0, MThemeMode.system, Brightness.dark),
    (1, MThemeMode.light, Brightness.dark),
    (2, MThemeMode.dark, Brightness.light),
    (99, MThemeMode.system, Brightness.light),
  ]) {
    testWidgets('production router resolves persisted theme mode $stored', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = system;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final container = await pumpApp(tester, const Text('page'), mode: stored);
      final settings = container.read(appSettingsControllerProvider);
      expect(settings.themeMode, expected);
      if (stored <= 2) expect(settings.themeMode.index, stored);
      final page = tester.element(find.text('page'));
      final brightness = switch (expected) {
        .light => Brightness.light,
        .dark => Brightness.dark,
        .system => system,
      };
      expect(page.theme.brightness, brightness);
      expectThemeDefaults(page);
    });
  }

  testWidgets(
    'a root alert captures the local dark theme in the production app',
    (tester) async {
      final dark = buildMuiTheme(
        brightness: .dark,
        platform: .windows,
        accent: const MuiAccent.seeded(Color(0xff336699)),
      );
      await pumpApp(
        tester,
        MuiTheme(data: dark, child: const Text('origin')),
        mode: 1,
      );
      final origin = tester.element(find.text('origin'));
      final shown = MAlert.show<void>(
        origin,
        content: const Text('alert'),
        actions: const [MAction(label: 'Close')],
      );
      await tester.pumpAndSettle();
      final alert = tester.element(find.text('alert'));
      expect(alert.theme, dark);
      expectThemeDefaults(alert);
      expect(
        tester.element(find.byType(MToastHost)).theme.brightness,
        Brightness.light,
      );
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      await shown;
    },
  );

  testWidgets('reduced motion applies the new system theme in one frame', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final container = await pumpApp(tester, const Text('page'));
    final page = tester.element(find.text('page'));
    expect(page.theme.brightness, Brightness.light);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pump();
    expect(page.theme, container.read(appSettingsControllerProvider).darkTheme);
    expectThemeDefaults(page);
  });

  testWidgets('a mouse keeps touch density', (tester) async {
    await pumpApp(tester, const SizedBox.expand());
    await tester.tapAt(const Offset(1, 1), kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(seconds: 1));
    final root = tester.element(find.byType(MToastHost));
    expect(root.theme.density, const MuiDensity.touch());
  });

  testWidgets('system bars follow the theme through a brightness change', (
    tester,
  ) async {
    await pumpApp(tester, const SizedBox.expand());
    final root = find.byType(MToastHost);
    void expectSystemBars() {
      final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
        find
            .ancestor(
              of: root,
              matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
            )
            .first,
      );
      expect(
        region.value,
        systemOverlayStyleOf(tester.element(root).theme.brightness),
      );
    }

    final light = tester.element(root).theme.colors.surface;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final intermediate = tester.element(root).theme.colors.surface;
    expect(intermediate, isNot(light));
    expect(tester.element(root).theme.brightness, Brightness.light);
    expectSystemBars();
    await tester.pumpAndSettle();
    expect(tester.element(root).theme.brightness, Brightness.dark);
    expect(tester.element(root).theme.colors.surface, isNot(intermediate));
    expectSystemBars();
  });
}
