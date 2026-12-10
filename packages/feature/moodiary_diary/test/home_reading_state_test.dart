import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';

const anchor = HomeReadingAnchor(
  sort: .timeDesc,
  diaryId: 'row-50',
  stampMicros: 50,
  leadingOffset: -12.5,
  viewMode: 4,
);

void main() {
  late MemoryKVStorage store;
  setUp(() => store = MemoryKVStorage());
  final provider = homeReadingStateControllerProvider;
  ProviderContainer session() => ProviderContainer.test(
    retry: (_, _) => null,
    overrides: [kvStorageProvider.overrideWithValue(store)],
  );
  String? raw() => store.get<String>(MoodiaryKVs.homeReadingState.name);

  test(
    'versioned codec round trips all filters and rejects invalid payloads',
    () {
      for (final filter in [
        const DiaryFilter.all(),
        const DiaryFilter.uncategorized(),
        const DiaryFilter.category('work'),
        const DiaryFilter.tag('旅途'),
      ]) {
        final saved = PersistedHomeReadingState(
          filter: filter,
          tagIds: const ['z', 'a'],
          anchor: anchor,
        );
        final restored = PersistedHomeReadingState.decode(saved.encode());
        expect(restored, saved);
        expect(restored.encode(), saved.encode());
        expect(restored.filter, filter);
        expect(
          restored.tagIds,
          filter.tagName == null ? <String>[] : ['a', 'z'],
        );
      }
      final state = HomeReadingState(
        persisted: PersistedHomeReadingState(
          filter: const .tag('trip'),
          tagIds: const ['b', 'a', 'b'],
          anchor: anchor,
        ),
        filterValidated: false,
        pendingResumeAnchor: anchor,
      );
      expect(
        state,
        HomeReadingState(
          persisted: PersistedHomeReadingState(
            filter: const .tag('trip'),
            tagIds: const ['a', 'b'],
            anchor: anchor.copyWith(),
          ),
          filterValidated: false,
          pendingResumeAnchor: anchor.copyWith(),
        ),
      );
      expect(
        state.copyWith(filterValidated: true, pendingResumeAnchor: null),
        HomeReadingState(persisted: state.persisted, filterValidated: true),
      );
      final good = jsonDecode(
        PersistedHomeReadingState(
          filter: const .tag('trip'),
          anchor: anchor,
        ).encode(),
      ) as Map;
      for (final invalid in [
        null,
        '',
        '!',
        '[]',
        '{}',
        jsonEncode({...good, 'version': 2}),
        jsonEncode({
          ...good,
          'filter': {'type': 'category', 'id': ''},
        }),
        jsonEncode({
          ...good,
          'tagIds': [42],
        }),
        for (final fields in [
          {'diaryId': ''},
          {'sort': 'unknown'},
          {'viewMode': -1},
          {'stampMicros': '50'},
          {'leadingOffset': null},
        ])
          jsonEncode({
            ...good,
            'anchor': {...good['anchor'] as Map, ...fields},
          }),
      ]) {
        expect(
          PersistedHomeReadingState.decode(invalid).encode(),
          PersistedHomeReadingState().encode(),
        );
      }
    },
  );

  test(
    'resume prompt survives cold start until explicitly consumed or dismissed',
    () {
      final first = session();
      first
          .read(homeDiaryFilterProvider.notifier)
          .select(const .category('work'));
      first.read(provider.notifier).recordReadingAnchor(anchor);
      expect(first.read(provider).pendingResumeAnchor, isNull);
      final bytes = raw();
      first.dispose();
      final second = session();
      final owner = second.read(provider.notifier);
      expect(
        second.read(homeDiaryFilterProvider),
        const DiaryFilter.category('work'),
      );
      expect(second.read(provider).filterValidated, isFalse);
      expect(second.read(provider).pendingResumeAnchor!.leadingOffset, -12.5);
      expect(raw(), bytes);
      owner.onSortChanged(.timeDesc);
      expect(owner.consumeResumePrompt()!.diaryId, anchor.diaryId);
      expect(owner.consumeResumePrompt(), isNull);
      expect(raw(), bytes);
      final third = session();
      expect(third.read(provider).pendingResumeAnchor!.viewMode, 4);
      third.read(provider.notifier).dismissResumePrompt();
      expect(PersistedHomeReadingState.decode(raw()).anchor, isNull);
      expect(third.read(provider).pendingResumeAnchor, isNull);
    },
  );

  test('filter and sort changes atomically remove an incompatible anchor', () {
    final container = session();
    final owner = container.read(provider.notifier);
    final writes = <PersistedHomeReadingState>[];
    store
        .getNotifier(MoodiaryKVs.homeReadingState.name, '')
        .addListener(() => writes.add(PersistedHomeReadingState.decode(raw())));
    owner.recordReadingAnchor(anchor);
    owner.selectFilter(const .tag('Trip'), tagIds: ['z', 'a', 'a']);
    expect(writes.length, 2);
    expect(writes.last.filter, const DiaryFilter.tag('Trip'));
    expect(writes.last.tagIds, ['a', 'z']);
    expect(writes.last.anchor, isNull);
    owner.recordReadingAnchor(anchor);
    final restored = session();
    expect(restored.read(provider).pendingResumeAnchor, isNotNull);
    restored.read(provider.notifier).onSortChanged(.timeAsc);
    expect(restored.read(provider).pendingResumeAnchor, isNull);
    expect(writes.last.anchor, isNull);
    expect(writes.last.filter, const DiaryFilter.tag('Trip'));
  });

  test(
    'duplicate tags reconcile by live name first, then sorted saved identity',
    () {
      final first = session();
      first.read(provider.notifier)
        ..selectFilter(const .tag('Trip'), tagIds: ['z', 'a'])
        ..recordReadingAnchor(anchor);
      first.dispose();
      final second = session();
      final owner = second.read(provider.notifier);
      Tag tag(String id, String name) =>
          Tag(id: id, name: name, lastModified: dbToTime(0));
      HomeFilterReconciliation reconcile(
        Map<String, Tag> tags, {
        bool reset = true,
      }) => owner.reconcileTagFilter(byId: tags, allowDestructiveReset: reset);
      expect(reconcile({}, reset: false).change, HomeFilterChange.unchanged);
      expect(second.read(provider).filterValidated, isFalse);
      expect(
        reconcile({
          'a': tag('a', 'First'),
          'z': tag('z', 'Other'),
          'b': tag('b', 'First'),
        }).newName,
        'First',
      );
      expect(second.read(provider).tagIds, ['a', 'b']);
      expect(second.read(provider).filterValidated, isTrue);
      expect(
        reconcile({'a': tag('a', 'Different'), 'b': tag('b', 'First')}).change,
        HomeFilterChange.unchanged,
      );
      expect(second.read(provider).tagIds, ['b']);
      owner.onLocalTagRenamed(
        oldName: 'First',
        newName: 'Merged',
        liveTagIdsForNewName: ['x', 'b'],
      );
      expect(
        second.read(homeDiaryFilterProvider),
        const DiaryFilter.tag('Merged'),
      );
      expect(
        second.read(provider).pendingResumeAnchor!.diaryId,
        anchor.diaryId,
      );
      expect(
        PersistedHomeReadingState.decode(raw()).anchor!.leadingOffset,
        anchor.leadingOffset,
      );
      expect(
        reconcile({'b': tag('b', 'Merged').copyWith(deleted: true)}).change,
        HomeFilterChange.deletedReset,
      );
      expect(second.read(provider).filter.isAll, isTrue);
      expect(second.read(provider).pendingResumeAnchor, isNull);
      expect(PersistedHomeReadingState.decode(raw()).anchor, isNull);
    },
  );

  test('restored category validates by id and defers destructive reset', () {
    final category = Category.create(categoryName: 'Old');
    final first = session();
    first.read(provider.notifier)
      ..selectFilter(DiaryFilter.category(category.id))
      ..recordReadingAnchor(anchor);
    final second = session();
    final owner = second.read(provider.notifier);
    owner.reconcileCategoryFilter(
      liveCategories: [],
      allowDestructiveReset: false,
    );
    expect(second.read(provider).filterValidated, isFalse);
    owner.reconcileCategoryFilter(
      liveCategories: [category.copyWith(categoryName: 'Renamed')],
      allowDestructiveReset: true,
    );
    expect(second.read(provider).filterValidated, isTrue);
    expect(second.read(provider).filter.categoryId, category.id);
    expect(second.read(provider).pendingResumeAnchor!.diaryId, anchor.diaryId);
    expect(
      owner
          .reconcileCategoryFilter(
            liveCategories: [],
            allowDestructiveReset: true,
          )
          .change,
      HomeFilterChange.deletedReset,
    );
    expect(second.read(provider).filter.isAll, isTrue);
    expect(second.read(provider).pendingResumeAnchor, isNull);
    expect(PersistedHomeReadingState.decode(raw()).anchor, isNull);
  });

  for (final filter in [
    const DiaryFilter.uncategorized(),
    const DiaryFilter.tag('Trip'),
  ]) {
    test(
      '$filter ignores unrelated catalog changes and reloads on real membership change',
      () async {
        final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
        final repo = DiaryRepository(db);
        final categories = CategoryRepository(db);
        final tags = TagRepository(db);
        addTearDown(db.close);
        addTearDown(repo.dispose);
        addTearDown(categories.dispose);
        addTearDown(tags.dispose);
        final category = Category.create(categoryName: 'Work');
        final tag = Tag.create('Trip');
        final duplicate = Tag.create('Trip');
        await tags.insertATag(tag);
        await tags.insertATag(duplicate);
        await repo.insertDiaries([
          for (var index = 0; index < 100; index++)
            Diary.empty(type: .tiptap).copyWith(
              id: 'row-$index',
              time: dbToTime(index),
              categoryId: index == 50 ? category.id : null,
              tagIds: [index == 50 ? duplicate.id : tag.id],
            ),
        ], index: .skip);
        final container = ProviderContainer.test(
          retry: (_, _) => null,
          overrides: [
            kvStorageProvider.overrideWithValue(store),
            diaryRepositoryProvider.overrideWithValue(repo),
            categoryRepositoryProvider.overrideWithValue(categories),
            tagRepositoryProvider.overrideWithValue(tags),
          ],
        );
        final list = homeDiaryControllerProvider(
          uncategorized: filter.uncategorized,
          tagName: filter.tagName,
        );
        container.listen(list, (_, _) {});
        await container.read(list.future);
        final owner = container.read(list.notifier);
        expect(await owner.jumpToAnchor(anchor), 'row-50');
        final deep = container.read(list).requireValue;
        expect(deep.hasMoreBefore, isTrue);

        if (!filter.uncategorized) {
          await tags.insertATag(Tag.create('Other'));
          await repo.updateADiary(
            newDiary: Diary.empty(type: .tiptap).copyWith(
              id: 'row-50',
              time: dbToTime(50),
              mood: .bad,
              tagIds: [duplicate.id],
            ),
            index: .skip,
          );
          await pumpEventQueue();
          final afterUnrelated = container.read(list).requireValue;
          expect(afterUnrelated.windowVersion, deep.windowVersion);
          expect(afterUnrelated.hasMoreBefore, isTrue);
          expect(
            afterUnrelated.items.firstWhere((row) => row.id == 'row-50').mood,
            DiaryMood.bad,
          );
        }

        final reloaded = Completer<HomeDiaryListState>();
        container.listen(list, (_, next) {
          if (next.value case final page?
              when !next.isLoading &&
                  !page.hasMoreBefore &&
                  !reloaded.isCompleted) {
            reloaded.complete(page);
          }
        });
        if (filter.uncategorized) {
          await categories.insertACategory(category);
        } else {
          await tags.insertATag(duplicate.copyWith(name: 'Renamed'));
        }
        final result = await reloaded.future.timeout(
          const Duration(seconds: 5),
        );
        expect(result.items.map((row) => row.id), isNot(contains('row-50')));
      },
    );
  }

  test('Home boots at top, resumes below row 900, updates deep window in-place and pages in both directions', () async {
    final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = _DelayedRepository(db);
    addTearDown(repo.dispose);
    await db.customStatement('''WITH RECURSIVE rows(n) AS (VALUES(0) UNION ALL SELECT n+1 FROM rows WHERE n<999)
      INSERT INTO diaries(id,content,content_text,time,last_modified,show,type)
      SELECT 'row-'||n,'{}','',n,n,1,'tiptap' FROM rows''');
    session().read(provider.notifier).recordReadingAnchor(anchor);
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        kvStorageProvider.overrideWithValue(store),
        diaryRepositoryProvider.overrideWithValue(repo),
      ],
    );
    final list = homeDiaryControllerProvider();
    final initialSnapshot = Completer<void>();
    final releaseSnapshot = Completer<void>();
    repo.afterTopRead = () {
      initialSnapshot.complete();
      return releaseSnapshot.future;
    };
    container.listen(list, (_, _) {});
    final owner = container.read(list.notifier);
    HomeDiaryListState page() => container.read(list).requireValue;
    Diary entry(int id) =>
        Diary.empty(type: .tiptap).copyWith(id: 'row-$id', time: dbToTime(id));
    final initial = container.read(list.future);
    await initialSnapshot.future;
    await repo.insertADiary(entry(1000), index: .skip);
    await pumpEventQueue();
    releaseSnapshot.complete();
    final top = await initial;
    expect(top.items.length, 30);
    expect(top.items.first.id, 'row-1000');
    expect(top.hasMoreBefore, isFalse);
    expect(top.hasMoreAfter, isTrue);
    await repo.insertADiary(entry(1001), index: .skip);
    await pumpEventQueue();
    expect(page().items.first.id, 'row-1001');
    expect(
      await owner.jumpToAnchor(
        container.read(provider.notifier).consumeResumePrompt()!,
      ),
      'row-50',
    );
    final deep = page();
    expect(deep.windowVersion, top.windowVersion + 1);
    expect(deep.items.length, 46);
    expect(await Future.wait([owner.loadEarlier(), owner.loadMore()]), [
      true,
      false,
    ]);
    expect(page().items.map((item) => item.id), [
      for (var number = 95; number >= 0; number--) 'row-$number',
    ]);
    expect(page().hasMoreBefore, isTrue);
    expect(page().hasMoreAfter, isFalse);

    repo.windowCalls = 0;
    await repo.deleteDiariesByIds(['row-999']);
    await pumpEventQueue();
    expect(page().items.length, 96);
    await repo.deleteDiariesByIds(['row-50']);
    await pumpEventQueue();
    expect(page().items.length, 95);
    expect(page().items.map((item) => item.id), [
      for (var number = 95; number >= 0; number--)
        if (number != 50) 'row-$number',
    ]);
    await repo.updateADiary(
      newDiary: entry(95).copyWith(mood: .bad),
      index: .skip,
    );
    await pumpEventQueue();
    expect(page().items.first.id, 'row-95');
    expect(page().items.first.mood, DiaryMood.bad);
    expect(page().windowVersion, deep.windowVersion);
    expect(repo.windowCalls, 0);

    final gate = repo.delayNextWindow();
    final stale = owner.jumpToAnchor(anchor);
    expect(await owner.returnToTop(), isTrue);
    gate.complete();
    expect(await stale, isNull);
    expect(page().items.first.id, 'row-1001');
    expect(page().items.length, 30);
    expect(page().hasMoreBefore, isFalse);
    expect(page().windowVersion, deep.windowVersion + 1);
  });

  test(
    'staggered duplicate-tag sync updates preserve surviving IDs while busy',
    () {
      final a = Tag.create('Trip');
      final b = Tag.create('Trip');
      final first = session();
      first.read(provider.notifier)
        ..selectFilter(const .tag('Trip'), tagIds: [a.id, b.id])
        ..recordReadingAnchor(anchor);

      // Sync is busy: A is renamed first while B still has the old name.
      final mid = first
          .read(provider.notifier)
          .reconcileTagFilter(
            byId: {
              a.id: a.copyWith(name: 'Travel'),
              b.id: b,
            },
            allowDestructiveReset: false,
          );
      expect(mid.change, HomeFilterChange.unchanged);
      expect(first.read(provider).tagIds, unorderedEquals([a.id, b.id]));

      // Sync finishes: B is now deleted while A survives under 'Travel'.
      final done = first
          .read(provider.notifier)
          .reconcileTagFilter(
            byId: {
              a.id: a.copyWith(name: 'Travel'),
              b.id: b.copyWith(deleted: true),
            },
            allowDestructiveReset: true,
          );
      expect(done.change, HomeFilterChange.renamed);
      expect(done.newName, 'Travel');
      expect(first.read(provider).filter, const DiaryFilter.tag('Travel'));
      expect(first.read(provider).anchor?.diaryId, anchor.diaryId);
    },
  );

  test('post-snapshot live mutation rejects stale loadEarlier batch and failed jump preserves list', () async {
    final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = _DelayedRepository(db);
    addTearDown(repo.dispose);
    await db.customStatement('''WITH RECURSIVE rows(n) AS (VALUES(0) UNION ALL SELECT n+1 FROM rows WHERE n<120)
      INSERT INTO diaries(id,content,content_text,time,last_modified,show,type)
      SELECT 'row-'||n,'{}','',n,n,1,'tiptap' FROM rows''');
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        kvStorageProvider.overrideWithValue(store),
        diaryRepositoryProvider.overrideWithValue(repo),
      ],
    );
    final list = homeDiaryControllerProvider();
    container.listen(list, (_, _) {});
    final owner = container.read(list.notifier);
    await container.read(list.future);

    repo.failNextWindow = true;
    expect(await owner.jumpToAnchor(anchor), isNull);
    expect(container.read(list).hasValue, isTrue);
    expect(container.read(list).requireValue.items.first.id, 'row-120');

    expect(await owner.jumpToAnchor(anchor), 'row-50');
    final gate = repo.delayNextBefore();
    final loading = owner.loadEarlier();
    await repo.beforeSnapshotTaken.future;
    await repo.deleteDiariesByIds(['row-70']);
    await pumpEventQueue();
    gate.complete();
    expect(await loading, isFalse);
    final pageAfter = container.read(list).requireValue;
    expect(pageAfter.isLoadingBefore, isFalse);
    expect(pageAfter.items.map((e) => e.id), isNot(contains('row-70')));
  });

  test('emptying a deep window falls back cleanly to page one', () async {
    final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DiaryRepository(db);
    addTearDown(repo.dispose);
    await db.customStatement('''WITH RECURSIVE rows(n) AS (VALUES(0) UNION ALL SELECT n+1 FROM rows WHERE n<120)
      INSERT INTO diaries(id,content,content_text,time,last_modified,show,type)
      SELECT 'row-'||n,'{}','',n,n,1,'tiptap' FROM rows''');
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        kvStorageProvider.overrideWithValue(store),
        diaryRepositoryProvider.overrideWithValue(repo),
      ],
    );
    final list = homeDiaryControllerProvider();
    container.listen(list, (_, _) {});
    final owner = container.read(list.notifier);
    await container.read(list.future);
    expect(await owner.jumpToAnchor(anchor), 'row-50');
    final loadedIds = [
      for (final item in container.read(list).requireValue.items) item.id,
    ];
    await repo.deleteDiariesByIds(loadedIds);
    await pumpEventQueue();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final recovered = container.read(list).requireValue;
    expect(recovered.hasMoreBefore, isFalse);
    expect(recovered.items.first.id, 'row-120');
    expect(recovered.items.length, 30);
  });

  test(
    'cancelPendingJump during pending build still completes with rows',
    () async {
      final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = _DelayedRepository(db);
      addTearDown(repo.dispose);
      await db.customStatement('''WITH RECURSIVE rows(n) AS (VALUES(0) UNION ALL SELECT n+1 FROM rows WHERE n<49)
      INSERT INTO diaries(id,content,content_text,time,last_modified,show,type)
      SELECT 'row-'||n,'{}','',n,n,1,'tiptap' FROM rows''');
      final container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [
          kvStorageProvider.overrideWithValue(store),
          diaryRepositoryProvider.overrideWithValue(repo),
        ],
      );
      final list = homeDiaryControllerProvider();
      var started = Completer<void>();
      var release = Completer<void>();
      repo.afterTopRead = () {
        started.complete();
        return release.future;
      };
      container.listen(list, (_, _) {});
      final owner = container.read(list.notifier);
      final initial = container.read(list.future);
      await started.future;
      owner.cancelPendingJump();
      release.complete();
      final page = await initial;
      expect(page.items.length, 30);
      expect(page.items.first.id, 'row-49');
      expect(page.hasMoreBefore, isFalse);
      expect(page.hasMoreAfter, isTrue);

      started = Completer<void>();
      release = Completer<void>();
      repo.afterTopRead = () {
        started.complete();
        return release.future;
      };
      final reloaded = Completer<HomeDiaryListState>();
      container.listen(list, (_, next) {
        if (next.value case final nextPage?
            when !next.isLoading &&
                nextPage.sort == DiarySort.timeAsc &&
                !reloaded.isCompleted) {
          reloaded.complete(nextPage);
        }
      });
      store.set(MoodiaryKVs.homeSortMode.name, DiarySort.timeAsc.number);
      await started.future;
      container.read(list.notifier).cancelPendingJump();
      release.complete();
      final ascending = await reloaded.future.timeout(
        const Duration(seconds: 5),
      );
      expect(ascending.items.length, 30);
      expect(ascending.items.first.id, 'row-0');
      expect(ascending.hasMoreBefore, isFalse);
      expect(ascending.hasMoreAfter, isTrue);
    },
  );
}

class _DelayedRepository extends DiaryRepository {
  _DelayedRepository(super.db);
  Completer<void>? _nextWindow;
  Completer<void>? _nextBefore;
  Completer<void> beforeSnapshotTaken = Completer<void>();
  bool failNextWindow = false;
  int windowCalls = 0;
  Future<void> Function()? afterTopRead;
  Completer<void> delayNextWindow() => _nextWindow = Completer<void>();
  Completer<void> delayNextBefore() {
    beforeSnapshotTaken = Completer<void>();
    return _nextBefore = Completer<void>();
  }

  @override
  Future<List<DiarySummary>> getDiarySummariesByCategory({
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
    int? offset,
    int? limit,
    DiarySort sort = .timeDesc,
  }) async {
    final result = await super.getDiarySummariesByCategory(
      categoryId: categoryId,
      uncategorized: uncategorized,
      tagName: tagName,
      offset: offset,
      limit: limit,
      sort: sort,
    );
    final hook = afterTopRead;
    afterTopRead = null;
    await hook?.call();
    return result;
  }

  @override
  Future<DiaryWindowPage> getDiarySummaryWindowAround({
    required String diaryId,
    DateTime? fallbackStamp,
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
    DiarySort sort = .timeDesc,
    int beforeLimit = 15,
    int afterLimit = 30,
  }) async {
    windowCalls++;
    if (failNextWindow) {
      failNextWindow = false;
      throw StateError('simulated window failure');
    }
    final gate = _nextWindow;
    _nextWindow = null;
    final result = await super.getDiarySummaryWindowAround(
      diaryId: diaryId,
      fallbackStamp: fallbackStamp,
      categoryId: categoryId,
      uncategorized: uncategorized,
      tagName: tagName,
      sort: sort,
      beforeLimit: beforeLimit,
      afterLimit: afterLimit,
    );
    if (gate != null) await gate.future;
    return result;
  }

  @override
  Future<({List<DiarySummary> items, bool hasMore})> getDiarySummariesBefore({
    required DiarySummary boundary,
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
    DiarySort sort = .timeDesc,
    int limit = 30,
  }) async {
    final gate = _nextBefore;
    _nextBefore = null;
    final result = await super.getDiarySummariesBefore(
      boundary: boundary,
      categoryId: categoryId,
      uncategorized: uncategorized,
      tagName: tagName,
      sort: sort,
      limit: limit,
    );
    if (gate != null) {
      beforeSnapshotTaken.complete();
      await gate.future;
    }
    return result;
  }
}
