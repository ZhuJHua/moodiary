import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_migration/moodiary_migration.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';

void main() {
  late Directory support;

  setUpAll(() {
    support = Directory.systemTemp.createTempSync('version-migrator');
    PlatformService.get().applicationSupportPath = support.path;
  });

  tearDownAll(() => support.deleteSync(recursive: true));

  group('versionBelow 闸门语义', () {
    test('低版本在闸门之下', () {
      expect(VersionMigrator.versionBelow('2.7.3+73', '2.8.0'), isTrue);
      expect(VersionMigrator.versionBelow('2.4.7+50', '2.4.8'), isTrue);
    });

    test('同版本与更高版本不触发（含 build 元数据）', () {
      expect(VersionMigrator.versionBelow('2.8.0+94', '2.8.0'), isFalse);
      expect(VersionMigrator.versionBelow('2.8.1+1', '2.8.0'), isFalse);
      expect(VersionMigrator.versionBelow('2.8.0+999', '2.8.0'), isFalse);
    });

    test('pre-release 被剥掉：beta 渠道不得每次冷启动重跑迁移', () {
      expect(VersionMigrator.versionBelow('2.8.0-beta+94', '2.8.0'), isFalse);
      expect(VersionMigrator.versionBelow('2.7.3-beta+73', '2.8.0'), isTrue);
    });

    test('semver 比较而非字典序', () {
      expect(VersionMigrator.versionBelow('2.10.0+1', '2.9.0'), isFalse);
      expect(VersionMigrator.versionBelow('2.9.0+1', '2.10.0'), isTrue);
    });
  });

  group('merge 在 2.11.0 及以上是纯 no-op', () {
    test('正式版与 beta 版都直接返回', () async {
      await VersionMigrator.merge(lastAppVersion: '2.11.0-beta+110');
      await VersionMigrator.merge(lastAppVersion: '2.11.0+110');
    });
  });

  group('2.8.2：思考档位从空串变成显式关闭', () {
    late MemoryKVStorage kv;

    setUp(() {
      kv = MemoryKVStorage();
      KVStore.installForTesting(kv);
      addTearDown(KVStore.resetForTesting);
    });

    test('旧版写进去的空串变成 none', () async {
      kv.set<String>(MoodiaryKVs.assistantReasoningEffort.name, '');
      await VersionMigrator.merge(lastAppVersion: '2.8.1+95');
      expect(MoodiaryKVs.assistantReasoningEffort.get(), 'none');
    });

    test('显式档位与显式关闭原样保留', () async {
      kv.set<String>(MoodiaryKVs.assistantReasoningEffort.name, 'high');
      await VersionMigrator.merge(lastAppVersion: '2.8.1+95');
      expect(MoodiaryKVs.assistantReasoningEffort.get(), 'high');

      kv.set<String>(MoodiaryKVs.assistantReasoningEffort.name, 'none');
      await VersionMigrator.merge(lastAppVersion: '2.8.1+95');
      expect(MoodiaryKVs.assistantReasoningEffort.get(), 'none');
    });

    test('2.8.2 之后不再碰这个键', () async {
      kv.set<String>(MoodiaryKVs.assistantReasoningEffort.name, '');
      await VersionMigrator.merge(lastAppVersion: '2.8.2+96');
      expect(MoodiaryKVs.assistantReasoningEffort.get(), '');
    });
  });

  group('清理已下线的模型', () {
    List<String> filesOf(String stem) => [
      for (final name in ['$stem.onnx', '$stem.tokenizer.json']) ...[
        name,
        '$name.part',
      ],
    ];
    final moodFiles = filesOf('qwen3-0.6b-int8');
    final embeddingFiles = filesOf('qwen3-embedding-0.6b-int8');
    const embeddingKeys = [
      'embeddingModelId',
      'embeddingDim',
      'embeddingIndexStale',
      'modelDownloadEndpoint',
    ];
    late MemoryKVStorage kv;
    late Directory modelDir;

    File modelFile(String name) => File(AppFiles.getRealPath('model', name));

    setUp(() {
      kv = MemoryKVStorage();
      KVStore.installForTesting(kv);
      addTearDown(KVStore.resetForTesting);
      modelDir = Directory(AppFiles.getRealPath('model', ''))..createSync();
      for (final name in [...moodFiles, ...embeddingFiles, 'other.part']) {
        modelFile(name).writeAsStringSync(name);
      }
      kv.set<String>('moodLlmModelId', 'old');
      kv.set<String>('embeddingModelId', 'old');
      kv.set<int>('embeddingDim', 1024);
      kv.set<bool>('embeddingIndexStale', false);
      kv.set<String>('modelDownloadEndpoint', 'old');
    });

    tearDown(() {
      if (modelDir.existsSync()) modelDir.deleteSync(recursive: true);
    });

    for (final (version, mood, embedding) in [
      ('2.9.0+119', false, false),
      ('2.10.1+100', true, false),
      ('2.11.0+110', true, true),
    ]) {
      test('$version 保留心情模型: $mood，保留向量模型: $embedding', () async {
        await VersionMigrator.merge(lastAppVersion: version);

        for (final name in moodFiles) {
          expect(modelFile(name).existsSync(), mood, reason: name);
        }
        expect(kv.data.containsKey('moodLlmModelId'), mood);
        for (final name in embeddingFiles) {
          expect(modelFile(name).existsSync(), embedding, reason: name);
        }
        for (final key in embeddingKeys) {
          expect(kv.data.containsKey(key), embedding, reason: key);
        }
        expect(modelFile('other.part').existsSync(), isTrue);
      });
    }

    test('2.11.0 以下仅在缺少新索引标识时清空旧向量索引', () async {
      final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      Future<void> seed() async {
        await db.customStatement(
          "INSERT INTO diary_chunks VALUES (1, 'a', 0, 0, 1, 'hash')",
        );
        await db.customStatement("INSERT INTO embed_queue VALUES ('a', 1)");
      }

      Future<int> rows() async =>
          (await db
                  .customSelect(
                    'SELECT (SELECT COUNT(*) FROM diary_chunks) + '
                    '(SELECT COUNT(*) FROM embed_queue) AS n',
                  )
                  .getSingle())
              .read<int>('n');

      await seed();
      await VersionMigrator.merge(lastAppVersion: '2.11.0+110', database: db);
      expect(await rows(), 2);

      await VersionMigrator.merge(lastAppVersion: '2.10.1+100', database: db);
      expect(await rows(), 0);

      await seed();
      kv.set<String>(MoodiaryKVs.embeddingIndexIdentity.name, 'sha');
      await VersionMigrator.merge(lastAppVersion: '2.10.1+100', database: db);
      expect(await rows(), 2);
    });

    test('模型目录不存在也能清理旧键，重复执行不报错', () async {
      modelDir.deleteSync(recursive: true);
      await VersionMigrator.merge(lastAppVersion: '2.9.0+119');
      await VersionMigrator.merge(lastAppVersion: '2.9.0+119');

      expect(kv.data, isEmpty);
      expect(modelDir.existsSync(), isFalse);
    });
  });

  group('强调色预设迁移', () {
    late MemoryKVStorage storage;
    const preset = 'themeAccent';

    setUp(() => storage = MemoryKVStorage());

    for (final (mode, color, expected) in <(int?, int?, String)>[
      (0, 0xFFFF0000, 'gray'),
      (1, 0xFFFF0000, 'gray'),
      // RGB distance would pick gray for this seed. OKLab picks gold.
      (2, 0xFF777777, 'gold'),
      (2, 0xFF8D8D8D, 'gray'),
      (2, null, 'indigo'),
      (null, 0xFFFF0000, 'gray'),
    ]) {
      test('mode=$mode color=$color → $expected', () {
        if (mode != null) storage.set('themeAccentMode', mode);
        if (color != null) storage.set('themeAccentColor', color);
        VersionMigrator.migrateThemeAccent(storage);
        expect(storage.data, {preset: expected});
        VersionMigrator.migrateThemeAccent(storage);
        expect(storage.data, {preset: expected});
      });
    }

    test('缺少旧键时使用默认预设，无需写入', () {
      VersionMigrator.migrateThemeAccent(storage);
      expect(storage.data, isEmpty);
      expect(MoodiaryKVs.themeAccent.defaultValue, 'gray');
    });

    test('迁移中断后保留已写入的预设，并清理残余旧键', () {
      storage.set(preset, 'indigo');
      storage.set('themeAccentColor', 0xFF777777);
      VersionMigrator.migrateThemeAccent(storage);
      expect(storage.data, {preset: 'indigo'});
    });

    test('写入静默失败时保留两个旧键，成功重试后才清理', () {
      final storage = _UnreliableStorage()
        ..set('themeAccentMode', 2)
        ..set('themeAccentColor', 0xFF777777);

      VersionMigrator.migrateThemeAccent(storage);
      expect(storage.get<String>(preset), isNull);
      expect(storage.get<int>('themeAccentMode'), 2);
      expect(storage.get<int>('themeAccentColor'), 0xFF777777);

      storage.failPresetWrites = false;
      VersionMigrator.migrateThemeAccent(storage);
      expect(storage.get<String>(preset), 'gold');
      expect(storage.get<int>('themeAccentMode'), isNull);
      expect(storage.get<int>('themeAccentColor'), isNull);
    });

    test('当前版本没有变化时 apply 仍迁移旧键', () async {
      storage.set(MoodiaryKVs.appVersion.name, '2.10.0');
      storage.set('themeAccentMode', 1);
      await VersionMigrator.apply(currentVersion: '2.10.0', storage: storage);
      expect(storage.get<String>(preset), 'gray');
      expect(storage.data.containsKey('themeAccentMode'), isFalse);
    });
  });

  group('内容 schema v2 闸门', () {
    setUp(() {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
    });

    test(
      'older versions still reset the custom font and automatic sync',
      () async {
        MoodiaryKVs.appVersion.set('2.6.2');
        MoodiaryKVs.customFont.set('Old');
        MoodiaryKVs.autoSync.set(true);
        await VersionMigrator.apply(currentVersion: '2.10.0');
        expect(MoodiaryKVs.customFont.get(), '');
        expect(MoodiaryKVs.autoSync.get(), isFalse);
        expect(MoodiaryKVs.appVersion.get(), '2.10.0');
      },
    );

    test('全新安装直接视为已升级', () async {
      await VersionMigrator.apply(currentVersion: '2.9.0+120');
      expect(MoodiaryKVs.contentSchemaV2.get(), isTrue);
      expect(MoodiaryKVs.searchIndexBackfilled.get(), isTrue);
      expect(MoodiaryKVs.appVersion.get(), '2.9.0+120');
    });

    test('老用户升级不动标志，留给迁移页', () async {
      MoodiaryKVs.appVersion.set('2.8.2+96');
      await VersionMigrator.apply(currentVersion: '2.9.0+120');
      expect(MoodiaryKVs.contentSchemaV2.get(), isFalse);
      expect(MoodiaryKVs.appVersion.get(), '2.9.0+120');
    });
  });
}

class _UnreliableStorage extends IKVStorage {
  final _storage = MemoryKVStorage();
  bool failPresetWrites = true;

  @override
  Future<void> init() => _storage.init();

  @override
  T? get<T extends Object>(String key) => _storage.get<T>(key);

  @override
  void set<T extends Object>(String key, T value) {
    if (!failPresetWrites || key != MoodiaryKVs.themeAccent.name) {
      _storage.set(key, value);
    }
    super.set(key, value);
  }

  @override
  void remove(String key) {
    _storage.remove(key);
    super.remove(key);
  }
}
