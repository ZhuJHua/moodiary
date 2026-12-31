import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show Intl;
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';

void main() {
  group('resolveSystemLanguage', () {
    test('parses hyphenated macOS BCP-47 tags like zh-Hans-CN', () {
      expect(
        resolveSystemLanguage(
          platformLanguageCode: 'und',
          systemLocaleTag: 'zh-Hans-CN',
        ),
        Language.chinese,
      );
      expect(
        resolveSystemLanguage(
          platformLanguageCode: 'zh',
          systemLocaleTag: 'en_US',
        ),
        Language.chinese,
      );
    });

    test('parses underscore POSIX tags and falls back to English', () {
      expect(
        resolveSystemLanguage(
          platformLanguageCode: null,
          systemLocaleTag: 'zh_CN.UTF-8',
        ),
        Language.chinese,
      );
      expect(
        resolveSystemLanguage(
          platformLanguageCode: 'C',
          systemLocaleTag: 'fr-FR',
        ),
        Language.english,
      );
      expect(
        resolveSystemLanguage(
          platformLanguageCode: 'C.UTF-8',
          systemLocaleTag: 'zh_CN',
        ),
        Language.chinese,
      );
      expect(
        resolveSystemLanguage(
          platformLanguageCode: 'fr',
          systemLocaleTag: 'zh-Hans-CN',
        ),
        Language.english,
      );
    });
  });

  group('AppLocaleScope', () {
    late String? previousDefaultLocale;

    setUp(() {
      previousDefaultLocale = Intl.defaultLocale;
      AppLocaleController.setLocale(AppLocale.zh);
      KVStore.installForTesting(MemoryKVStorage());
    });

    tearDown(() {
      KVStore.resetForTesting();
      AppLocaleController.setLocale(AppLocale.zh);
      Intl.defaultLocale = previousDefaultLocale;
    });

    testWidgets('rebuilds when AppLocaleController.setLocale changes', (
      tester,
    ) async {
      final observed = <AppLocale>[];
      await tester.pumpWidget(
        AppLocaleScope(
          builder: (_, locale) {
            observed.add(locale);
            return Directionality(
              textDirection: TextDirection.ltr,
              child: Text(locale.languageCode),
            );
          },
        ),
      );

      expect(observed, [AppLocale.zh]);
      expect(find.text('zh'), findsOneWidget);

      AppLocaleController.setLocale(AppLocale.en);
      await tester.pump();
      expect(observed, [AppLocale.zh, AppLocale.en]);
      expect(find.text('en'), findsOneWidget);

      AppLocaleController.setLocale(AppLocale.zh);
      await tester.pump();
      expect(observed, [AppLocale.zh, AppLocale.en, AppLocale.zh]);
      expect(find.text('zh'), findsOneWidget);
    });

    testWidgets(
      'responds to didChangeLocales only when system language is active',
      (tester) async {
        addTearDown(tester.platformDispatcher.clearLocaleTestValue);

        await tester.pumpWidget(
          AppLocaleScope(
            builder: (_, locale) => Directionality(
              textDirection: TextDirection.ltr,
              child: Text(locale.languageCode),
            ),
          ),
        );
        expect(find.text('zh'), findsOneWidget);

        // Default (null) follows system locale.
        tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
        await tester.pump();
        expect(AppLocaleController.currentLocale, AppLocale.en);
        expect(find.text('en'), findsOneWidget);

        // Explicit Language.system also follows system locale.
        MoodiaryKVs.language.set(Language.system.languageCode);
        tester.platformDispatcher.localeTestValue = const Locale('zh', 'CN');
        await tester.pump();
        expect(AppLocaleController.currentLocale, AppLocale.zh);
        expect(find.text('zh'), findsOneWidget);

        // Explicit fixed language ignores system locale changes.
        MoodiaryKVs.language.set(Language.chinese.languageCode);
        tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
        await tester.pump();
        expect(AppLocaleController.currentLocale, AppLocale.zh);
        expect(find.text('zh'), findsOneWidget);
      },
    );
  });
}
