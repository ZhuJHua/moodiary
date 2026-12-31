import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mobile/app/settings/presentation/setting_page.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_reminder/moodiary_reminder.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

class _Fonts extends Fake implements FontRepository {
  @override
  Future<Font?> getActiveFont() async => null;
}

class _Store extends IKVStorage {
  final data = <String, Object>{};
  final writes = <(String, Object)>[];

  @override
  Future<void> init() async {}

  @override
  T? get<T extends Object>(String key) => data[key] as T?;

  @override
  void set<T extends Object>(String key, T value) {
    writes.add((key, value));
    data[key] = value;
    super.set(key, value);
  }
}

void main() {
  late AppLocale previousLocale;
  setUpAll(() {
    previousLocale = AppLocaleController.currentLocale;
    AppLocaleController.setLocale(AppLocale.en);
  });
  tearDownAll(() => AppLocaleController.setLocale(previousLocale));
  late _Store store;

  setUp(() {
    final previousIntl = Intl.defaultLocale;
    final previousSystem = Intl.systemLocale;
    addTearDown(() {
      Intl.defaultLocale = previousIntl;
      Intl.systemLocale = previousSystem;
      KVStore.resetForTesting();
    });
    store = _Store();
    KVStore.installForTesting(store);
  });

  Future<void> showSettings(WidgetTester tester, {double width = 400}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 1600);
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: SettingRoute.path,
      routes: [
        moodiaryRoute(
          path: SettingRoute.path,
          builder: (_, _) => const SettingPage(),
        ),
        moodiaryRoute(
          path: AccentRoute.path,
          builder: (_, _) => const MobileAccentPage(),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          fontRepositoryProvider.overrideWithValue(_Fonts()),
          reminderStateProvider.overrideWith(
            (_) => (
              reminders: [],
              enabled: false,
              tapAction: .openApp,
              notificationsEnabled: false,
              next: null,
              now: DateTime(2026),
            ),
          ),
        ],
        child: ValueListenableBuilder<AppLocale>(
          valueListenable: AppLocaleController.listenable,
          builder: (context, appLocale, _) => Consumer(
            builder: (context, ref, _) {
              final theme = ref.watch(appSettingsControllerProvider);
              return MuiApp.router(
                theme: theme.themeMode == .dark
                    ? theme.darkTheme
                    : theme.lightTheme,
                locale: appLocale.flutterLocale,
                localizationsDelegates: const [GlobalAppLocalizations.delegate],
                supportedLocales: AppLocaleUtils.supportedLocales,
                routerConfig: router,
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openSelect(WidgetTester tester, String title) async {
    final entry = find.text(title);
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
  }

  testWidgets('accent page applies presets live and flips preview brightness', (
    tester,
  ) async {
    store.data[MoodiaryKVs.themeAccent.name] = 'unknown';
    await showSettings(tester);
    expect(find.text(l10n.app.accentGray), findsOneWidget);

    await tester.tap(find.text(l10n.app.accentTitle));
    await tester.pumpAndSettle();
    expect(find.byType(MobileAccentPage), findsOneWidget);

    Finder swatch(String label) => find.descendant(
      of: find.byType(MSwatchGrid),
      matching: find.bySemanticsLabel(label),
    );

    await tester.tap(swatch(l10n.app.accentJade));
    await tester.pumpAndSettle();
    expect(store.writes, [(MoodiaryKVs.themeAccent.name, 'jade')]);
    expect(
      tester.element(find.byType(MobileAccentPage)).theme.colors.accent,
      MuiAccent.jade.swatch,
    );

    await tester.tap(swatch(l10n.app.accentJade));
    await tester.pumpAndSettle();
    expect(store.writes, [(MoodiaryKVs.themeAccent.name, 'jade')]);

    await tester.tap(find.text(l10n.app.accentPreviewDark));
    await tester.pumpAndSettle();
    expect(tester.element(find.byType(MobileAccentPage)).theme.isDark, isFalse);
    expect(find.text(l10n.app.accentPreviewLight), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(l10n.app.accentJade), findsOneWidget);
  });

  testWidgets('mood palette updates directly via select', (tester) async {
    await showSettings(tester);
    await openSelect(tester, l10n.app.moodColors);
    await tester.tap(find.text(l10n.app.moodPaletteBlueOrange).last);
    await tester.pumpAndSettle();
    expect(store.writes, [(MoodiaryKVs.moodPalette.name, 'blueOrange')]);
    expect(find.text(l10n.app.moodPaletteBlueOrange), findsOneWidget);
  });

  testWidgets('theme mode cancels cleanly and applies via select', (
    tester,
  ) async {
    store.data[MoodiaryKVs.themeMode.name] = MThemeMode.system.index;
    await showSettings(tester);

    await openSelect(tester, l10n.app.themeMode);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(store.writes, isEmpty);

    await openSelect(tester, l10n.app.themeMode);
    await tester.tap(find.text(l10n.app.themeModeDark).last);
    await tester.pumpAndSettle();
    expect(store.writes, [(MoodiaryKVs.themeMode.name, MThemeMode.dark.index)]);
    expect(find.text(l10n.app.themeModeDark), findsOneWidget);
  });

  testWidgets('language updates locale and persists via select', (
    tester,
  ) async {
    store.data[MoodiaryKVs.language.name] = 'unknown';
    await showSettings(tester, width: 800);

    await openSelect(tester, l10n.app.language);
    await tester.tap(find.text(l10n.app.languageSimplifiedChinese).last);
    await tester.pumpAndSettle();
    expect(store.writes, [
      (MoodiaryKVs.language.name, Language.chinese.languageCode),
    ]);
    expect(AppLocaleController.currentLocale.languageCode, 'zh');
    expect(Intl.defaultLocale, 'zh');

    await openSelect(tester, l10n.app.language);
    await tester.tap(find.text(l10n.app.languageSystem).last);
    await tester.pumpAndSettle();
    expect(store.writes.last, (
      MoodiaryKVs.language.name,
      Language.system.languageCode,
    ));
    final systemPrimary =
        [
              tester.binding.platformDispatcher.locale.languageCode,
              Intl.systemLocale,
            ]
            .map((s) => s.split(RegExp('[._-]')).first.toLowerCase())
            .firstWhere(
              (s) => s.isNotEmpty && s != 'und' && s != 'c' && s != 'posix',
              orElse: () => 'en',
            );
    final expected = systemPrimary == 'zh' ? 'zh' : 'en';
    expect(AppLocaleController.currentLocale.languageCode, expected);

    AppLocaleController.setLocale(AppLocale.en);
    await tester.pumpAndSettle();
  });
}
