import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/application/search_controller.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';

class _Semantic extends Fake implements SemanticSearch {
  final queries = <String>[], cancelled = <String>[];
  List<String> ids = [];
  Completer<void>? pause;

  @override
  RelatedRun related(DiarySearchQuery query) {
    queries.add(query.text);
    return (result: _find(query), cancel: () => cancelled.add(query.text));
  }

  Future<List<DiarySearchHit>> _find(DiarySearchQuery query) async {
    await pause?.future;
    final found = {
      for (final diary in await query.diaries.getDiariesByIds(ids))
        diary.id: diary,
    };
    return [
      for (final id in ids) DiarySearchHit(diary: found[id]!, excerpt: ''),
    ];
  }
}

void main() {
  late ProviderContainer container;
  late _Semantic semantic;
  DiarySearchState state() => container.read(diarySearchControllerProvider);
  late MoodiaryDatabase db;
  Future<void> waitFor(bool Function(DiarySearchState) ready) async {
    final done = Completer<void>();
    final subscription = container.listen(diarySearchControllerProvider, (
      _,
      next,
    ) {
      if (ready(next) && !done.isCompleted) done.complete();
    }, fireImmediately: true);
    try {
      await done.future.timeout(const Duration(seconds: 5));
    } finally {
      subscription.close();
    }
  }

  setUp(() async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    semantic = _Semantic();
    db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await db.customStatement('PRAGMA foreign_keys = ON');
    final repository = DiaryRepository(db);
    final tag = Tag.legacy('Travel');
    await TagRepository(db).insertATag(tag);
    await repository.insertDiaries([
      for (var i = 0; i < 40; i++)
        Diary.create(
          content: TiptapContent.wrapPlainText('今天吃了一个苹果'),
          contentText: '今天吃了一个苹果',
          mood: null,
          imageName: const [],
          audioName: const [],
          videoName: const [],
          tagIds: i < 35 ? [tag.id] : [],
          type: .tiptap,
        ),
    ]);
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        diaryRepositoryProvider.overrideWithValue(repository),
        semanticSearchProvider.overrideWithValue(semantic),
      ],
    );
    container.listen(diarySearchControllerProvider, (_, _) {});
  });

  test(
    'date and place browsing use the same filters for counts and pages',
    () async {
      final place = Place.create(name: 'Harbour', latitude: 1, longitude: 2);
      final repo = container.read(diaryRepositoryProvider);
      final places = PlaceRepository(db, repo);
      addTearDown(places.dispose);
      await places.insertAPlace(place);
      await repo.insertADiary(
        Diary.empty(type: .tiptap).copyWith(
          placeId: place.id,
          contentText: '苹果',
          content: TiptapContent.wrapPlainText('苹果'),
        ),
      );
      final controller = container.read(diarySearchControllerProvider.notifier);
      await controller.browse(datePreset: .last30Days);
      expect(container.read(diarySearchControllerProvider).totalCount, 41);
      await controller.loadMore();
      expect(
        container.read(diarySearchControllerProvider).results,
        hasLength(41),
      );
      await controller.setPlace(place.id);
      expect(container.read(diarySearchControllerProvider).totalCount, 1);
      await controller.search('苹果');
      expect(
        container
            .read(diarySearchControllerProvider)
            .results
            .single
            .diary
            .placeId,
        place.id,
      );
      await controller.resetFilters();
      expect(container.read(diarySearchControllerProvider).totalCount, 41);
    },
  );

  test('custom same-day searches stop at the next local midnight', () async {
    final repository = container.read(diaryRepositoryProvider);
    final controller = container.read(diarySearchControllerProvider.notifier);
    await controller.search('苹果');
    for (final day in [DateTime(2024, 3, 10), DateTime(2024, 11, 3)]) {
      final next = DateTime(day.year, day.month, day.day + 1);
      for (final instant in [
        day.subtract(const Duration(minutes: 1)),
        day,
        next.subtract(const Duration(minutes: 1)),
        next,
      ]) {
        await repository.insertADiary(
          Diary.empty(type: .tiptap).copyWith(
            time: instant,
            contentText: '苹果',
            content: TiptapContent.wrapPlainText('苹果'),
          ),
        );
      }
      await controller.setCustomRange(day, day);
      final state = container.read(diarySearchControllerProvider);
      expect(
        state.results.map((hit) => hit.diary.time.toLocal()),
        unorderedEquals([day, next.subtract(const Duration(minutes: 1))]),
      );
      expect((state.customStart, state.customEnd), (day, day));
    }
  });

  test('换查询会作废在途的 loadMore，不会把分页卡死', () async {
    final controller = container.read(diarySearchControllerProvider.notifier);
    await controller.search('苹果');
    expect(container.read(diarySearchControllerProvider).totalCount, 40);
    expect(container.read(diarySearchControllerProvider).hasMore, isTrue);

    final pending = controller.loadMore();
    await controller.search('苹果');
    await pending;

    final state = container.read(diarySearchControllerProvider);
    expect(state.isLoadingMore, isFalse, reason: '过期的 loadMore 不清标志');
    expect(state.results, hasLength(30));

    await controller.loadMore();
    expect(
      container.read(diarySearchControllerProvider).results,
      hasLength(40),
    );
  });

  test(
    'tag-only pagination retains the filter and drops stale pages',
    () async {
      final controller = container.read(diarySearchControllerProvider.notifier);
      await controller.setTag('Travel');
      expect(container.read(diarySearchControllerProvider).totalCount, 35);
      expect(
        container.read(diarySearchControllerProvider).results,
        hasLength(30),
      );
      await controller.loadMore();
      final results = container.read(diarySearchControllerProvider).results;
      expect(results, hasLength(35));
      expect(
        results.every(
          (hit) => hit.diary.tagIds.contains(Tag.legacyId('Travel')),
        ),
        isTrue,
      );

      await controller.setTag('Travel');
      final pending = controller.loadMore();
      await controller.setTag(null);
      await pending;
      final state = container.read(diarySearchControllerProvider);
      expect(state.results, isEmpty);
      expect(state.totalCount, 0);
      expect(state.isLoadingMore, isFalse);
    },
  );
  Iterable<String> related() => state().relatedHits.map((h) => h.diary.id);

  test('related diaries stay across pages and follow the sort', () async {
    final repo = container.read(diaryRepositoryProvider);
    await repo.insertDiaries([
      for (var i = 0; i < 65; i++)
        Diary.empty(type: .markdown).copyWith(
          id: 'entry-$i',
          content: 'orchard',
          time: DateTime.utc(2026, 1, i + 1),
        ),
      for (final (id, day) in [('old', 1), ('new', 2)])
        Diary.empty(
          type: .markdown,
        ).copyWith(id: id, content: 'trees', time: DateTime.utc(2026, 1, day)),
    ]);
    semantic.ids = ['old', 'new'];
    final controller = container.read(diarySearchControllerProvider.notifier);
    await controller.search('orchard');
    expect((state().results.length, state().totalCount), (30, 65));
    await waitFor((s) => !s.findingRelated);
    expect(related(), ['old', 'new']);
    await controller.loadMore();
    await controller.loadMore();
    expect(state().results, hasLength(65));
    expect(state().hasMore, isFalse);
    await controller.setSort(.timeDesc);
    expect(related(), ['new', 'old']);
    expect(semantic.queries, ['orchard']);
  });

  test('a new query cancels the last one, browsing skips meaning', () async {
    final repo = container.read(diaryRepositoryProvider);
    await repo.insertADiary(
      Diary.empty(type: .markdown).copyWith(id: 'meaning', content: 'trees'),
    );
    semantic.ids = ['meaning'];
    semantic.pause = Completer<void>();
    final controller = container.read(diarySearchControllerProvider.notifier);
    await controller.search('old');
    expect(state().findingRelated, isTrue);
    await controller.search('苹果');
    expect(semantic.cancelled, ['old']);
    semantic.pause!.complete();
    await waitFor((s) => !s.findingRelated);
    expect(state().totalCount, 40);
    expect(related(), ['meaning']);
    await controller.browse(tagName: 'Travel');
    expect(state().related, isEmpty);
    expect(semantic.queries, ['old', '苹果']);
  });

  test('turning semantic results off removes them', () async {
    final repo = container.read(diaryRepositoryProvider);
    await repo.insertADiary(
      Diary.empty(type: .markdown).copyWith(id: 'meaning', content: 'trees'),
    );
    semantic.ids = ['meaning'];
    final controller = container.read(diarySearchControllerProvider.notifier);
    await controller.search('orchard');
    await waitFor((s) => s.related.isNotEmpty);
    MoodiaryKVs.showSemanticResults.set(false);
    await waitFor((s) => s.related.isEmpty);
  });
}
