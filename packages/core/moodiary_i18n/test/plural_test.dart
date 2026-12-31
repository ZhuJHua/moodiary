import 'dart:async';
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show Intl;
import 'package:moodiary_i18n/moodiary_i18n.dart';

void main() {
  tearDown(() => AppLocaleController.setLocale(AppLocale.zh));

  test('Chinese uses only the other plural form', () {
    AppLocaleController.setLocale(AppLocale.zh);
    expect(l10n.diary.timelineMonthCount(count: 1), '1 篇');
    expect(l10n.diary.timelineMonthCount(count: 5), '5 篇');
    expect(l10n.media.imageCount(count: 1), '1 张照片');
    expect(l10n.insights.streak, '好心情连续');
    expect(l10n.insights.streakDays(count: 4), '4 天');
  });

  test('English uses CLDR plural forms', () {
    final en = AppLocale.en.translations;
    expect(en.diary.timelineMonthCount(count: 1), '1 entry');
    expect(en.diary.timelineMonthCount(count: 2), '2 entries');
    expect(en.media.imageCount(count: 1), '1 photo');
    expect(en.media.imageCount(count: 3), '3 photos');
    expect(en.media.audioCount(count: 1), '1 audio clip');
    expect(en.media.audioCount(count: 2), '2 audio clips');
    expect(en.media.back(seconds: 1), 'Back 1 second');
    expect(en.media.back(seconds: 10), 'Back 10 seconds');
    expect(en.insights.streak, 'Good-mood streak');
    expect(en.insights.streakDays(count: 1), '1 day');
    expect(en.insights.streakDays(count: 4), '4 days');
  });

  test('multi-count summaries pluralize each count independently', () {
    final zh = AppLocale.zh.translations;
    final en = AppLocale.en.translations;

    expect(zh.diary.graphCount(nodes: 1, edges: 1), '1 篇 · 1 条链接');
    expect(en.diary.graphCount(nodes: 1, edges: 1), '1 note · 1 link');
    expect(en.diary.graphCount(nodes: 3, edges: 5), '3 notes · 5 links');

    expect(
      en.export.restoreSummary(diary: 1, category: 1, tag: 1, media: 1),
      '1 entry / 1 category / 1 tag / 1 media file',
    );
    expect(
      en.sync.lanReceived(diary: 1, category: 2, tag: 1),
      '1 entry · 2 categories · 1 tag',
    );
  });

  test('switching the locale moves the top-level strings and intl', () {
    AppLocaleController.setLocale(AppLocale.en);
    expect(l10n.common.done, 'Done');
    expect(Intl.defaultLocale, 'en');
  });

  test('system languages resolve in preference order, else English', () {
    AppLocale resolve(List<Locale> preferred) =>
        GlobalAppLocalizations.resolve(preferred);
    const hant = Locale.fromSubtags(
      languageCode: 'zh',
      scriptCode: 'Hant',
      countryCode: 'TW',
    );
    expect(resolve(const [hant]), AppLocale.zh);
    expect(resolve(const [Locale('en', 'GB'), hant]), AppLocale.en);
    expect(resolve(const [Locale('fr', 'FR'), hant]), AppLocale.zh);
    expect(resolve(const [Locale('fr', 'FR')]), AppLocale.en);
    expect(resolve(const []), AppLocale.en);
  });

  test('Chinese plurals do not trigger slang fallback print', () {
    AppLocaleController.setLocale(AppLocale.zh);
    final printed = <String>[];
    runZoned(
      () => l10n.diary.timelineMonthCount(count: 3),
      zoneSpecification: ZoneSpecification(
        print: (_, _, _, line) => printed.add(line),
      ),
    );
    expect(printed, isEmpty);
  });
}
