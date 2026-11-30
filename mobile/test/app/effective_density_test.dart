import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mobile/app/di/overrides.dart';
import 'package:moodiary_mobile/app/router/router.dart';
import 'package:moodiary_mobile/app/settings/presentation/setting_page.dart';
import 'package:moodiary_mobile/main.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_theme/moodiary_theme.dart';
import 'package:mui/mui.dart';

void main() {
  test('effective density starts with the platform input mode', () {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    for (final platform in TargetPlatform.values) {
      debugDefaultTargetPlatformOverride = platform;
      final desktop = [
        TargetPlatform.linux,
        TargetPlatform.windows,
        TargetPlatform.macOS,
      ].contains(platform);
      expect(
        ProviderContainer.test().read(effectiveDensityProvider),
        desktop ? const MuiDensity.pointer() : const MuiDensity.touch(),
        reason: platform.name,
      );
    }
  });

  test('a theme prepared before an input change keeps the current density', () {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    MoodiaryKVs.themeAccentMode.set(ThemeAccentMode.system.index);
    final container = ProviderContainer.test();
    final controller = container.read(appSettingsControllerProvider.notifier);
    final prepared = container
        .read(themeBuilderProvider)
        .buildResolvedTheme(
          systemAccentSeed: const Color(0xff227788),
          font: const MuiFontConfig(family: 'Diary font'),
        );
    container
        .read(effectiveDensityProvider.notifier)
        .update(const MuiDensity.pointer());
    controller.initFromBuilt(prepared, themeMode: ThemeMode.dark);
    final settings = container.read(appSettingsControllerProvider);
    expect(settings.themeMode, ThemeMode.dark);
    for (final (before, after) in [
      (prepared.lightTheme, settings.lightTheme),
      (prepared.darkTheme, settings.darkTheme),
    ]) {
      expect(after.colorScheme, before.colorScheme);
      expect(after.extension<MuiTokens>()!.font, prepared.fontConfig);
      expect(after.extension<MuiTokens>()!.density, const MuiDensity.pointer());
    }
  });

  Future<ProviderContainer> pumpApp(WidgetTester tester, Widget page) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    final router = GoRouter(
      routes: [GoRoute(path: '/', builder: (_, _) => page)],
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

  testWidgets(
    'settings picker persists and applies all three density choices',
    (tester) async {
      final container = await pumpApp(tester, const SettingPage());
      Future<void> choose(String label, String value) async {
        final row = find.text(l10n.app.interfaceDensity);
        await tester.ensureVisible(row);
        await tester.pumpAndSettle();
        await tester.tap(row);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(MSheetOptionTile<String>, label));
        await tester.pumpAndSettle();
        expect(MoodiaryKVs.densityPreference.get(), value);
      }

      await choose(l10n.app.densityPointer, 'pointer');
      expect(
        container.read(effectiveDensityProvider),
        const MuiDensity.pointer(),
      );
      await choose(l10n.app.densityTouch, 'touch');
      await tester.tapAt(const Offset(1, 1), kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 350));
      expect(
        container.read(effectiveDensityProvider),
        const MuiDensity.touch(),
      );
      await choose(l10n.app.densityAuto, 'auto');
      await tester.pump(const Duration(milliseconds: 350));
      expect(
        container.read(effectiveDensityProvider),
        const MuiDensity.touch(),
      );
    },
  );

  testWidgets(
    'auto retains mouse density and adaptive state across debounce periods',
    (tester) async {
      final container = await pumpApp(tester, const SizedBox.expand());
      final adaptiveRoot = tester.element(find.byType(MAdaptiveRoot));
      final inputScope = find.descendant(
        of: find.byType(MAdaptiveRoot),
        matching: find.byType(MInputScope),
      );
      final inputState = tester.state(inputScope);
      void expectDensity(MuiDensity density) {
        expect(container.read(effectiveDensityProvider), density);
        final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
        expect(app.theme!.extension<MuiTokens>()!.density, density);
        expect(app.darkTheme!.extension<MuiTokens>()!.density, density);
      }

      expectDensity(const MuiDensity.touch());
      await tester.tapAt(const Offset(1, 1), kind: PointerDeviceKind.mouse);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expectDensity(const MuiDensity.pointer());
      expect(
        tester
            .widget<MaterialApp>(find.byType(MaterialApp))
            .themeAnimationStyle,
        const AnimationStyle(duration: Duration.zero),
      );
      await tester.pump(const Duration(milliseconds: 350));
      expectDensity(const MuiDensity.pointer());
      expect(tester.element(find.byType(MAdaptiveRoot)), same(adaptiveRoot));
      expect(tester.state(inputScope), same(inputState));
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await tester.pump();
      expect(
        tester
            .widget<MaterialApp>(find.byType(MaterialApp))
            .themeAnimationStyle,
        isNull,
      );
    },
  );
}
