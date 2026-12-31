import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_lint/testing.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/i18n/strings.g.dart';
import 'package:mui/testing.dart';

void main() {
  const delegate = GlobalMuiLocalizations.delegate;

  group('delegate 解析', () {
    MuiLocalizationsData loadData(Locale locale) {
      late MuiLocalizationsData data;
      delegate.load(locale).then((v) => data = v);
      return data;
    }

    ({String cancel, MuiLocale locale}) load(Locale locale) {
      final data = loadData(locale);
      return (cancel: data.cancel, locale: data.$meta.locale);
    }

    test('load 是同步完成的', () {
      expect(load(const Locale('en')).cancel, 'Cancel');
    });

    test('带国家码的按语言回落', () {
      expect(load(const Locale('zh', 'CN')).locale, MuiLocale.zh);
      expect(load(const Locale('en', 'US')).locale, MuiLocale.en);
    });

    test('不认识的语种回落 base，而不是抛', () {
      expect(load(const Locale('fr')).locale, MuiLocale.zh);
    });

    test('isSupported 恒真', () {
      expect(delegate.isSupported(const Locale('fr')), isTrue);
    });

    test('selectedDays 单复数在 zh 与 en 下均正确解析', () {
      final zh = loadData(const Locale('zh'));
      expect(zh.selectedDays(count: 1), '已选 1 天');
      expect(zh.selectedDays(count: 3), '已选 3 天');

      final en = loadData(const Locale('en'));
      expect(en.selectedDays(count: 1), '1 day');
      expect(en.selectedDays(count: 3), '3 days');
    });
  });

  group('取串', () {
    Widget host(Locale locale) => MuiTestApp(
      locale: locale,
      home: Builder(builder: (context) => Text(context.muiL10n.cancel)),
    );

    testWidgets('跟随 MuiTestApp.locale', (tester) async {
      await tester.pumpWidget(host(const Locale('zh')));
      expect(find.text('取消'), findsOneWidget);

      await tester.pumpWidget(host(const Locale('en')));
      await tester.pump();
      expect(find.text('Cancel'), findsOneWidget);
    });

    testWidgets('宿主漏挂 delegate：debug 断言', (tester) async {
      await tester.pumpWidget(
        Builder(builder: (context) => Text(context.muiL10n.cancel)),
      );
      expect(tester.takeException(), isA<AssertionError>());
    });

    testWidgets('allowFallback 在 zh 与 en 下同样具备复数解析器', (tester) async {
      late MuiLocalizationsData fallbackZh;
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            fallbackZh = MuiLocalizations.of(context, allowFallback: true);
            return const SizedBox();
          },
        ),
      );
      expect(fallbackZh.selectedDays(count: 1), '已选 1 天');
      expect(fallbackZh.selectedDays(count: 3), '已选 3 天');

      late MuiLocalizationsData fallbackEn;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Localizations(
            locale: const Locale('en'),
            delegates: const [DefaultWidgetsLocalizations.delegate],
            child: Builder(
              builder: (context) {
                fallbackEn = MuiLocalizations.of(context, allowFallback: true);
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      expect(fallbackEn.selectedDays(count: 1), '1 day');
      expect(fallbackEn.selectedDays(count: 3), '3 days');
    });
  });

  test('源词条使用 .i18n.yaml 且生成物没有 deferred import', () {
    final i18nDir = Directory('$repoRoot/packages/foundation/mui/lib/src/i18n');
    final names = i18nDir
        .listSync()
        .whereType<File>()
        .map((file) => file.uri.pathSegments.last)
        .toSet();
    expect(names, containsAll(['zh.i18n.yaml', 'en.i18n.yaml']));
    expect(names.where((name) => name.endsWith('.i18n.json')), isEmpty);

    final generated = File(
      '$repoRoot/packages/foundation/mui/lib/src/i18n/strings.g.dart',
    ).readAsStringSync();
    expect(generated, isNot(contains('deferred as')));
  });
}
