import 'package:drift/drift.dart'
    show ApplyInterceptor, QueryExecutor, QueryInterceptor;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_models/moodiary_models.dart';

import 'diary_repository_test.dart' show makeDiary;

void main() {
  late MoodiaryDatabase db;
  late DiaryRepository repo;
  late _WindowPlans plans;
  setUp(() {
    plans = _WindowPlans();
    db = MoodiaryDatabase.forTesting(
      NativeDatabase.memory(
        setup: (raw) => raw.execute('PRAGMA foreign_keys = ON'),
      ).interceptWith(plans),
    );
    repo = DiaryRepository(db);
    addTearDown(db.close);
    addTearDown(repo.dispose);
  });

  test('keyset seeks use the Home ordering indexes in both directions', () async {
    plans.enabled = true;
    final diary = makeDiary('row', 'text', categoryId: 'work');
    await repo.insertADiary(diary, index: .skip);
    final boundary = diarySummaryFromDiary(diary);
    for (final sort in DiarySort.values) {
      for (final category in [null, 'work']) {
        final index =
            'idx_diaries_show_${category == null ? '' : 'cat_'}${sort == DiarySort.lastModifiedDesc ? 'lastmod' : 'time'}';
        for (final read in [
          repo.getDiarySummariesBefore,
          repo.getDiarySummariesAfter,
        ]) {
          plans.details.clear();
          await read(boundary: boundary, categoryId: category, sort: sort);
          expect(plans.details, contains(contains('INDEX $index ')));
          expect(plans.details.join(' '), isNot(contains('TEMP B-TREE')));
        }
      }
    }
  });

  for (final sort in DiarySort.values) {
    test(
      '$sort pages both ways through ties with no gaps or duplicates',
      () async {
        final diaries = List.generate(
          97,
          (index) => makeDiary(
            'row-${index.toString().padLeft(2, '0')}',
            'entry $index',
            time: dbToTime(index ~/ 4),
            show: index % 11 != 0,
          ).copyWith(lastModified: dbToTime((97 - index) ~/ 3)),
        );
        await repo.insertDiaries(diaries, index: .skip);
        final expected =
            diaries
                .where((diary) => diary.show)
                .map(diarySummaryFromDiary)
                .toList()
              ..sort(diarySummarySortComparator(sort));
        final window = await repo.getDiarySummaryWindowAround(
          diaryId: expected[44].id,
          sort: sort,
          beforeLimit: 2,
          afterLimit: 3,
        );
        expect(window.resolvedAnchorId, expected[44].id);
        expect(window.items, expected.sublist(42, 48));
        final items = window.items.toList();
        var earlier = window.hasMoreBefore;
        var later = window.hasMoreAfter;
        expect(earlier && later, isTrue);
        while (earlier) {
          final page = await repo.getDiarySummariesBefore(
            boundary: items.first,
            sort: sort,
            limit: 7,
          );
          expect(page.items, isNotEmpty);
          items.insertAll(0, page.items);
          earlier = page.hasMore;
        }
        while (later) {
          final page = await repo.getDiarySummariesAfter(
            boundary: items.last,
            sort: sort,
            limit: 8,
          );
          expect(page.items, isNotEmpty);
          items.addAll(page.items);
          later = page.hasMore;
        }
        expect(items, expected);
      },
    );

    test(
      '$sort seeks a surviving neighbor and follows an edited anchor',
      () async {
        final stamp = dbToTime(42);
        final entries = [
          for (final id in ['a', 'b', 'c'])
            makeDiary(id, id, time: stamp, categoryId: 'live'),
        ];
        await repo.insertDiaries(entries, index: .skip);
        Future<DiaryWindowPage> around(String id) =>
            repo.getDiarySummaryWindowAround(
              diaryId: id,
              fallbackStamp: stamp,
              categoryId: 'live',
              sort: sort,
              beforeLimit: 0,
              afterLimit: 0,
            );
        await repo.updateADiary(
          newDiary: entries[1].copyWith(categoryId: 'other'),
          index: .skip,
        );
        expect(
          (await around('b')).resolvedAnchorId,
          sort == .timeAsc ? 'c' : 'a',
        );
        expect(
          (await around(sort == .timeAsc ? 'z' : '0')).resolvedAnchorId,
          sort == .timeAsc ? 'c' : 'a',
        );
        await repo.updateADiary(
          newDiary: entries[1].copyWith(
            time: dbToTime(200),
            lastModified: dbToTime(240),
          ),
          index: .skip,
        );
        final moved = await around('b');
        expect(moved.items.single.time, dbToTime(200));
        expect(moved.hasMoreBefore, sort == .timeAsc);
        expect(moved.hasMoreAfter, sort != .timeAsc);
        await repo.deleteADiary('b');
        expect(
          (await around('b')).resolvedAnchorId,
          sort == .timeAsc ? 'c' : 'a',
        );
      },
    );
  }

  test(
    'all window queries share Home visibility and catalog membership',
    () async {
      final categories = CategoryRepository(db);
      final tags = TagRepository(db);
      addTearDown(categories.dispose);
      addTearDown(tags.dispose);
      final live = Category.create(categoryName: 'Live');
      final removed = Category.create(categoryName: 'Removed')
          .copyWith(deleted: true);
      await categories.insertACategory(live);
      await categories.insertACategory(removed);
      final tag = Tag.create('Trip');
      final duplicate = Tag.create('Trip');
      final deleted = Tag.create('Trip').copyWith(deleted: true);
      for (final item in [tag, duplicate, deleted]) {
        await tags.insertATag(item);
      }
      await repo.insertDiaries([
        makeDiary(
          'a',
          'a',
          categoryId: live.id,
          tagIds: [tag.id],
          images: ['image-a.jpg'],
        ),
        makeDiary('b', 'b', categoryId: removed.id, tagIds: [duplicate.id]),
        makeDiary('c', 'c', tagIds: [deleted.id]),
        makeDiary('d', 'hidden', show: false, tagIds: [tag.id]),
      ], index: .skip);
      for (final (category, uncategorized, name, ids) in [
        (null, false, null, ['c', 'b', 'a']),
        (live.id, false, null, ['a']),
        (null, true, null, ['c', 'b']),
        (null, false, 'Trip', ['b', 'a']),
      ]) {
        final expected = await repo.getDiarySummariesByCategory(
          categoryId: category,
          uncategorized: uncategorized,
          tagName: name,
        );
        expect(expected.map((row) => row.id), ids);
        final window = await repo.getDiarySummaryWindowAround(
          diaryId: 'd',
          fallbackStamp: expected.first.time,
          categoryId: category,
          uncategorized: uncategorized,
          tagName: name,
        );
        expect(window.items, expected);
        expect(window.resolvedAnchorId, ids.first);
        final before = await repo.getDiarySummariesBefore(
          boundary: expected.last,
          categoryId: category,
          uncategorized: uncategorized,
          tagName: name,
        );
        final after = await repo.getDiarySummariesAfter(
          boundary: expected.first,
          categoryId: category,
          uncategorized: uncategorized,
          tagName: name,
        );
        expect(before.items, expected.take(expected.length - 1));
        expect(after.items, expected.skip(1));
      }
      final empty = await repo.getDiarySummaryWindowAround(
        diaryId: 'a',
        tagName: 'missing',
        fallbackStamp: dbToTime(0),
      );
      expect(empty.items, isEmpty);
      expect(empty.resolvedAnchorId, isNull);
      expect(empty.hasMoreBefore || empty.hasMoreAfter, isFalse);
    },
  );
}

class _WindowPlans extends QueryInterceptor {
  bool enabled = false;
  final details = <String>[];

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    if (enabled &&
        statement.contains('FROM "diaries"') &&
        statement.contains('ORDER BY')) {
      final rows = await executor.runSelect(
        'EXPLAIN QUERY PLAN $statement',
        args,
      );
      details.addAll(rows.map((row) => row['detail'] as String));
    }
    return super.runSelect(executor, statement, args);
  }
}
