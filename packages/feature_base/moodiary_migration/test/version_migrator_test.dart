import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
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

  group('merge 在 2.9.1 及以上是纯 no-op', () {
    test('正式版与 beta 版都直接返回', () async {
      await VersionMigrator.merge(lastAppVersion: '2.9.1+120');
      await VersionMigrator.merge(lastAppVersion: '2.9.1-beta+120');
      await VersionMigrator.merge(lastAppVersion: '2.10.0+130');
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

  group('2.9.1：清理已下线的心情推荐模型', () {
    const moodFiles = [
      'qwen3-0.6b-int8.onnx',
      'qwen3-0.6b-int8.tokenizer.json',
      'qwen3-0.6b-int8.onnx.part',
      'qwen3-0.6b-int8.tokenizer.json.part',
    ];
    const embeddingFile = 'qwen3-embedding-0.6b-int8.onnx';
    late MemoryKVStorage kv;
    late Directory modelDir;

    File modelFile(String name) => File(AppFiles.getRealPath('model', name));

    setUp(() {
      kv = MemoryKVStorage();
      KVStore.installForTesting(kv);
      addTearDown(KVStore.resetForTesting);
      modelDir = Directory(AppFiles.getRealPath('model', ''))..createSync();
      for (final name in [...moodFiles, embeddingFile]) {
        modelFile(name).writeAsStringSync(name);
      }
      kv.set<String>('moodLlmModelId', 'qwen3-0.6b-int8');
    });

    tearDown(() async {
      if (modelDir.existsSync()) modelDir.deleteSync(recursive: true);
    });

    test('2.9.0 升级删除模型、分片和旧键，保留 embedding 模型', () async {
      await VersionMigrator.merge(lastAppVersion: '2.9.0+119');

      for (final name in moodFiles) {
        expect(modelFile(name).existsSync(), isFalse, reason: name);
      }
      expect(kv.data.containsKey('moodLlmModelId'), isFalse);
      expect(modelFile(embeddingFile).readAsStringSync(), embeddingFile);
    });

    test('模型目录不存在也能清理旧键，重复执行不报错', () async {
      modelDir.deleteSync(recursive: true);
      await VersionMigrator.merge(lastAppVersion: '2.9.0+119');
      await VersionMigrator.merge(lastAppVersion: '2.9.0+119');

      expect(kv.data.containsKey('moodLlmModelId'), isFalse);
      expect(modelDir.existsSync(), isFalse);
    });

    for (final version in ['2.9.1+120', '2.10.0+130']) {
      test('$version 保留模型文件和旧键', () async {
        await VersionMigrator.merge(lastAppVersion: version);

        for (final name in [...moodFiles, embeddingFile]) {
          expect(modelFile(name).readAsStringSync(), name);
        }
        expect(kv.get<String>('moodLlmModelId'), 'qwen3-0.6b-int8');
      });
    }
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
