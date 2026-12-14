import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';

Diary _diary(String id, {String? background}) => Diary(
  id: id,
  content:
      '{"type":"doc","attrs":{"v":3},"content":['
      '{"type":"paragraph","content":[{"type":"text","text":"正文"}]}]}',
  contentText: '正文',
  time: DateTime.utc(2026, 3, 1),
  lastModified: DateTime.utc(2026, 3, 1),
  show: true,
  imageName: const [],
  audioName: const [],
  videoName: const [],
  type: 'tiptap',
  background: background,
);

void main() {
  late Directory dir;
  late String path;

  setUpAll(() {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
  });

  setUp(() {
    dir = Directory.systemTemp.createTempSync('diary-background-');
    path = '${dir.path}${Platform.pathSeparator}moodiary.sqlite';
  });

  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  /// 每次都是全新的连接：背景是不是真的落盘，只能靠关库重开证明。
  Future<T> withDatabase<T>(
    Future<T> Function(DiaryRepository repo) run,
  ) async {
    final db = MoodiaryDatabase.forTesting(NativeDatabase(File(path)));
    final repo = DiaryRepository(db);
    try {
      return await run(repo);
    } finally {
      await db.close();
    }
  }

  test('背景写盘后重开数据库仍在，数据是那一行自己的', () async {
    await withDatabase((repo) async {
      await repo.insertADiary(_diary('a', background: 'mist_gray'));
      await repo.insertADiary(_diary('b'));
    });

    await withDatabase((repo) async {
      expect((await repo.getDiaryByBusinessId('a'))?.background, 'mist_gray');
      expect((await repo.getDiaryByBusinessId('b'))?.background, isNull);
      // 背景不进正文派生字段：老数据一字不动。
      expect((await repo.getDiaryByBusinessId('a'))?.contentText, '正文');
    });
  });

  test('清空背景会写盘；重开之后仍是空', () async {
    await withDatabase((repo) async {
      await repo.insertADiary(_diary('c', background: 'night_ink'));
    });

    await withDatabase((repo) async {
      final stored = (await repo.getDiaryByBusinessId('c'))!;
      expect(stored.background, 'night_ink');
      await repo.insertADiary(
        stored.copyWith(
          background: null,
          lastModified: DateTime.utc(2026, 3, 2),
        ),
      );
    });

    await withDatabase((repo) async {
      final stored = await repo.getDiaryByBusinessId('c');
      expect(stored?.background, isNull);
      expect(stored?.contentText, '正文');
    });
  });

  test('未知预设 id 原样保存：将来新增预设时旧版本不篡改数据', () async {
    await withDatabase((repo) async {
      await repo.insertADiary(_diary('d', background: 'from_a_newer_version'));
    });

    await withDatabase((repo) async {
      expect(
        (await repo.getDiaryByBusinessId('d'))?.background,
        'from_a_newer_version',
      );
    });
  });
}
