import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_lint/testing.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/i18n/strings.g.dart';
import 'package:mui/testing.dart';

void main() {
  const delegate = GlobalMuiLocalizations.delegate;

  group('delegate 解析', () {
    ({String cancel, MuiLocale locale}) load(Locale locale) {
      late MuiLocalizationsData data;
      delegate.load(locale).then((v) => data = v);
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
  });

  test('生成物里没有 deferred import', () {
    final generated = File(
      '$repoRoot/packages/foundation/mui/lib/src/i18n/strings.g.dart',
    ).readAsStringSync();
    expect(generated, isNot(contains('deferred as')));
  });
}
