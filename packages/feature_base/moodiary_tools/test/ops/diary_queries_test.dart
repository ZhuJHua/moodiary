import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_tools/moodiary_tools.dart';

import '../support.dart';

class _FakeSemanticSearch implements SemanticSearch {
  _FakeSemanticSearch(this.ranked);
  final RankedDiaries ranked;

  @override
  Future<({bool usable, bool complete})> coverage() async =>
      (usable: true, complete: true);

  @override
  Future<RankedDiaries?> rank(
    DiarySearchQuery query, {
    bool meaningOnly = false,
    int fillTo = 0,
  }) async => ranked;

  @override
  RelatedRun related(DiarySearchQuery query) =>
      (result: Future.value(const []), cancel: () {});
}

void main() {
  test('keyword search retains totals and sort without an index', () async {
    final db = openTestDatabase();
    addTearDown(db.close);
    final diaries = DiaryRepository(db);
    final queries = DiaryQueries(diaries: diaries);
    await diaries.insertDiaries([
      for (var index = 0; index < 4; index++)
        makeDiary(
          'entry-$index',
          'orchard',
          time: DateTime.utc(2026, 1, index + 1),
        ),
    ]);
    final result = await queries.search(
      query: 'orchard',
      sort: 'oldest',
      limit: 2,
    );

    expect(result.rows.map((row) => row.diary.id), ['entry-0', 'entry-1']);
    expect(result.total, 4);
    expect(result.totalIsLowerBound, isFalse);
    expect(result.meaningRan, isFalse);
    expect(result.semanticAvailable, isFalse);
    expect(
      result.rows.every((row) => row.keyword && row.score == null),
      isTrue,
    );

    final full = await queries.search(query: 'orchard', limit: 10);
    expect(full.rows, hasLength(4));
    expect(full.total, 4);
  });

  test(
    'non-relevance sort keeps genuine matches ahead of nearest suggestions',
    () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final diaries = DiaryRepository(db);
      final oldestNearest = makeDiary(
        'nearest-old',
        'filler',
        time: DateTime.utc(2026, 1, 1),
      );
      final genuineOld = makeDiary(
        'match-old',
        'hiking',
        time: DateTime.utc(2026, 1, 5),
      );
      final genuineNew = makeDiary(
        'match-new',
        'hiking',
        time: DateTime.utc(2026, 1, 10),
      );
      final newestNearest = makeDiary(
        'nearest-new',
        'filler',
        time: DateTime.utc(2026, 1, 20),
      );

      final ranked = RankedDiaries(
        [
          DiarySearchHit(
            diary: genuineNew,
            excerpt: '',
            keyword: true,
            similarity: 0.9,
          ),
          DiarySearchHit(
            diary: genuineOld,
            excerpt: '',
            keyword: false,
            similarity: 0.8,
          ),
          DiarySearchHit(
            diary: newestNearest,
            excerpt: '',
            keyword: false,
            similarity: 0.3,
          ),
          DiarySearchHit(
            diary: oldestNearest,
            excerpt: '',
            keyword: false,
            similarity: 0.2,
          ),
        ],
        2,
        false,
        nearest: {'nearest-new', 'nearest-old'},
      );
      final queries = DiaryQueries(
        diaries: diaries,
        semantic: _FakeSemanticSearch(ranked),
      );

      final newestPage = await queries.search(
        query: 'hiking',
        sort: 'newest',
        limit: 1,
      );
      expect(newestPage.total, 2);
      expect(newestPage.rows.map((r) => r.diary.id), ['match-new']);
      expect(newestPage.rows.single.nearest, isFalse);

      final newestAll = await queries.search(
        query: 'hiking',
        sort: 'newest',
        limit: 4,
      );
      expect(newestAll.rows.map((r) => r.diary.id), [
        'match-new',
        'match-old',
        'nearest-new',
        'nearest-old',
      ]);
      expect(newestAll.rows.map((r) => r.nearest), [false, false, true, true]);

      final oldestPage = await queries.search(
        query: 'hiking',
        sort: 'oldest',
        limit: 1,
      );
      expect(oldestPage.rows.map((r) => r.diary.id), ['match-old']);
      expect(oldestPage.rows.single.nearest, isFalse);

      final oldestAll = await queries.search(
        query: 'hiking',
        sort: 'oldest',
        limit: 4,
      );
      expect(oldestAll.rows.map((r) => r.diary.id), [
        'match-old',
        'match-new',
        'nearest-old',
        'nearest-new',
      ]);
    },
  );
}
