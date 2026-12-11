import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mobile/app/settings/presentation/setting_page.dart';
import 'package:moodiary_mobile/app/settings/presentation/widget/accent_sheet.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_reminder/moodiary_reminder.dart';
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
              return MuiTestApp(
                theme: theme.lightTheme,
                darkTheme: theme.darkTheme,
                themeMode: theme.themeMode,
                locale: TranslationProvider.of(context).flutterLocale,
                navigatorObservers: [observer],
                home: const SettingPage(),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<Route<dynamic>> open<T>(
    WidgetTester tester,
    String title,
    IconData icon,
  ) async {
    final entry = find.text(title);
    await tester.ensureVisible(entry);
    final count = observer.pushed.length;
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(observer.pushed, hasLength(count + 1));
    final sheet = tester.widget<MSheetScaffold<T>>(
      find.byType(MSheetScaffold<T>),
    );
    expect(sheet.title, title);
    expect(sheet.icon, icon);
    return observer.pushed.last;
  }

  void checkOptions(List<String> labels, int selected) {
    for (final (index, label) in labels.indexed) {
      final option = find.semantics.byLabel(
        RegExp('^${RegExp.escape(label)}\$'),
      );
      expect(
        option.evaluate().single,
        isSemantics(
          isSelected: index == selected,
          hasSelectedState: true,
          hasTapAction: true,
        ),
      );
    }
  }

  testWidgets(
    'accent picker persists the preset and displays its localized name',
    (tester) async {
      store.data[MoodiaryKVs.themeAccent.name] = 'unknown';
      await showSettings(tester, 400);
      expect(find.text(l10n.app.accentGray), findsOneWidget);
      Future<Route<dynamic>> openAccents() =>
          open<MuiAccent>(tester, l10n.app.accentTitle, LucideIcons.palette);
      final first = await openAccents();
      final rows = tester.widgetList<MSwatchRow>(find.byType(MSwatchRow));
      expect(
        rows.expand((row) => row.swatches),
        MuiAccent.values.map((accent) => accent.swatch),
      );
      expect(
        rows.every((row) => row.selected == MuiAccent.gray.swatch),
        isTrue,
      );
      tester.semantics.tap(find.semantics.byLabel(l10n.app.accentJade));
      await tester.pumpAndSettle();
      expect(observer.popped, [first]);
      expect(store.writes, [(MoodiaryKVs.themeAccent.name, 'jade')]);
      expect(find.text(l10n.app.accentJade), findsOneWidget);
      expect(
        tester.element(find.byType(SettingPage)).theme.colors.accent,
        MuiAccent.jade.swatch,
      );
      await openAccents();
      expect(
        tester
            .widgetList<MSwatchRow>(find.byType(MSwatchRow))
            .every((row) => row.selected == MuiAccent.jade.swatch),
        isTrue,
      );
    },
  );

  for (final mode in MThemeMode.values) {
    testWidgets('theme ${mode.name} cancels cleanly and applies once', (
      tester,
    ) async {
      await showSettings(tester, 400);
      final labels = [
        l10n.app.themeModeSystem,
        l10n.app.themeModeLight,
        l10n.app.themeModeDark,
      ];
      final first = await open<MThemeMode>(
        tester,
        l10n.app.themeMode,
        LucideIcons.sunMoon,
      );
      checkOptions(labels, 0);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(observer.popped, [first]);
      expect(store.writes, isEmpty);
      final second = await open<MThemeMode>(
        tester,
        l10n.app.themeMode,
        LucideIcons.sunMoon,
      );
      tester.semantics.tap(find.semantics.byLabel(labels[mode.index]));
      await tester.pumpAndSettle();
      expect(store.writes, [(MoodiaryKVs.themeMode.name, mode.index)]);
      expect(observer.popped, [first, second]);
      expect(find.text(labels[mode.index]), findsOneWidget);
    });
  }

  for (final language in Language.values) {
    testWidgets('language ${language.name} replaces an unknown stored code', (
      tester,
    ) async {
      store.data[MoodiaryKVs.language.name] = 'unknown';
      await showSettings(tester, 800);
      final labels = [
        l10n.app.languageSystem,
        l10n.app.languageSimplifiedChinese,
        l10n.app.languageEnglish,
      ];
      final first = await open<Language>(
        tester,
        l10n.app.language,
        LucideIcons.languages,
      );
      checkOptions(labels, 0);
      final sheet = find.byType(MSheetScaffold<Language>);
      await tester.tap(find.text(tester.element(sheet).muiL10n.cancel));
      await tester.pumpAndSettle();
      expect(observer.popped, [first]);
      expect(store.writes, isEmpty);
      final second = await open<Language>(
        tester,
        l10n.app.language,
        LucideIcons.languages,
      );
      await tester.tap(
        find.descendant(of: sheet, matching: find.text(labels[language.index])),
      );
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
    });
  }

  testWidgets(
    'AccentSheet uses 32px desktop swatches and navigates across rows with arrow keys',
    (tester) async {
      MuiAccent? picked;
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          child: TranslationProvider(
            child: MuiTestApp(
              density: const MuiDensity.pointer(),
              home: MScaffold(
                body: Builder(
                  builder: (context) => MButton(
                    label: 'Open',
                    onPressed: () async {
                      picked = await MSheet.show<MuiAccent>(
                        context,
                        builder: (_) => const AccentSheet(),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final rows = tester
          .widgetList<MSwatchRow>(find.byType(MSwatchRow))
          .toList();
      expect(rows.length, greaterThan(1));
      final columns = rows.first.swatches.length;

      final swatches = find.descendant(
        of: find.byType(MSwatchRow),
        matching: find.byType(MInkWell),
      );
      expect(swatches, findsNWidgets(MuiAccent.values.length));
      // Desktop pointer swatches keep full 32x32 size instead of shrinking to 24px.
      expect(tester.getSize(swatches.first), const Size.square(32));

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

      // Enter selects MuiAccent.values[1] (red).
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(picked, MuiAccent.values[1]);
    },
  );
}
