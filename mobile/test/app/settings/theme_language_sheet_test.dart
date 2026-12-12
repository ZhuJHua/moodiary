import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mobile/app/settings/presentation/accent_page.dart';
import 'package:moodiary_mobile/app/settings/presentation/setting_page.dart';
import 'package:moodiary_mobile/app/settings/setting_routes.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_reminder/moodiary_reminder.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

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

class _Observer extends NavigatorObserver {
  final pushed = <Route<dynamic>>[];
  final popped = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      pushed.add(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      popped.add(route);
}

void main() {
  late AppLocale previousLocale;
  setUpAll(() async {
    previousLocale = LocaleSettings.currentLocale;
    setupPluralResolvers();
    await LocaleSettings.setLocale(AppLocale.en);
  });
  tearDownAll(() => LocaleSettings.setLocale(previousLocale));
  late _Store store;
  late _Observer observer;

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
    observer = _Observer();
  });

  Future<void> showSettings(WidgetTester tester, double width) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 1600);
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: SettingRoute.path,
      observers: [observer],
      routes: [
        moodiaryRoute(
          path: SettingRoute.path,
          builder: (_, _) => const SettingPage(),
        ),
        moodiaryRoute(
          path: AccentRoute.path,
          builder: (_, _) => const AccentPage(),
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
        child: TranslationProvider(
          child: Consumer(
            builder: (context, ref, _) {
              final theme = ref.watch(appSettingsControllerProvider);
              return MuiApp.router(
                theme: theme.themeMode == .dark
                    ? theme.darkTheme
                    : theme.lightTheme,
                locale: TranslationProvider.of(context).flutterLocale,
                routerConfig: router,
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<Route<dynamic>> openSelect(WidgetTester tester, String title) async {
    final entry = find.text(title);
    await tester.ensureVisible(entry);
    final count = observer.pushed.length;
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(observer.pushed, hasLength(count + 1));
    return observer.pushed.last;
  }

  testWidgets(
    'accent page opens from settings, applies presets live, flips preview brightness, and updates swatch dot',
    (tester) async {
      store.data[MoodiaryKVs.themeAccent.name] = 'unknown';
      await showSettings(tester, 400);
      expect(find.text(l10n.app.accentGray), findsOneWidget);

      final accentRow = find.ancestor(
        of: find.text(l10n.app.accentTitle),
        matching: find.byType(MListTile),
      );
      Container findSwatchDot() => tester.widget<Container>(
        find.descendant(
          of: accentRow,
          matching: find.byWidgetPredicate(
            (w) =>
                w is Container &&
                w.decoration is BoxDecoration &&
                (w.decoration! as BoxDecoration).shape == BoxShape.circle,
          ),
        ),
      );
      expect(
        (findSwatchDot().decoration! as BoxDecoration).color,
        tester.element(find.byType(SettingPage)).theme.colors.accent,
      );

      await tester.tap(find.text(l10n.app.accentTitle));
      await tester.pumpAndSettle();
      expect(find.byType(AccentPage), findsOneWidget);

      final grid = tester.widget<MSwatchGrid>(find.byType(MSwatchGrid));
      final orderedSwatches = [
        MuiAccent.gray.swatch,
        for (final accent in MuiAccent.values)
          if (accent != MuiAccent.gray) accent.swatch,
      ];
      expect(grid.swatches, orderedSwatches);
      expect(grid.selected, MuiAccent.gray.swatch);

      // First row fills the full horizontal width flush from left to right edge.
      final gridRect = tester.getRect(find.byType(MSwatchGrid));
      final tiles = find.descendant(
        of: find.byType(MSwatchGrid),
        matching: find.byType(MInkWell),
      );
      final firstTile = tester.getRect(tiles.first);
      final rowEnd = tester
          .widgetList<MInkWell>(tiles)
          .indexed
          .map((e) => tester.getRect(tiles.at(e.$1)))
          .where((r) => (r.top - firstTile.top).abs() < 1)
          .map((r) => r.right)
          .reduce((a, b) => a > b ? a : b);
      expect(firstTile.left, closeTo(gridRect.left, 0.5));
      expect(rowEnd, closeTo(gridRect.right, 0.5));

      // Tapping a swatch applies immediately on AccentPage.
      await tester.tap(
        find.descendant(
          of: find.byType(MSwatchGrid),
          matching: find.bySemanticsLabel(l10n.app.accentJade),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AccentPage), findsOneWidget);
      expect(store.writes, [(MoodiaryKVs.themeAccent.name, 'jade')]);
      expect(
        tester.element(find.byType(AccentPage)).theme.colors.accent,
        MuiAccent.jade.swatch,
      );

      // Tapping the same swatch again does not duplicate KV writes.
      await tester.tap(
        find.descendant(
          of: find.byType(MSwatchGrid),
          matching: find.bySemanticsLabel(l10n.app.accentJade),
        ),
      );
      await tester.pumpAndSettle();
      expect(store.writes, [(MoodiaryKVs.themeAccent.name, 'jade')]);

      // Preview brightness toggle flips only the local preview card, not the page.
      expect(tester.element(find.byType(AccentPage)).theme.isDark, isFalse);
      await tester.tap(find.text(l10n.app.accentPreviewDark));
      await tester.pumpAndSettle();
      expect(tester.element(find.byType(AccentPage)).theme.isDark, isFalse);
      expect(find.text(l10n.app.accentPreviewLight), findsOneWidget);

      // Selecting Blue updates live and reflects on SettingPage after popping back.
      await tester.tap(
        find.descendant(
          of: find.byType(MSwatchGrid),
          matching: find.bySemanticsLabel(l10n.app.accentBlue),
        ),
      );
      await tester.pumpAndSettle();
      expect(store.writes, [
        (MoodiaryKVs.themeAccent.name, 'jade'),
        (MoodiaryKVs.themeAccent.name, 'blue'),
      ]);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(AccentPage), findsNothing);
      expect(find.text(l10n.app.accentBlue), findsOneWidget);
      expect(
        (findSwatchDot().decoration! as BoxDecoration).color,
        MuiAccent.blue.swatch,
      );
    },
  );

  testWidgets('mood palette updates directly via MListTile.select', (
    tester,
  ) async {
    await showSettings(tester, 400);
    await openSelect(tester, l10n.app.moodColors);
    expect(find.text(l10n.app.moodPaletteDefault), findsOneWidget);
    expect(find.text(l10n.app.moodPaletteColorblind), findsOneWidget);
    await tester.tap(find.text(l10n.app.moodPaletteBlueOrange).last);
    await tester.pumpAndSettle();
    expect(store.writes, [(MoodiaryKVs.moodPalette.name, 'blueOrange')]);
    expect(find.text(l10n.app.moodPaletteBlueOrange), findsOneWidget);
  });

  for (final (initial, target) in [
    (MThemeMode.system, MThemeMode.light),
    (MThemeMode.system, MThemeMode.dark),
    (MThemeMode.dark, MThemeMode.system),
  ]) {
    testWidgets('theme ${target.name} cancels cleanly and applies via select', (
      tester,
    ) async {
      store.data[MoodiaryKVs.themeMode.name] = initial.index;
      await showSettings(tester, 400);
      final labels = [
        l10n.app.themeModeSystem,
        l10n.app.themeModeLight,
        l10n.app.themeModeDark,
      ];
      final first = await openSelect(tester, l10n.app.themeMode);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(observer.popped, [first]);
      expect(store.writes, isEmpty);

      final second = await openSelect(tester, l10n.app.themeMode);
      await tester.tap(find.text(labels[target.index]).last);
      await tester.pumpAndSettle();
      expect(store.writes, [(MoodiaryKVs.themeMode.name, target.index)]);
      expect(observer.popped, [first, second]);
      expect(find.text(labels[target.index]), findsOneWidget);
    });
  }

  for (final (initialCode, language) in [
    ('unknown', Language.chinese),
    ('unknown', Language.english),
    (Language.english.languageCode, Language.system),
  ]) {
    testWidgets(
      'language ${language.name} applies from $initialCode via select',
      (tester) async {
        store.data[MoodiaryKVs.language.name] = initialCode;
        await showSettings(tester, 800);
        final labels = [
          l10n.app.languageSystem,
          l10n.app.languageSimplifiedChinese,
          l10n.app.languageEnglish,
        ];
        final first = await openSelect(tester, l10n.app.language);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(observer.popped, [first]);
        expect(store.writes, isEmpty);

        final second = await openSelect(tester, l10n.app.language);
        await tester.tap(find.text(labels[language.index]).last);
        await tester.pumpAndSettle();
        expect(store.writes, [
          (MoodiaryKVs.language.name, language.languageCode),
        ]);
        expect(observer.popped, [first, second]);
        final expected = language == Language.system
            ? (Intl.systemLocale.split('_').first == 'zh' ? 'zh' : 'en')
            : language.languageCode;
        expect(LocaleSettings.currentLocale.languageCode, expected);
        expect(Intl.defaultLocale, expected);
        expect(
          find.text(language.label(tester.element(find.byType(SettingPage)))),
          findsOneWidget,
        );
        await LocaleSettings.setLocale(AppLocale.en);
        await tester.pumpAndSettle();
      },
    );
  }

  testWidgets(
    'AccentPage fills desktop swatch grid width, navigates across rows with arrow keys, and applies live',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [fontRepositoryProvider.overrideWithValue(_Fonts())],
          child: TranslationProvider(
            child: const MuiTestApp(
              density: MuiDensity.pointer(),
              home: AccentPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final swatches = find.descendant(
        of: find.byType(MSwatchGrid),
        matching: find.byType(MInkWell),
      );
      expect(swatches, findsNWidgets(MuiAccent.values.length));

      final firstRect = tester.getRect(swatches.first);
      expect(firstRect.width, greaterThanOrEqualTo(32));
      expect(firstRect.width, closeTo(firstRect.height, 0.5));
      var columns = 0;
      for (var i = 0; i < MuiAccent.values.length; i++) {
        if ((tester.getRect(swatches.at(i)).top - firstRect.top).abs() < 1) {
          columns++;
        }
      }
      expect(columns, greaterThan(1));
      expect(
        tester.getRect(swatches.at(columns - 1)).right,
        closeTo(tester.getRect(find.byType(MSwatchGrid)).right, 0.5),
      );

      final nodes = tester
          .widgetList<MInkWell>(swatches)
          .map((w) => w.focusNode!)
          .toList();
      nodes.first.requestFocus();
      await tester.pump();
      expect(nodes[0].hasPrimaryFocus, isTrue);

      // ArrowDown moves from row 0 col 0 to row 1 col 0.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(nodes[columns].hasPrimaryFocus, isTrue);

      // ArrowRight moves to row 1 col 1.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(nodes[columns + 1].hasPrimaryFocus, isTrue);

      // ArrowUp returns to row 0 col 1.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(nodes[1].hasPrimaryFocus, isTrue);

      // Enter applies the second ordered preset (tomato) live on AccentPage.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(store.writes, [(MoodiaryKVs.themeAccent.name, 'tomato')]);
      expect(find.byType(AccentPage), findsOneWidget);
    },
  );

  testWidgets(
    'AccentPage preview reflects system high contrast in both brightnesses',
    (tester) async {
      MoodiaryKVs.themeAccent.set(MuiAccent.blue.name);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [fontRepositoryProvider.overrideWithValue(_Fonts())],
          child: TranslationProvider(
            child: const MuiTestApp(brightness: .light, home: AccentPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      MuiColors previewColors() =>
          tester.element(find.byType(MProgressBar)).theme.colors;

      final normalLight = buildMuiTheme(
        brightness: .light,
        accent: .blue,
        contrastLevel: 0,
      ).colors;
      final highContrastLight = buildMuiTheme(
        brightness: .light,
        accent: .blue,
        contrastLevel: 1,
      ).colors;
      final highContrastDark = buildMuiTheme(
        brightness: .dark,
        accent: .blue,
        contrastLevel: 1,
      ).colors;
      final normalDark = buildMuiTheme(
        brightness: .dark,
        accent: .blue,
        contrastLevel: 0,
      ).colors;

      expect(previewColors(), normalLight);

      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(highContrast: true);
      await tester.pumpAndSettle();
      expect(previewColors(), highContrastLight);
      expect(previewColors().textMuted, isNot(normalLight.textMuted));

      await tester.tap(find.text(l10n.app.accentPreviewDark));
      await tester.pumpAndSettle();
      expect(previewColors(), highContrastDark);

      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures();
      await tester.pumpAndSettle();
      expect(previewColors(), normalDark);
    },
  );
}
