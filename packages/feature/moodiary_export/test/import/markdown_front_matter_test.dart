import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_export/moodiary_export.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';

void main() {
  group('MarkdownFrontMatter.parse', () {
    test('new names and digits 1-5, unset and legacy moods', () {
      for (final mood in DiaryMood.values) {
        for (final value in [mood.name, '${mood.score}']) {
          expect(
            MarkdownFrontMatter.parse('---\nmood: $value\n---\n').meta.mood,
            mood,
          );
        }
      }
      for (final value in ['neutral', 'null', '', '0', '6']) {
        expect(
          MarkdownFrontMatter.parse('---\nmood: $value\n---\n').meta.mood,
          isNull,
        );
      }
    });
    test(
      'legacy scene tags use the current locale and are deduplicated',
      () async {
        for (final locale in AppLocale.values) {
          await LocaleSettings.setLocale(locale);
          final label = l10n.common.legacySceneTravel;
          final meta = MarkdownFrontMatter.parse(
            '---\nmood: travel\ntags: ["$label"]\n---\n',
          ).meta;
          expect(meta.mood, isNull);
          expect(meta.tags, [label]);
          expect(
            MarkdownFrontMatter.parse('---\nmood: study\n---\n').meta.tags,
            [l10n.common.legacySceneStudy],
          );
        }
        await LocaleSettings.setLocale(AppLocale.zh);
      },
    );
    test('解出旧版 front matter 的全部键并转换 fulfilled', () {
      const source = '''
---
id: "01912345-89ab-7cde-8f01-23456789abcd"
title: "今天：很好"
time: "2026-09-06T10:30:00.000"
mood: fulfilled
category: "生活"
weather: ["100", "26", "晴"]
position: ["30.25", "120.15", "西湖"]
tags: ["a", "b"]
---

正文第一行
''';
      final parsed = MarkdownFrontMatter.parse(source);
      final meta = parsed.meta;
      expect(meta.id, '01912345-89ab-7cde-8f01-23456789abcd');
      expect(meta.title, '今天：很好');
      expect(meta.time, DateTime(2026, 9, 6, 10, 30).toUtc());
      expect(meta.time!.isUtc, isTrue);
      expect(meta.mood, DiaryMood.great);
      expect(meta.category, '生活');
      expect(
        meta.weather,
        const DiaryWeather(icon: '100', temp: '26', text: '晴'),
      );
      expect(meta.position!.latitude, 30.25);
      expect(meta.position!.longitude, 120.15);
      expect(meta.position!.name, '西湖');
      expect(meta.tags, ['a', 'b']);
      expect(parsed.body.trim(), '正文第一行');
    });

    test('background：缺键为 null，空值为 null，未知 id 原样保留', () {
      expect(
        MarkdownFrontMatter.parse('---\ntitle: "x"\n---\n').meta.background,
        isNull,
      );
      expect(
        MarkdownFrontMatter.parse('---\nbackground: "night_ink"\n---\n')
            .meta
            .background,
        'night_ink',
      );
      // 导出它的版本可能比本机新：导入层不查预设表。
      expect(
        MarkdownFrontMatter.parse(
          '---\nbackground: from_a_newer_version\n---\n',
        ).meta.background,
        'from_a_newer_version',
      );
      expect(
        MarkdownFrontMatter.parse('---\nbackground: ""\n---\n').meta.background,
        isNull,
      );
      // 非字符串标量按 id / category 的同一约定字符串化。
      expect(
        MarkdownFrontMatter.parse('---\nbackground: 42\n---\n').meta.background,
        '42',
      );
    });

    test('没有 front matter 时正文原样', () {
      final parsed = MarkdownFrontMatter.parse('# 标题\n\n正文');
      expect(parsed.meta.title, isNull);
      expect(parsed.body, '# 标题\n\n正文');
    });

    test('顶部分割线 + 普通文字不是 front matter', () {
      const source = '---\n第一段\n---\n第二段';
      final parsed = MarkdownFrontMatter.parse(source);
      expect(parsed.meta.title, isNull);
      expect(parsed.body, source);
    });

    test('YAML 非法时退为无 front matter', () {
      const source = '---\ntitle: [unclosed\n---\n正文';
      final parsed = MarkdownFrontMatter.parse(source);
      expect(parsed.meta.title, isNull);
      expect(parsed.body, source);
    });

    test('宽容形态：未知心情、空温度、非法坐标、非 uuid 的 id、标量 tags', () {
      const source = '''
---
id: 42
mood: ecstatic
weather: ["101", "", "多云"]
position: ["91", "120", "x"]
tags: solo
---
''';
      final meta = MarkdownFrontMatter.parse(source).meta;
      expect(meta.id, isNull);
      expect(meta.mood, isNull);
      expect(meta.weather, const DiaryWeather(icon: '101', text: '多云'));
      expect(meta.position, isNull);
      expect(meta.tags, ['solo']);
    });

    test('CRLF 与 BOM 都认', () {
      const source = '﻿---\r\ntitle: "x"\r\n---\r\n正文\r\n';
      final parsed = MarkdownFrontMatter.parse(source);
      expect(parsed.meta.title, 'x');
      expect(parsed.body, '正文\n');
    });
  });

  group('与 MarkdownWriter 往返', () {
    test('unset mood is omitted from front matter', () {
      final doc = TiptapToIr.convert(
        id: 'x',
        fileNameSnippet: '',
        time: DateTime.utc(2026),
        content: '',
        resolvePath: (_, name) => name,
      );
      final md = MarkdownWriter.write(doc);
      expect(md, isNot(contains('mood:')));
      expect(MarkdownFrontMatter.parse(md).meta.mood, isNull);
    });
    test('导出的 front matter 原样解回，时间跨时区仍是同一时刻', () {
      final time = DateTime(2026, 9, 6, 10, 30);
      final doc = TiptapToIr.convert(
        id: '01912345-89ab-7cde-8f01-23456789abcd',
        fileNameSnippet: '标题: 带冒号',
        time: time,
        content: jsonEncode({
          'type': 'doc',
          'content': [
            {
              'type': 'paragraph',
              'content': [
                {'type': 'text', 'text': '正文'},
              ],
            },
          ],
        }),
        resolvePath: (kind, name) => '/data/$kind/$name',
        mood: DiaryMood.good,
        weather: const DiaryWeather(icon: '100', text: '晴'),
        place: Place.create(name: '西湖', latitude: 30.25, longitude: 120.15),
        tags: const ['a', 'b'],
        categoryName: '旅行',
      );
      final md = MarkdownWriter.write(doc);
      expect(
        md,
        contains(RegExp(r'^time: .*([+-]\d\d:\d\d|Z)$', multiLine: true)),
      );

      final parsed = MarkdownFrontMatter.parse(md);
      final meta = parsed.meta;
      expect(meta.id, '01912345-89ab-7cde-8f01-23456789abcd');
      expect(meta.title, isNull);
      expect(meta.time, time.toUtc());
      expect(meta.mood, DiaryMood.good);
      expect(meta.category, '旅行');
      expect(meta.weather, const DiaryWeather(icon: '100', text: '晴'));
      expect(meta.position!.name, '西湖');
      expect(meta.position!.latitude, 30.25);
      expect(meta.tags, ['a', 'b']);
      expect(parsed.body.trim(), '正文');
    });
  });

  group('parseTime', () {
    test('三种字面量与带时区', () {
      expect(
        MarkdownFrontMatter.parseTime('2026-09-06 10:30'),
        DateTime(2026, 9, 6, 10, 30).toUtc(),
      );
      expect(
        MarkdownFrontMatter.parseTime('2026-09-06'),
        DateTime(2026, 9, 6).toUtc(),
      );
      expect(
        MarkdownFrontMatter.parseTime('2026-09-06T02:30:00Z'),
        DateTime.utc(2026, 9, 6, 2, 30),
      );
      expect(MarkdownFrontMatter.parseTime('昨天'), isNull);
    });
  });

  group('缺省推导', () {
    test('文件名开头的日期', () {
      expect(
        MarkdownFrontMatter.dateFromFileName('2026-09-06-标题.md'),
        DateTime(2026, 9, 6).toUtc(),
      );
      expect(MarkdownFrontMatter.dateFromFileName('2026-02-30-x.md'), isNull);
      expect(MarkdownFrontMatter.dateFromFileName('notes.md'), isNull);
    });
  });
}
