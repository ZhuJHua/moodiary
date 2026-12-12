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

  Future<Route<dynamic>> openSheet(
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
    final sheet = tester.widget<MSheetScaffold<void>>(
      find.byType(MSheetScaffold<void>),
    );
    expect(sheet.title, title);
    expect(sheet.icon, icon);
    return observer.pushed.last;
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
    'accent picker applies presets live without dismissing and updates the swatch dot',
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

      final sheetRoute = await openSheet(
        tester,
        l10n.app.accentTitle,
        LucideIcons.palette,
      );
      final rows = tester.widgetList<MSwatchRow>(find.byType(MSwatchRow));
      expect(
        rows.expand((row) => row.swatches),
        MuiAccent.values.map((accent) => accent.swatch),
      );
      expect(
        rows.every((row) => row.selected == MuiAccent.gray.swatch),
        isTrue,
      );

      // Tapping a swatch applies immediately while keeping the sheet open.
      tester.semantics.tap(find.semantics.byLabel(l10n.app.accentJade));
      await tester.pumpAndSettle();
      expect(observer.popped, isEmpty);
      expect(find.byType(MSheetScaffold<void>), findsOneWidget);
      expect(store.writes, [(MoodiaryKVs.themeAccent.name, 'jade')]);
      expect(
        tester.element(find.byType(SettingPage)).theme.colors.accent,
        MuiAccent.jade.swatch,
      );
      expect(
        (findSwatchDot().decoration! as BoxDecoration).color,
        MuiAccent.jade.swatch,
      );
      expect(
        tester
            .widgetList<MSwatchRow>(find.byType(MSwatchRow))
            .every((row) => row.selected == MuiAccent.jade.swatch),
        isTrue,
      );

      // Tapping the same swatch again does not duplicate KV writes.
      await tester.tap(
        find.descendant(
          of: find.byType(MSwatchRow),
          matching: find.bySemanticsLabel(l10n.app.accentJade),
        ),
      );
      await tester.pumpAndSettle();
      expect(store.writes, [(MoodiaryKVs.themeAccent.name, 'jade')]);

      // Comparing another preset updates live without reopening the sheet.
      tester.semantics.tap(find.semantics.byLabel(l10n.app.accentBlue));
      await tester.pumpAndSettle();
      expect(observer.popped, isEmpty);
      expect(store.writes, [
        (MoodiaryKVs.themeAccent.name, 'jade'),
        (MoodiaryKVs.themeAccent.name, 'blue'),
      ]);
      expect(
        tester.element(find.byType(SettingPage)).theme.colors.accent,
        MuiAccent.blue.swatch,
      );
      expect(
        (findSwatchDot().decoration! as BoxDecoration).color,
        MuiAccent.blue.swatch,
      );

      // Dismissing via the Close action leaves the live selection in place.
      final closeLabel = tester
          .element(find.byType(MSheetScaffold<void>))
          .muiL10n
          .close;
      await tester.tap(find.text(closeLabel));
      await tester.pumpAndSettle();
      expect(observer.popped, [sheetRoute]);
      expect(find.text(l10n.app.accentBlue), findsOneWidget);
    },
  );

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
    'AccentSheet uses 32px desktop swatches, navigates across rows with arrow keys, and applies live',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [fontRepositoryProvider.overrideWithValue(_Fonts())],
          child: TranslationProvider(
            child: MuiTestApp(
              density: const MuiDensity.pointer(),
              home: MScaffold(
                body: Builder(
                  builder: (context) => MButton(
                    label: 'Open',
                    onPressed: () => AccentSheet.show(context),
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

      // Enter applies MuiAccent.values[1] (red) live without closing the sheet.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(store.writes, [
        (MoodiaryKVs.themeAccent.name, MuiAccent.values[1].name),
      ]);
      expect(find.byType(AccentSheet), findsOneWidget);
    },
  );
}
