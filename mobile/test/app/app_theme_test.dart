import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart'
    show
        LogicalKeyboardKey,
        MethodChannel,
        PlatformException,
        SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart' show MoodPalette;
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mobile/app/di/overrides.dart';
import 'package:moodiary_mobile/app/router/router.dart';
import 'package:moodiary_mobile/app/settings/presentation/accent_page.dart';
import 'package:moodiary_mobile/app/settings/presentation/widget/accent_sheet.dart';
import 'package:moodiary_mobile/app/settings/presentation/widget/mood_palette_sheet.dart';
import 'package:moodiary_mobile/app/settings/presentation/widget/theme_mode_dialog.dart';
import 'package:moodiary_mobile/app/settings/setting_routes.dart';
import 'package:moodiary_mobile/main.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_theme/moodiary_theme.dart';
import 'package:mui/mui.dart';

class _Fonts extends Fake implements FontRepository {
  @override
  Future<Font?> getActiveFont() async => null;
}

void expectThemeDefaults(BuildContext context) {
  final theme = context.theme;
  expect(IconTheme.of(context).color, theme.colors.text);
  expect(
    DefaultSelectionStyle.of(context).cursorColor,
    theme.colors.accentText,
  );
}

void main() {
  Future<ProviderContainer> pumpApp(
    WidgetTester tester,
    Widget page, {
    int? mode,
    List<Override> overrides = const [],
  }) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    if (mode != null) MoodiaryKVs.themeMode.set(mode);
    final router = GoRouter(
      routes: [
        moodiaryRoute(path: '/', builder: (_, _) => page),
        ...settingRoutes(),
      ],
    );
    addTearDown(router.dispose);
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        ...buildMobilePortOverrides(),
        fontRepositoryProvider.overrideWithValue(_Fonts()),
        appRouterProvider.overrideWithValue(router),
        ...overrides,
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

  for (final mode in [1, 2]) {
    testWidgets(
      'high contrast switches and restores the cached theme for mode $mode',
      (tester) async {
        final container = await pumpApp(tester, const Text('page'), mode: mode);
        final page = tester.element(find.text('page'));
        final normal = page.theme;
        final export = container
            .read(appSettingsControllerProvider)
            .exportTheme(normal.brightness);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(highContrast: true);
        await tester.pumpAndSettle();
        expect(
          page.theme.colors,
          buildMuiTheme(brightness: normal.brightness, contrastLevel: 1).colors,
        );
        expect(page.theme.colors.textMuted, isNot(normal.colors.textMuted));
        expect(
          container
              .read(appSettingsControllerProvider)
              .exportTheme(normal.brightness),
          export,
        );
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures();
        await tester.pumpAndSettle();
        expect(page.theme, normal);
      },
    );
  }

  testWidgets(
    'mode and palette choices update the app using the existing themes',
    (tester) async {
      final container = await pumpApp(tester, const Text('page'), mode: 1);
      final page = tester.element(find.text('page'));
      final initial = container.read(appSettingsControllerProvider);
      final mode = ThemeModeDialog.show(page);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.app.themeModeDark));
      await tester.pumpAndSettle();
      await mode;
      final dark = container.read(appSettingsControllerProvider);
      expect(page.theme.brightness, Brightness.dark);
      expect(dark.darkTheme, same(initial.darkTheme));
      expect(dark.lightTheme, same(initial.lightTheme));
      expect(dark.highContrastDarkTheme, same(initial.highContrastDarkTheme));
      expect(dark.highContrastLightTheme, same(initial.highContrastLightTheme));
      final palette = MoodPaletteSheet.show(page);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.app.moodPaletteBlueOrange));
      await tester.pumpAndSettle();
      await palette;
      expect(MoodPalette.of(page), MoodPalette.blueOrange);
      expect(container.read(appSettingsControllerProvider), same(dark));
    },
  );

  testWidgets(
    'custom accent opens the editor and returns directly to the caller',
    (tester) async {
      await pumpApp(
        tester,
        Builder(
          builder: (context) => MButton(
            label: 'open',
            onPressed: () => AccentSheet.show(context),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final sheet = ModalRoute.of(tester.element(find.byType(AccentSheet)))!;
      await tester.tap(find.text(l10n.app.accentCustomTitle));
      await tester.pumpAndSettle();
      expect(find.byType(AccentPage), findsOneWidget);
      expect(sheet.isActive, isFalse);
      expect(find.byType(AccentSheet, skipOffstage: false), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('open').hitTestable(), findsOneWidget);
      expect(find.byType(AccentPage, skipOffstage: false), findsNothing);
    },
  );

  testWidgets('custom preview uses the selected seed and system contrast', (
    tester,
  ) async {
    await pumpApp(tester, const AccentPage());
    final row = tester.widget<MSwatchRow>(find.byType(MSwatchRow));
    expect(row.swatches, kAccentSwatches);
    final swatches = find.descendant(
      of: find.byType(MSwatchRow),
      matching: find.byType(MInkWell),
    );
    tester.widget<MInkWell>(swatches.first).focusNode!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    final seed = kAccentSwatches.last;
    expect(tester.widget<MSwatchRow>(find.byType(MSwatchRow)).selected, seed);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    for (final high in [false, true, false]) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(highContrast: high);
      await tester.pumpAndSettle();
      final token = find.text('accentText');
      await tester.ensureVisible(token);
      final card = find
          .ancestor(of: token, matching: find.byType(Container))
          .first;
      final decoration =
          tester.widget<Container>(card).decoration as BoxDecoration;
      final expected = resolveColorScheme(
        .light,
        MuiAccent.seeded(seed),
        contrastLevel: high ? 1 : 0,
      );
      expect(decoration.color, expected.accentText);
    }
  });

  testWidgets('resume queries once and only publishes a changed system color', (
    tester,
  ) async {
    const channel = MethodChannel('io.material.plugins/dynamic_color');
    final messenger = tester.binding.defaultBinaryMessenger;
    var argb = 0xff336699;
    var queries = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'getCorePalette');
      queries++;
      return Int64List(5 * 13)..[5] = argb;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final container = await pumpApp(tester, const Text('page'));
    MoodiaryKVs.themeAccentMode.set(1);
    await container.read(appSettingsControllerProvider.notifier).bumpTheme();
    await tester.pumpAndSettle();
    final initial = container.read(appSettingsControllerProvider);
    expect(initial.systemAccentSeed, Color(argb));
    expect(queries, 1);
    Future<void> resume() async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
    }

    await resume();
    expect(queries, 2);
    expect(container.read(appSettingsControllerProvider), same(initial));
    argb = 0xff983256;
    await resume();
    expect(queries, 3);
    final updated = container.read(appSettingsControllerProvider);
    expect(updated.systemAccentSeed, Color(argb));
    expect(
      updated.lightTheme.colors.accent,
      isNot(initial.lightTheme.colors.accent),
    );
    expect(tester.element(find.text('page')).theme, updated.lightTheme);
  });

  testWidgets(
    'a failed system color query keeps the theme and setting on resume',
    (tester) async {
      const channel = MethodChannel('io.material.plugins/dynamic_color');
      final messenger = tester.binding.defaultBinaryMessenger;
      var failed = true;
      int? argb;
      var queries = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getAccentColor') return null;
        expect(call.method, 'getCorePalette');
        queries++;
        if (failed) throw PlatformException(code: 'unavailable');
        final seed = argb;
        return seed == null ? null : (Int64List(5 * 13)..[5] = seed);
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final container = await pumpApp(tester, const AccentSheet(), mode: 1);
      MoodiaryKVs.themeAccentMode.set(AccentMode.system.index);
      await container.read(appSettingsControllerProvider.notifier).bumpTheme();
      await tester.pumpAndSettle();

      final systemOption = find.text(l10n.app.accentSystem);
      AppSettings settings() => container.read(appSettingsControllerProvider);
      void expectSeed(Color? seed) {
        expect(settings().systemAccentSeed, seed);
        final accent = seed == null
            ? const MuiAccent.neutral()
            : MuiAccent.seeded(seed);
        final rendered = tester.element(find.byType(AccentSheet)).theme;
        expect(rendered.colors, resolveColorScheme(.light, accent));
        expect(systemOption, seed == null ? findsNothing : findsOneWidget);
      }

      Future<void> resume() async {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
      }

      expect(queries, 1);
      expectSeed(null);

      failed = false;
      argb = 0xff336699;
      await resume();
      expect(queries, 2);
      expectSeed(const Color(0xff336699));
      final known = settings();

      failed = true;
      await resume();
      expect(queries, 3);
      expect(settings(), same(known));
      expectSeed(const Color(0xff336699));

      failed = false;
      argb = 0xff983256;
      await resume();
      expect(queries, 4);
      expectSeed(const Color(0xff983256));

      argb = null;
      await resume();
      expect(queries, 5);
      expectSeed(null);
    },
  );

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

  testWidgets(
    'overriding themeBuilderProvider injects pointer density across initial, '
    'rebuilt, and high-contrast themes while exportTheme stays touch',
    (tester) async {
      const channel = MethodChannel('io.material.plugins/dynamic_color');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final container = await pumpApp(
        tester,
        const Text('page'),
        mode: 1,
        overrides: [
          themeBuilderProvider.overrideWithValue(
            ThemeBuilder(density: const MuiDensity.pointer()),
          ),
        ],
      );

      void expectPointerSettings(AppSettings settings) {
        expect(settings.lightTheme.density, const MuiDensity.pointer());
        expect(settings.darkTheme.density, const MuiDensity.pointer());
        expect(
          settings.highContrastLightTheme.density,
          const MuiDensity.pointer(),
        );
        expect(
          settings.highContrastDarkTheme.density,
          const MuiDensity.pointer(),
        );
        expect(
          settings.exportTheme(Brightness.light).density,
          const MuiDensity.touch(),
        );
        expect(
          settings.exportTheme(Brightness.dark).density,
          const MuiDensity.touch(),
        );
      }

      // Initial fallback state from AppSettingsController.build().
      expectPointerSettings(container.read(appSettingsControllerProvider));
      expect(
        tester.element(find.text('page')).theme.density,
        const MuiDensity.pointer(),
      );

      // High-contrast variant also carries pointer density.
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(highContrast: true);
      await tester.pumpAndSettle();
      expect(
        tester.element(find.text('page')).theme.density,
        const MuiDensity.pointer(),
      );

      // Rebuilt themes after accent change keep pointer density.
      MoodiaryKVs.themeAccentMode.set(AccentMode.custom.index);
      await container.read(appSettingsControllerProvider.notifier).bumpTheme();
      await tester.pumpAndSettle();
      expectPointerSettings(container.read(appSettingsControllerProvider));
      expect(
        tester.element(find.text('page')).theme.density,
        const MuiDensity.pointer(),
      );
    },
  );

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

    final light = tester.element(root).theme.colors.background;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final intermediate = tester.element(root).theme.colors.background;
    expect(intermediate, isNot(light));
    expect(tester.element(root).theme.brightness, Brightness.light);
    expectSystemBars();
    await tester.pumpAndSettle();
    expect(tester.element(root).theme.brightness, Brightness.dark);
    expect(tester.element(root).theme.colors.background, isNot(intermediate));
    expectSystemBars();
  });
}
