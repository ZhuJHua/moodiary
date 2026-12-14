import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_export/moodiary_export.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:path/path.dart' as p;

class _FakeStore implements ImportMediaStore {
  var _n = 0;

  @override
  Future<String?> save(String path, ImportMediaKind kind) async {
    _n++;
    return switch (kind) {
      .image => 'image-$_n.jpg',
      .video => 'video-$_n.mp4',
      .audio => 'audio-$_n.m4a',
      .file => 'file-$_n.pdf',
    };
  }
}

void main() {
  late MoodiaryDatabase db;
  late TagRepository tags;
  late DiaryRepository diaries;
  late CategoryRepository categories;
  late PlaceRepository places;
  late Directory root;
  late MarkdownImporter importer;

  setUp(() {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    db = MoodiaryDatabase.forTesting(
      NativeDatabase.memory(
        setup: (raw) => raw.execute('PRAGMA foreign_keys = ON'),
      ),
    );
    addTearDown(db.close);
    diaries = DiaryRepository(db);
    categories = CategoryRepository(db);
    tags = TagRepository(db);
    places = PlaceRepository(db, diaries);
    root = Directory.systemTemp.createTempSync('md-importer');
    importer = MarkdownImporter(
      diaries: diaries,
      tags: tags,
      categories: categories,
      places: places,
      media: _FakeStore(),
      now: () => DateTime.utc(2026, 9, 6, 12),
    );
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  void write(String name, String content) =>
      File(p.join(root.path, name)).writeAsStringSync(content);

  MarkdownImportSource source() => MarkdownImportSource.scan(root);

  test('front matter 全量落库，分类复用一次、地点按名新建', () async {
    const head = '''
---
time: "2026-09-01T08:00:00.000Z"
mood: travel
category: "旅行"
weather: ["100", "26", "晴"]
position: ["30.25", "120.15", "西湖"]
tags: ["a"]
---
''';
    write('2026-09-01-一.md', '$head\n# 第一天\n\n出发');
    write('2026-09-02-二.md', '$head\n到达');
    write('2026-09-03-三.md', '---\ntitle: "第三天"\n---\n\n# 第三天\n\n# 小标题\n\n到家');

    final report = await importer.run(source());
    expect(report.diaries, 3);
    expect(report.categories, 1);
    expect(report.places, 1);
    expect(report.failed, 0);
    expect(report.cancelled, isFalse);

    final all = await diaries.getAllDiaries();
    expect(all, hasLength(3));
    final third = all.singleWhere((d) => d.contentText.startsWith('第三天'));
    expect(third.contentText, '第三天\n小标题\n到家');
    final first = all.singleWhere((d) => d.contentText.startsWith('第一天'));
    expect(first.time, DateTime.utc(2026, 9, 1, 8));
    expect(first.mood, isNull);
    expect(first.weather?.temp, '26');
    expect(
      resolveTagNames(
        first.tagIds,
        await tags.getTagsByIds(first.tagIds),
      ).map((entry) => entry.name),
      ['a', l10n.common.legacySceneTravel],
    );
    expect(first.type, DiaryType.tiptap.value);
    expect(first.contentText, '第一天\n出发');
    expect(first.lastModified, DateTime.utc(2026, 9, 6, 12));

    final category = (await categories.getAllCategories()).single;
    expect(category.categoryName, '旅行');
    final withHead = all.where((d) => d.id != third.id);
    expect(withHead.every((d) => d.categoryId == category.id), isTrue);

    final place = (await places.getAllPlaces()).single;
    expect(place.id, Place.idForName('西湖'));
    expect(withHead.every((d) => d.placeId == place.id), isTrue);

    expect(all.map((diary) => diary.contentText), contains('到达'));
  });

  test(
    'front matter title is literal text above a different body heading',
    () async {
      write('entry.md', '---\ntitle: "**Diary**"\n---\n# Day one\n\nBody');
      await importer.run(source());
      final diary = (await diaries.getAllDiaries()).single;
      final blocks =
          TiptapContent.parse(diary.content).document!['content'] as List;
      expect(blocks.first, {
        'type': 'heading',
        'attrs': {'level': 1},
        'content': [
          {'type': 'text', 'text': '**Diary**'},
        ],
      });
      expect(diary.contentText, '**Diary**\nDay one\nBody');
    },
  );

  test('已存在的 id 与本批重复的 id 跳过，缺时间用文件名日期', () async {
    const id = '01912345-89ab-7cde-8f01-23456789abcd';
    await diaries.insertADiary(
      Diary.empty(type: .tiptap)
          .copyWith(id: id, content: TiptapContent.wrapPlainText('旧')),
    );
    write('2026-09-03-a.md', '---\nid: "$id"\n---\n新');
    write('2026-09-04-b.md', '---\nid: "$id"\n---\n新');
    write('2026-09-05-c.md', '正文');

    final report = await importer.run(source());
    expect(report.skipped, 2);
    expect(report.diaries, 1);
    final imported = (await diaries.getAllDiaries()).singleWhere(
      (d) => d.contentText == '正文',
    );
    expect(imported.time, DateTime(2026, 9, 5).toUtc());
    expect((await diaries.getDiaryByBusinessId(id))!.contentText, '旧');
  });

  test('媒体与附件改写后四列由正文派生，正文是 v3', () async {
    Directory(p.join(root.path, 'assets', 'file')).createSync(recursive: true);
    File(p.join(root.path, 'assets', 'p.jpg')).writeAsBytesSync([0]);
    File(p.join(root.path, 'assets', 'v.mp4')).writeAsBytesSync([0]);
    File(p.join(root.path, 'assets', 'file', 'file-x.pdf'))
        .writeAsBytesSync([1, 2, 3]);
    write(
      'm.md',
      '![图](assets/p.jpg)\n\n[视频](assets/v.mp4)\n\n![丢了](assets/gone.jpg)'
          '\n\n[报告.pdf](assets/file/file-x.pdf)',
    );

    final report = await importer.run(source());
    expect(report.diaries, 1);
    expect(report.missingMedia, 1);
    final diary = (await diaries.getAllDiaries()).single;
    expect(diary.imageName, ['image-1.jpg']);
    expect(diary.videoName, ['video-2.mp4']);
    expect(diary.fileName, ['file-3.pdf']);
    final doc = jsonDecode(diary.content) as Map<String, dynamic>;
    expect(doc['attrs'], {'v': 3});
    final types = [for (final n in doc['content'] as List) n['type']];
    expect(types, contains('image'));
    expect(types, contains('video'));
    final attachment = (doc['content'] as List).singleWhere(
      (n) => n['type'] == 'attachment',
    );
    expect(attachment['attrs'], {
      'src': 'file-3.pdf',
      'name': '报告.pdf',
      'mime': 'application/pdf',
      'size': 3,
    });
    expect(
      [
        for (final run in MediaMarkup.parse(diary.contentText))
          if (run is MediaRun) (run.kind, run.text),
      ],
      [
        (MediaKind.image, '图'),
        (MediaKind.video, '视频'),
        (MediaKind.attachment, '报告.pdf'),
      ],
    );
  });

  test('文章背景经 Markdown 导出→导入仍保留，旧文件缺键为无背景', () async {
    final exported = TiptapToIr.convert(
      id: 'diary-bg',
      fileNameSnippet: '正文',
      time: DateTime(2026, 9, 1, 8),
      content: jsonEncode({
        'type': 'doc',
        'attrs': {'v': 3},
        'content': [
          {
            'type': 'paragraph',
            'content': [
              {'type': 'text', 'text': '带背景'},
            ],
          },
        ],
      }),
      resolvePath: (kind, name) => '/data/$kind/$name',
      background: 'mist_gray',
    );
    // 真的走一遍写盘：writer 的输出就是导入端的输入。
    write('2026-09-01-bg.md', MarkdownWriter.write(exported));
    write(
      '2026-09-02-legacy.md',
      '---\ntime: "2026-09-02T08:00:00.000Z"\n---\n\n老文件',
    );
    write(
      '2026-09-03-unknown.md',
      '---\ntime: "2026-09-03T08:00:00.000Z"\n'
          'background: from_a_newer_version\n---\n\n未知预设',
    );

    final report = await importer.run(source());
    expect(report.diaries, 3);
    expect(report.failed, 0);

    final backgrounds = [
      for (final diary in await diaries.getAllDiaries()) diary.background,
    ];
    // 顺序取决于排序规则，这里只关心三条各自落到位。
    expect(
      backgrounds,
      // 未知 id 原样落库，渲染时由预设表回退成无背景。
      containsAll(<String?>['mist_gray', null, 'from_a_newer_version']),
    );
    expect(backgrounds, hasLength(3));
  });

  test('单篇失败不中止，取消后已转换的落库', () async {
    write('1.md', '一');
    write('2.md', '二');
    write('3.md', '三');
    final entries = source();
    File(entries.entries[1].path).deleteSync();

    final report = await importer.run(entries);
    expect(report.failed, 1);
    expect(report.diaries, 2);

    var seen = 0;
    final cancelled = await importer.run(
      MarkdownImportSource.scan(root),
      isCancelled: () => seen++ >= 1,
    );
    expect(cancelled.cancelled, isTrue);
    expect(cancelled.diaries, 1);
  });
}
