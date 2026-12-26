import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_local_ai/src/models/inference.dart';
import 'package:moodiary_local_ai/src/models/inference_request.dart';
import 'package:moodiary_local_ai/src/models/model_store.dart';
import 'package:moodiary_local_ai/src/search/embed_index_service.dart';
import 'package:moodiary_local_ai/src/search/semantic_providers.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:sqlite3_vec/sqlite3_vec.dart';

final class FakeEmbedder implements SemanticEmbedder {
  final started = Completer<void>();
  Completer<void>? pause;
  Object? error;

  static const markers = ['旅行', '工作', '美食', '天气'];

  int embeddedPassages = 0;
  final batches = <List<String>>[];

  @override
  String modelId = 'fake';

  @override
  int dim = markers.length;

  static Float32List vecOf(String text) {
    final v = Float32List(markers.length);
    for (var i = 0; i < markers.length; i++) {
      v[i] = text.contains(markers[i]) ? 1.0 : 0.05 * (i + 1);
    }
    final norm = sqrt(v.fold<double>(0, (acc, x) => acc + x * x));
    for (var i = 0; i < v.length; i++) {
      v[i] /= norm;
    }
    return v;
  }

  @override
  Future<List<Float32List>> embedPassages(
    List<String> texts, {
    InferenceRequest? request,
  }) async {
    request?.bind(() => pause?.complete());
    batches.add(List.of(texts));
    embeddedPassages += texts.length;
    if (error case final err?) throw err;
    if (!started.isCompleted) started.complete();
    await pause?.future;
    return [for (final t in texts) vecOf(t)];
  }

  @override
  Future<Float32List> embedQuery(
    String text, {
    InferenceRequest? request,
  }) async => vecOf(text);
}

Diary makeDiary(String id, String text, {bool show = true}) => Diary(
  id: id,
  categoryId: null,
  content: text,
  contentText: text,
  time: DateTime.utc(2026, 1, 1),
  lastModified: DateTime.utc(2026, 1, 1),
  show: show,
  mood: null,
  imageName: const [],
  audioName: const [],
  videoName: const [],
  type: 'tiptap',
);

void main() {
  late MoodiaryDatabase db;
  late DiaryRepository repo;
  late FakeEmbedder embedder;
  late EmbedIndexService index;
  late OpenDiaryRegistry openDiaries;

  setUpAll(() {
    loadSqliteVec();
    db = MoodiaryDatabase.forTesting(
      NativeDatabase.memory(
        setup: (raw) => raw.execute('PRAGMA foreign_keys = ON'),
      ),
    );
    addTearDown(db.close);
    repo = DiaryRepository(db);
  });

  setUp(() async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    await db.clearAll();
    embedder = FakeEmbedder();
    openDiaries = OpenDiaryRegistry();
    addTearDown(openDiaries.dispose);
    index = EmbedIndexService(db, embedder, openDiaries);
    await index.drain();
  });

  Future<List<SemanticHit>> search(String text, {int limit = 5}) async =>
      (await index.search(DiarySearchQuery(repo, text), limit: limit))!;

  Future<int> queueCount() async =>
      (await db.select(db.embedQueue).get()).length;

  Future<int> chunkCount() async =>
      (await db.select(db.diaryChunks).get()).length;

  Future<int> vecCount() async =>
      (await db
              .customSelect('SELECT COUNT(*) AS c FROM vec_diary_chunks')
              .getSingle())
          .read<int>('c');

  test(
    'coverage excludes queued vectors and distinguishes partial from empty',
    () async {
      await repo.insertADiary(makeDiary('first', 'one'));
      await index.drain();
      expect(await index.coverage(), (usable: true, complete: true));
      await repo.insertADiary(makeDiary('second', 'two'));
      expect(await index.coverage(), (usable: true, complete: false));
      await repo.updateADiary(newDiary: makeDiary('first', 'changed'));
      expect(await index.coverage(), (usable: false, complete: false));
    },
  );
  test('写入入队，排空建块与向量，二次排空幂等跳过', () async {
    await repo.insertADiary(makeDiary('d1', '今天去旅行了'));
    await repo.insertADiary(makeDiary('d2', '今天在工作'));
    expect(await queueCount(), 2);

    expect(await index.drain(), 2);
    expect(await queueCount(), 0);
    expect(await chunkCount(), 2);
    expect(await vecCount(), 2);

    final embedded = embedder.embeddedPassages;
    await repo.updateADiary(newDiary: makeDiary('d1', '今天去旅行了'));
    expect(await index.drain(), 1);
    expect(embedder.embeddedPassages, embedded);
  });

  test('排空跳过编辑中的日记，结束编辑后处理最新内容', () async {
    await repo.insertADiary(makeDiary('open', '旅行'));
    await repo.insertADiary(makeDiary('closed', '工作'));
    openDiaries.setEditing('open', editing: true);

    expect(await index.drain(), 1);
    expect((await db.select(db.diaryChunks).get()).map((c) => c.diaryId), [
      'closed',
    ]);
    expect((await db.select(db.embedQueue).get()).single.diaryId, 'open');
    expect(await index.drain().timeout(const Duration(seconds: 1)), 0);
    final embedded = embedder.embeddedPassages;

    await repo.updateADiary(newDiary: makeDiary('open', '美食'));
    expect(await index.drain(), 0);
    expect(embedder.embeddedPassages, embedded);
    openDiaries.setEditing('open', editing: false);

    expect(await index.drain(), 1);
    expect(await queueCount(), 0);
    expect((await search('美食', limit: 1)).single.diaryId, 'open');
  });

  test('只读打开的日记照常排空', () async {
    openDiaries.open('open');
    await repo.insertADiary(makeDiary('open', '旅行'));

    expect(await index.drain(), 1);
    expect(await queueCount(), 0);
  });

  test('重建索引仍保留编辑中日记的队列项', () async {
    await repo.insertADiary(makeDiary('open', '旅行'));
    await index.drain();
    openDiaries.setEditing('open', editing: true);

    MoodiaryKVs.embeddingIndexIdentity.remove();
    expect(await index.drain(), 0);
    expect(await queueCount(), 1);
    expect(await chunkCount(), 0);
    openDiaries.setEditing('open', editing: false);
    expect(await index.drain(), 1);
    expect(await queueCount(), 0);
  });

  test('内容变化触发重嵌，摘录偏移指向命中分块', () async {
    final firstParagraph = '工作${'。' * 800}';
    await repo.insertADiary(makeDiary('d1', '$firstParagraph\n\n第二段说的是旅行的事'));
    await index.drain();
    final hit = (await search('旅行', limit: 1)).single;
    expect(hit.diaryId, 'd1');
    expect(hit.startOff, greaterThan(0));
    final diary = (await repo.getDiaryByBusinessId('d1'))!;
    expect(
      diary.contentText.substring(hit.startOff, hit.startOff + hit.len),
      contains('旅行'),
    );
  });

  test('媒体重命名更新向量索引，语义搜索使用新名称', () async {
    await repo.insertADiary(
      makeDiary('recording', '').copyWith(
        content: jsonEncode({
          'type': 'doc',
          'attrs': {'v': 2},
          'content': [
            {
              'type': 'audio',
              'attrs': {'src': 'audio-1.m4a', 'name': '工作'},
            },
          ],
        }),
        audioName: const ['audio-1.m4a'],
      ),
    );
    await repo.insertADiary(makeDiary('other', '美食'));
    await index.drain();
    final embedded = embedder.embeddedPassages;

    expect(await repo.renameMedia(.audio, 'audio-1.m4a', '旅行'), 1);
    expect(await index.drain(), 1);
    expect(embedder.embeddedPassages, greaterThan(embedded));
    expect((await search('旅行', limit: 1)).single.diaryId, 'recording');
  });

  test('硬删除由排空回收孤儿分块与向量', () async {
    await repo.insertADiary(makeDiary('d1', '旅行日记'));
    await index.drain();
    expect(await chunkCount(), 1);

    await repo.deleteDiariesByIds(['d1']);
    expect(await queueCount(), 1);
    await index.drain();
    expect(await chunkCount(), 0);
    expect(await vecCount(), 0);
    expect(await search('旅行'), isEmpty);
  });

  test(
    'writes skip the queue until an index exists, then outlast the model',
    () async {
      MoodiaryKVs.embeddingIndexIdentity.remove();
      final container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [
          moodiaryDatabaseProvider.overrideWithValue(db),
          mlPortProvider.overrideWithValue(MlPort.unavailable),
        ],
      );
      final diaries = container.read(diaryRepositoryProvider);
      expect(container.read(embedQueueWatcherProvider), isNull);
      expect(container.read(embedIndexServiceProvider), isNull);
      await diaries.insertDiaries([
        makeDiary('imported', '工作'),
      ], fromSync: true);
      await diaries.insertADiary(makeDiary('local', '天气'));
      await diaries.updateADiary(newDiary: makeDiary('local', '旅行'));
      await diaries.insertADiary(makeDiary('deleted', '旅行'));
      await diaries.deleteDiariesByIds(['deleted']);
      expect(await queueCount(), 0);
      expect(
        (await diaries.searchDiaries(query: '旅行')).single.diary.id,
        'local',
      );
      container.updateOverrides([
        moodiaryDatabaseProvider.overrideWithValue(db),
        mlPortProvider.overrideWithValue(MlPort(embedder: embedder)),
      ]);
      final watcher = container.read(embedQueueWatcherProvider)!..start();
      final index = container.read(embedIndexServiceProvider)!;
      expect(await index.drain(), 2);
      expect(await vecCount(), 2);
      expect((await search('旅行')).first.diaryId, 'local');
      await diaries.insertADiary(makeDiary('next', '美食'));
      expect(await queueCount(), 1);
      await watcher.dispose();
      await diaries.insertADiary(makeDiary('later', '工作'));
      expect(await queueCount(), 2);
      expect(await index.drain(), 2);
      expect(await vecCount(), 4);
    },
  );

  test(
    'changing model identity forces reindexing even at the same dimension',
    () async {
      await repo.insertADiary(makeDiary('d', '美食'));
      expect(await index.drain(), 1);
      expect(await index.drain(), 0);
      final replacement = FakeEmbedder()..modelId = 'replacement';
      final next = EmbedIndexService(db, replacement, openDiaries);
      expect(await next.drain(), 1);
      expect(replacement.embeddedPassages, 1);
      expect(await vecCount(), 1);
    },
  );

  test('dispose cancels an in-flight batch without committing it', () async {
    await repo.insertADiary(makeDiary('d1', '旅行'));
    embedder.pause = Completer<void>();
    final pending = index.drain();
    await embedder.started.future;
    await index.dispose();
    await pending;
    expect(embedder.pause!.isCompleted, isTrue);
    expect(await queueCount(), 1);
    expect(await chunkCount(), 0);
    expect(await vecCount(), 0);
  });

  test('filters precede KNN and empty sets return no neighbours', () async {
    final ids = await TagRepository(db).ensureTags(['Travel']);
    final target = makeDiary(
      'target',
      '旅行工作',
    ).copyWith(tagIds: ids, categoryId: 'c', placeId: 'p');
    await repo.insertDiaries([
      for (var i = 0; i < 100; i++)
        makeDiary('near$i', '旅行').copyWith(categoryId: 'c', placeId: 'p'),
      target,
      target.copyWith(id: 'other-place', placeId: 'elsewhere', content: '旅行'),
      target.copyWith(
        id: 'other-category',
        categoryId: 'elsewhere',
        content: '旅行',
      ),
      target.copyWith(id: 'old', time: DateTime.utc(2025), content: '旅行'),
      target.copyWith(id: 'late', time: DateTime.utc(2026, 2), content: '旅行'),
    ]);
    await index.drain();
    final hits = await index.search(
      DiarySearchQuery(
        repo,
        '旅行',
        DiarySearchFilter(
          tagName: 'Travel',
          placeId: 'p',
          categoryId: 'c',
          start: DateTime.utc(2026),
          endExclusive: DateTime.utc(2026, 2),
        ),
      ),
      limit: 1,
    );
    expect(hits!.single.diaryId, 'target');
    expect(
      await index.search(
        DiarySearchQuery(
          repo,
          '旅行',
          const DiarySearchFilter(tagName: 'Unknown'),
        ),
        limit: 1,
      ),
      isEmpty,
    );
  });

  test(
    'an arbitrarily long diary gets one vote and moved blocks retain vectors',
    () async {
      final travel = '旅行${'a' * 698}';
      final work = '工作${'b' * 698}';
      await repo.insertDiaries([
        makeDiary('long', travel * 40),
        makeDiary('other', work),
      ]);
      await index.drain();
      expect((await search('旅行', limit: 2)).map((h) => h.diaryId), [
        'long',
        'other',
      ]);
      final before = embedder.embeddedPassages;
      await repo.updateADiary(newDiary: makeDiary('long', work + travel * 40));
      await index.drain();
      expect(embedder.embeddedPassages, before + 1);
      final afterPrepend = embedder.embeddedPassages;
      await repo.updateADiary(newDiary: makeDiary('long', travel * 40 + work));
      await index.drain();
      expect(embedder.embeddedPassages, afterPrepend + 2);
      final last = (await db.select(db.diaryChunks).get()).singleWhere(
        (c) => c.seq == 40,
      );
      expect(last.startOff, 28000);
      expect(await vecCount(), 42);
      final hit = (await search(
        '工作',
        limit: 2,
      )).singleWhere((h) => h.diaryId == 'long');
      expect(hit.startOff, greaterThanOrEqualTo(27300));
    },
  );

  test(
    'an old embedding cannot consume a newer edit or overwrite a later drain',
    () async {
      await repo.insertADiary(makeDiary('d', '工作'));
      embedder.pause = Completer<void>();
      final drain = index.drain();
      await embedder.started.future;
      await repo.updateADiary(newDiary: makeDiary('d', '旅行'));
      final newer = (await db.select(db.embedQueue).get()).single;
      embedder.pause!.complete();
      await drain;
      expect((await db.select(db.embedQueue).get()).single, newer);
      expect(await vecCount(), 0);
      final second = FakeEmbedder()..pause = Completer<void>();
      final old = EmbedIndexService(db, second, openDiaries).drain();
      await second.started.future;
      await repo.updateADiary(newDiary: makeDiary('d', '美食'));
      await index.drain();
      second.pause!.complete();
      await old;
      expect((await search('美食')).single.distance, closeTo(0, 1e-5));
      expect(await queueCount(), 0);
      expect(await vecCount(), 1);
    },
  );

  for (final hide in [false, true]) {
    test(
      'removal during embedding purges old and in-flight vectors (hide=$hide)',
      () async {
        await repo.insertADiary(makeDiary('d', '旅行'));
        await index.drain();
        final updated = makeDiary('d', '工作');
        await repo.updateADiary(newDiary: updated);
        final blocked = FakeEmbedder()..pause = Completer<void>();
        final drain = EmbedIndexService(db, blocked, openDiaries).drain();
        await blocked.started.future;
        if (hide) {
          await repo.setVisibility(updated, show: false);
        } else {
          await repo.deleteDiariesByIds(['d']);
        }
        blocked.pause!.complete();
        await drain;
        expect(await vecCount(), 0);
        expect(await chunkCount(), 0);
        await index.drain();
        expect(await queueCount(), 0);
        if (hide) {
          await repo.setVisibility(updated, show: true);
          await index.drain();
          expect(await vecCount(), 1);
        }
      },
    );
  }

  test(
    'cancellation or OOM aborts drain without 1-by-1 retry and keeps queue',
    () async {
      await repo.insertDiaries([makeDiary('a', '工作'), makeDiary('b', '旅行')]);
      for (final err in [InferenceCancelled(), InferenceOutOfMemory()]) {
        embedder.batches.clear();
        embedder.error = err;
        expect(await index.drain(), 0);
        expect(embedder.batches, hasLength(1));
        expect(await queueCount(), 2);
      }
      embedder.error = null;
      expect(await index.drain(), 2);
      expect(await vecCount(), 2);
    },
  );

  test('metadata header enriches embedded passages while offsets stay in contentText', () async {
    final categories = CategoryRepository(db);
    final tags = TagRepository(db);
    final category = Category.create(categoryName: '旅行');
    await categories.insertACategory(category);
    final tagIds = await tags.ensureTags(['京都', '徒步']);
    final time = DateTime(2026, 3, 15, 9, 30).toUtc();
    const body = '今天在鸭川散步';
    await repo.insertADiary(
      makeDiary(
        'd1',
        body,
      ).copyWith(time: time, categoryId: category.id, tagIds: tagIds),
    );
    embedder.batches.clear();
    expect(await index.drain(), 1);
    expect(embedder.batches.single.single, '2026-03-15 · 旅行 · #京都 #徒步\n$body');
    final hit = (await search('旅行', limit: 1)).single;
    expect(hit.diaryId, 'd1');
    expect(hit.startOff, 0);
    expect(hit.len, body.length);
    expect(body.substring(hit.startOff, hit.startOff + hit.len), body);

    // Metadata-only edits change textHash and trigger re-embedding.
    final newTags = await tags.ensureTags(['美食']);
    await repo.updateADiary(
      newDiary: makeDiary(
        'd1',
        body,
      ).copyWith(time: time, categoryId: category.id, tagIds: newTags),
    );
    embedder.batches.clear();
    expect(await index.drain(), 1);
    expect(embedder.batches.single.single, '2026-03-15 · 旅行 · #美食\n$body');

    // Category rename & delete enqueue affected diaries and refresh vectors.
    await categories.insertACategory(category.copyWith(categoryName: '随笔'));
    expect(await queueCount(), 1);
    embedder.batches.clear();
    expect(await index.drain(), 1);
    expect(embedder.batches.single.single, '2026-03-15 · 随笔 · #美食\n$body');

    expect(await categories.deleteACategory(category.id), isTrue);
    expect(await queueCount(), 1);
    embedder.batches.clear();
    expect(await index.drain(), 1);
    expect(embedder.batches.single.single, '2026-03-15 · #美食\n$body');

    // Tag rename & delete enqueue affected diaries and refresh vectors.
    expect(await tags.renameTag('美食', '探店'), 1);
    expect(await queueCount(), 1);
    embedder.batches.clear();
    expect(await index.drain(), 1);
    expect(embedder.batches.single.single, '2026-03-15 · #探店\n$body');

    expect(await tags.deleteTag('探店'), 1);
    expect(await queueCount(), 1);
    embedder.batches.clear();
    expect(await index.drain(), 1);
    expect(embedder.batches.single.single, '2026-03-15\n$body');
  });

  test('long metadata header is capped surrogate-safely so 800-char body fits within 960 scalars', () async {
    final tags = TagRepository(db);
    final longTagIds = await tags.ensureTags([
      for (var i = 0; i < 25; i++) '标签😀名称很长$i',
    ]);
    final body = '${'正' * 789}END_MARKER!';
    expect(body.length, 800);
    await repo.insertADiary(
      makeDiary('long-meta', body).copyWith(tagIds: longTagIds),
    );
    embedder.batches.clear();
    expect(await index.drain(), 1);
    final passage = embedder.batches.single.single;
    final header = passage.split('\n').first;
    expect(header.length, lessThanOrEqualTo(150));
    expect(passage.runes.length, lessThanOrEqualTo(960));
    expect(passage, endsWith('END_MARKER!'));
  });

  test('IndexMode.skip re-queues date, category, and tag edits while skipping mood-only saves', () async {
    final categories = CategoryRepository(db);
    final tags = TagRepository(db);
    final work = Category.create(categoryName: '工作');
    await categories.insertACategory(work);
    final tagA = await tags.ensureTags(['专注']);
    final base = makeDiary(
      'skip-meta',
      '正文未改动',
    ).copyWith(time: DateTime(2026, 4, 1, 10).toUtc());
    await repo.insertDiaries([base], index: .skip);
    expect(await queueCount(), 1);
    expect(await index.drain(), 1);

    // Mood-only save with IndexMode.skip does NOT re-queue.
    await repo.updateADiary(
      newDiary: base.copyWith(mood: .good),
      index: .skip,
    );
    expect(await queueCount(), 0);

    // Date-only save with IndexMode.skip re-queues and updates header.
    final dated = base.copyWith(time: DateTime(2026, 4, 2, 10).toUtc());
    await repo.updateADiary(newDiary: dated, index: .skip);
    expect(await queueCount(), 1);
    embedder.batches.clear();
    expect(await index.drain(), 1);
    expect(embedder.batches.single.single, '2026-04-02\n正文未改动');

    // Category-only save with IndexMode.skip re-queues and updates header.
    final categorized = dated.copyWith(categoryId: work.id);
    await repo.updateADiary(newDiary: categorized, index: .skip);
    expect(await queueCount(), 1);
    embedder.batches.clear();
    expect(await index.drain(), 1);
    expect(embedder.batches.single.single, '2026-04-02 · 工作\n正文未改动');

    // Tag-only save with IndexMode.skip re-queues and updates header.
    final tagged = categorized.copyWith(tagIds: tagA);
    await repo.updateADiary(newDiary: tagged, index: .skip);
    expect(await queueCount(), 1);
    embedder.batches.clear();
    expect(await index.drain(), 1);
    expect(embedder.batches.single.single, '2026-04-02 · 工作 · #专注\n正文未改动');
  });

  test(
    'queued diaries batch missing chunks across diaries into one embed call',
    () async {
      await repo.insertDiaries([
        for (var i = 0; i < 10; i++) makeDiary('d$i', '旅行笔记 $i'),
      ]);
      embedder.batches.clear();
      expect(await index.drain(), 10);
      expect(embedder.batches, hasLength(1));
      expect(embedder.batches.single, hasLength(10));
      expect(await queueCount(), 0);
      expect(await vecCount(), 10);
    },
  );
}
