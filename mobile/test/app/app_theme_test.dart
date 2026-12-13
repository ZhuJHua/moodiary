import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart' show MoodPalette;
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mobile/app/di/overrides.dart';
import 'package:moodiary_mobile/app/router/router.dart';
import 'package:moodiary_mobile/app/settings/setting_routes.dart';
import 'package:moodiary_mobile/main.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';

class _Fonts extends Fake implements FontRepository {
  @override
  Future<Font?> getActiveFont() async => null;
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
    testWidgets('resolves persisted theme mode $stored', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = system;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final container = await pumpApp(tester, const Text('page'), mode: stored);
      final settings = container.read(appSettingsControllerProvider);
      expect(settings.themeMode, expected);
      final page = tester.element(find.text('page'));
      final brightness = switch (expected) {
        .light => Brightness.light,
        .dark => Brightness.dark,
        .system => system,
      };
      expect(page.theme.brightness, brightness);
    });
  }

  testWidgets('mode and mood palette changes update the app live', (
    tester,
  ) async {
    final container = await pumpApp(tester, const Text('page'), mode: 1);
    final page = tester.element(find.text('page'));
    container.read(appSettingsControllerProvider.notifier).setThemeMode(.dark);
    await tester.pumpAndSettle();
    expect(page.theme.brightness, Brightness.dark);

    MoodiaryKVs.moodPalette.set(MoodPalette.blueOrange.name);
    await tester.pumpAndSettle();
    expect(MoodPalette.of(page), MoodPalette.blueOrange);
  });

  testWidgets('hapticsEnabled KV updates MHapticsScope on Moodiary', (
    tester,
  ) async {
    await pumpApp(tester, const Text('page'));
    final page = tester.element(find.text('page'));
    expect(MHapticsScope.readEnabled(page), isTrue);

    MoodiaryKVs.hapticsEnabled.set(false);
    await tester.pump();
    expect(MHapticsScope.readEnabled(page), isFalse);

    MoodiaryKVs.hapticsEnabled.set(true);
    await tester.pump();
    expect(MHapticsScope.readEnabled(page), isTrue);
  });
}
