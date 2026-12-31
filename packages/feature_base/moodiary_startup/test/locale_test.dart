import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';

void main() {
  setUp(() => KVStore.installForTesting(MemoryKVStorage()));
  tearDown(() {
    KVStore.resetForTesting();
    AppLocaleController.setLocale(AppLocale.zh);
  });

  testWidgets('follows the system until a language is chosen', (tester) async {
    final dispatcher = tester.platformDispatcher;
    addTearDown(dispatcher.clearLocalesTestValue);
    dispatcher.localesTestValue = const [Locale('en', 'US')];
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: Consumer(
          builder: (_, ref, _) => Text(
            ref.watch(appLocaleProvider).languageCode,
            textDirection: .ltr,
          ),
        ),
      ),
    );

    void expectLocale(AppLocale locale) {
      expect(find.text(locale.languageCode), findsOneWidget);
      expect(AppLocaleController.currentLocale, locale);
    }

    expectLocale(.en);

    dispatcher.localesTestValue = const [Locale('zh', 'CN')];
    await tester.pump();
    expectLocale(.zh);

    MoodiaryKVs.language.set(Language.english.languageCode);
    await tester.pump();
    expectLocale(.en);

    dispatcher.localesTestValue = const [Locale('zh', 'TW')];
    await tester.pump();
    expectLocale(.en);

    MoodiaryKVs.language.set(Language.system.languageCode);
    await tester.pump();
    expectLocale(.zh);
  });
}
