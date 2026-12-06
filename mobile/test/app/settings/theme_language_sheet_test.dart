import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mobile/app/settings/presentation/setting_page.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_reminder/moodiary_reminder.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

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

class _Settings extends AppSettingsController {
  late final applied = Completer<void>();

  @override
  Future<void> bumpTheme() async {
    state = state.copyWith(
      themeMode: themeModeFromIndex(MoodiaryKVs.themeMode.get()),
    );
    await applied.future;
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
  setUpAll(() async {
    setupPluralResolvers();
    await LocaleSettings.setLocale(AppLocale.en);
  });
  late _Store store;
  late _Settings settings;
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
    settings = _Settings();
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
          appSettingsControllerProvider.overrideWith(() => settings),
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

  Future<Route<dynamic>> open(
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

  void checkOptions(List<String> labels, int selected) {
    for (final (index, label) in labels.indexed) {
      final option = find.semantics.byLabel(
        RegExp('^${RegExp.escape(label)}\$'),
      );
      expect(
        option.evaluate().single,
        isSemantics(
          isInMutuallyExclusiveGroup: true,
          hasCheckedState: true,
          isChecked: index == selected,
          isSelected: index == selected,
          hasSelectedState: true,
          isButton: true,
          hasTapAction: true,
          children: [],
        ),
      );
    }
  }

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
      final first = await open(tester, l10n.app.themeMode, LucideIcons.sunMoon);
      checkOptions(labels, 0);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(observer.popped, [first]);
      expect(store.writes, isEmpty);
      final second = await open(
        tester,
        l10n.app.themeMode,
        LucideIcons.sunMoon,
      );
      final option = find.descendant(
        of: find.byType(MSheetScaffold<void>),
        matching: find.text(labels[mode.index]),
      );
      await tester.tap(option);
      await tester.tap(option);
      await tester.pumpAndSettle();
      expect(store.writes, [(MoodiaryKVs.themeMode.name, mode.index)]);
      expect(second.isCurrent, isTrue);
      settings.applied.complete();
      await tester.pumpAndSettle();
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
      final first = await open(
        tester,
        l10n.app.language,
        LucideIcons.languages,
      );
      checkOptions(labels, 0);
      final sheet = find.byType(MSheetScaffold<void>);
      await tester.tap(find.text(tester.element(sheet).muiL10n.cancel));
      await tester.pumpAndSettle();
      expect(observer.popped, [first]);
      expect(store.writes, isEmpty);
      final second = await open(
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
}
