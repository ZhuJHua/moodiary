import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_local_ai/moodiary_local_ai.dart';
import 'package:moodiary_migration/moodiary_migration.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _Directories extends PathProviderPlatform {
  _Directories(this.root);
  final Directory root;

  @override
  Future<String> getApplicationSupportPath() async => '${root.path}/support';

  @override
  Future<String> getApplicationCachePath() async => '${root.path}/cache';
}

class _Embedder implements SemanticEmbedder {
  @override
  String get modelId => 'fake';
  @override
  int get dim => 2;
  @override
  Future<void> cancel() async {}
  @override
  Future<Float32List> embedQuery(
    String text, {
    InferenceRequest? request,
  }) async => Float32List.fromList(text.contains('edited') ? [1, 0] : [0, 1]);
  @override
  Future<List<Float32List>> embedPassages(List<String> texts) =>
      Future.wait(texts.map(embedQuery));
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    PackageInfo.setMockInitialValues(
      appName: 'Moodiary',
      packageName: 'moodiary',
      version: '3.0.0',
      buildNumber: '100',
      buildSignature: '',
    );
  });
  setUp(() {
    final root = Directory.systemTemp.createTempSync('semantic-reset-');
    final paths = PathProviderPlatform.instance;
    final preferences = SharedPreferencesAsyncPlatform.instance;
    PathProviderPlatform.instance = _Directories(root);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    KVStore.installForTesting(MemoryKVStorage());
    SecureKVStore.installForTesting(MemorySecureKVStorage());
    addTearDown(() async {
      PathProviderPlatform.instance = paths;
      SharedPreferencesAsyncPlatform.instance = preferences;
      KVStore.resetForTesting();
      SecureKVStore.resetForTesting();
      PlatformService.resetForTesting();
      await root.delete(recursive: true);
    });
  });

  test('desktop reindexes edits after reset', () async {
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        startupContributionsProvider.overrideWithValue([
          localAiStartupContribution,
        ]),
        mlPortProvider.overrideWithValue(MlPort(embedder: _Embedder())),
        moodiaryDatabaseAsyncProvider.overrideWith((ref) async {
          final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
          ref.onDispose(() => unawaited(db.close()));
          return db;
        }),
      ],
    );
    final ref = container.read(Provider<Ref>((ref) => ref));
    localAiStartupContribution.onBoot!(ref);
    await bootstrapPlatform(ref);
    Future<MoodiaryDatabase> start() async {
      final db = await ref.read(moodiaryDatabaseAsyncProvider.future);
      await ref
          .read(startupMigrationCoordinatorProvider)
          .startData(() => resumeDataStartup(ref));
      final diary = Diary.empty(type: .markdown).copyWith(content: 'original');
      await ref.read(diaryRepositoryProvider).insertADiary(diary);
      binding.handleBeginFrame(Duration.zero);
      binding.handleDrawFrame();
      await db
          .select(db.diaryChunks)
          .watch()
          .firstWhere((rows) => rows.isNotEmpty);
      return db;
    }

    await start();
    await resetAllData(ref);
    final db = await start();
    final index = ref.read(embedIndexServiceProvider)!;
    final diaries = ref.read(diaryRepositoryProvider);
    final diary = (await diaries.searchDiaries(query: 'original')).single.diary;
    await diaries.updateADiary(newDiary: diary.copyWith(content: 'edited'));
    expect(await db.select(db.embedQueue).get(), hasLength(1));
    expect(await index.drain(), 1);
    expect(
      (await index.search(
        DiarySearchQuery(diaries, 'edited'),
        limit: 1,
      ))!.single.distance,
      closeTo(0, 0.001),
    );
  });
}
