import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_local_ai/src/models/inference.dart';
import 'package:moodiary_local_ai/src/models/inference_request.dart';
import 'package:moodiary_local_ai/src/search/embed_index_service.dart';
import 'package:moodiary_local_ai/src/search/hybrid_search.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_tools/moodiary_tools.dart';

Diary _diary(
  String id,
  String text, {
  DateTime? time,
  String? categoryId,
  List<String> tagIds = const [],
  bool show = true,
}) => Diary.empty(type: .markdown).copyWith(
  id: id,
  content: text,
  contentText: text,
  time: time ?? DateTime.utc(2026),
  categoryId: categoryId,
  tagIds: tagIds,
  show: show,
);

class _SemanticIndex extends Fake implements EmbedIndexService {
  _SemanticIndex(this.ids);

  final List<String> ids;
  DiarySearchQuery? query;
  InferenceRequest? request;
  int startOff = 0;
  double distance = .25;
  @override
  Future<({bool usable, bool complete})> coverage() async =>
      (usable: hasVectors, complete: complete);
  bool hasVectors = true, complete = true;
  bool fail = false;
  bool busy = false;

  @override
  Future<List<SemanticHit>?> search(
    DiarySearchQuery query, {
    InferenceRequest? request,
    required int limit,
  }) async {
    this.query = query;
    this.request = request;
    if (busy) throw InferenceCancelled();
    if (fail) throw StateError('unavailable');
    return [
      for (final id in ids.take(limit))
        (
          diaryId: id,
          distance: distance,
          startOff: startOff,
          len: startOff == 0 ? 1 : 12,
        ),
    ];
  }
}

class _Reranker implements Reranker {
  _Reranker(this.score);
  final Future<List<double>> Function(List<String>) score;
  @override
  Future<List<double>> rerank(
    String query,
    List<String> candidates, {
    InferenceRequest? request,
  }) => score(candidates);
}

void main() {
  late MoodiaryDatabase db;
  late TagRepository tagRepo;
  late DiaryRepository diaries;

  setUp(() {
    db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    tagRepo = TagRepository(db);
    diaries = DiaryRepository(db);
  });

  tearDown(() => db.close());

  DiaryQueries searching(_SemanticIndex? index) => DiaryQueries(
    diaries: diaries,
    semantic: index == null ? null : HybridSearch(index),
  );

  test('meaning search over a partial index reports a lower bound', () async {
    await diaries.insertADiary(_diary('entry', 'orchard'));
    final index = _SemanticIndex([])..complete = false;
    final result = await searching(index)
        .search(query: 'orchard', mode: 'meaning', limit: 10);
    expect(result.semanticAvailable, isTrue);
    expect(result.meaningRan, isTrue);
    expect(result.totalIsLowerBound, isTrue);
    expect(result.rows, isEmpty);
  });

  group('search', () {
    test('no relevant hit and keyword protection', () async {
      await diaries.insertADiary(_diary('entry', 'trees'));
      final index = _SemanticIndex(['entry'])..distance = .63;
      final queries = searching(index);
      final none = await queries.search(query: 'orchard', limit: 3);
      expect(none.rows.single.nearest, isTrue);
      expect(none.total, 0);
      expect(none.meaningRan, isTrue);
      final strict = await HybridSearch(index)
          .rank(DiarySearchQuery(diaries, 'orchard'));
      expect(strict!.head, isEmpty);
      final words = await queries.search(query: 'trees', limit: 3);
      expect(words.rows.single.keyword, isTrue);
      expect(words.rows.single.score, isNull);
      index.distance = .62;
      final rank = await HybridSearch(index)
          .rank(DiarySearchQuery(diaries, 'orchard'));
      expect(rank!.head.single.keyword, isFalse);
    });

    test('related search follows the reranker beyond the cutoff', () async {
      await diaries.insertADiary(_diary('entry', 'trees'));
      final index = _SemanticIndex(['entry'])..distance = .7;
      final request = DiarySearchQuery(diaries, 'orchard');
      Future<Iterable<String>> ids(double score) async => (await HybridSearch(
        index,
        reranker: _Reranker((_) async => [score]),
      ).related(request).result).map((hit) => hit.diary.id);
      expect(await ids(.05), ['entry']);
      expect(await ids(.005), isEmpty);
      final run = HybridSearch(index).related(request);
      run.cancel();
      expect(await run.result, isEmpty);
      expect(index.request!.cancelled, isTrue);
    });

    test('related search judges each diary on its own score', () async {
      final ids = [for (var i = 0; i < 34; i++) 'd$i'];
      await diaries.insertDiaries([
        for (final id in ids) _diary(id, '${'intro ' * 70}passage $id'),
        for (var i = 0; i < 65; i++)
          _diary('word$i', 'orchard', time: DateTime.utc(2026, 1, i + 1)),
      ]);
      final index = _SemanticIndex(['word0', ...ids])..startOff = 420;
      final reranker = _Reranker((texts) async {
        expect(texts, hasLength(20));
        expect(texts.first, contains('passage d0'));
        expect(texts.first.length, lessThan(120));
        return [.009, .02, .9, ...List.filled(17, .6)];
      });
      final hits = await HybridSearch(
        index,
        reranker: reranker,
      ).related(DiarySearchQuery(diaries, 'orchard')).result;
      expect(
        [for (final hit in hits) hit.diary.id],
        ['d2', for (var i = 3; i < 20; i++) 'd$i', 'd1'],
      );
    });

    test(
      'fusion ranks shared hits first and reports an exact uncapped total',
      () async {
        await diaries.insertDiaries([
          _diary('keyword-first', 'orchard', time: DateTime.utc(2026, 1, 1)),
          _diary('shared', 'orchard', time: DateTime.utc(2026, 1, 2)),
          _diary('meaning-only', 'trees', time: DateTime.utc(2026, 1, 3)),
        ]);
        final index = _SemanticIndex(['shared', 'meaning-only']);
        final queries = searching(index);
        final result = await queries.search(
          query: 'orchard',
          sort: 'relevance',
          limit: 2,
        );

        expect(result.rows.map((row) => row.diary.id), [
          'shared',
          'keyword-first',
        ]);
        expect(result.total, 3);
        expect(result.totalIsLowerBound, isFalse);
        expect(result.meaningRan, isTrue);
        final full = await queries.search(
          query: 'orchard',
          sort: 'relevance',
          limit: 4,
        );
        expect(full.rows.map((row) => row.diary.id), [
          'shared',
          'keyword-first',
          'meaning-only',
        ]);
        expect(full.rows.first.keyword, isTrue);
        expect(full.rows.first.score, isNotNull);
        expect(full.rows.first.score, 0.75);
        expect(full.total, 3);
        expect(full.totalIsLowerBound, isFalse);
        final sorted = await queries.search(
          query: 'orchard',
          sort: 'oldest',
          limit: 4,
        );
        expect(sorted.rows.map((row) => row.diary.id), [
          'keyword-first',
          'shared',
          'meaning-only',
        ]);
      },
    );

    test(
      'meaning mode passes filters and keyword mode skips the index',
      () async {
        await diaries.insertADiary(
          _diary('meaning', 'trees', categoryId: 'work'),
        );
        final index = _SemanticIndex(['meaning']);
        final queries = searching(index);
        final start = DateTime.utc(2026, 1, 1);
        final end = DateTime.utc(2026, 2, 1);
        final result = await queries.search(
          mode: 'meaning',
          query: 'orchard',
          categoryId: 'work',
          start: start,
          endExclusive: end,
          limit: 3,
        );
        expect(result.rows.single.diary.id, 'meaning');
        expect(result.meaningRan, isTrue);
        expect(index.query!.filter.categoryId, 'work');
        expect(index.query!.filter.start, start);
        expect(index.query!.filter.endExclusive, end);
        index.query = null;
        final keyword = await queries.search(
          mode: 'keyword',
          query: 'trees',
          limit: 3,
        );
        expect(keyword.semanticAvailable, isTrue);
        expect(keyword.meaningRan, isFalse);
        expect(index.query, isNull);
      },
    );

    test(
      'semantic candidates exclude stale, hidden and tag mismatches',
      () async {
        await diaries.insertDiaries([
          _diary(
            'visible',
            'trees',
            tagIds: await tagRepo.ensureTags(['travel']),
          ),
          _diary('hidden', 'trees', show: false),
          _diary('other', 'trees'),
        ]);
        final result = await searching(
          _SemanticIndex(['hidden', 'unknown', 'other', 'visible']),
        ).search(query: 'trip', mode: 'meaning', tag: 'travel', limit: 10);
        expect(result.rows.single.diary.id, 'visible');
        final empty = await searching(_SemanticIndex([]))
            .search(query: 'missing', limit: 10);
        expect(empty.rows, isEmpty);
        expect(empty.total, 0);
        expect(empty.meaningRan, true);
        expect(empty.semanticAvailable, true);
      },
    );

    test(
      'fusion pages have no repeats or omissions across fixed windows',
      () async {
        await diaries.insertDiaries([
          _diary('A', 'orchard', time: DateTime.utc(2026, 1, 2)),
          _diary('C', 'orchard', time: DateTime.utc(2026, 1, 1)),
          _diary('B', 'trees'),
        ]);
        final index = _SemanticIndex(['B', 'C']);
        final queries = searching(index);
        final ids = <String>[];
        for (var offset = 0; offset < 4; offset++) {
          final page = await queries.search(
            query: 'orchard',
            limit: 1,
            offset: offset,
          );
          ids.addAll(page.rows.map((row) => row.diary.id));
          expect(page.rows, hasLength(offset < 3 ? 1 : 0));
          expect(page.total, 3);
          expect(page.totalIsLowerBound, isFalse);
        }
        expect(ids, ['C', 'A', 'B']);
      },
    );

    test(
      'meaning pages stop at the fixed window and mark capped totals',
      () async {
        final ids = [for (var index = 0; index < 51; index++) 'entry-$index'];
        await diaries.insertDiaries([
          for (final id in ids) _diary(id, 'trees'),
        ]);
        final index = _SemanticIndex(ids);
        final queries = searching(index);
        for (final offset in [0, 1, 49, 50, 100]) {
          final result = await queries.search(
            query: 'orchard',
            mode: 'meaning',
            limit: 1,
            offset: offset,
          );
          expect(
            result.rows.map((row) => row.diary.id),
            offset < 50 ? [ids[offset]] : isEmpty,
          );
          expect(result.total, 50);
          expect(result.totalIsLowerBound, isTrue);
        }
      },
    );

    test('a full keyword window marks fusion totals as lower bounds', () async {
      await diaries.insertDiaries([
        for (var index = 0; index < 50; index++)
          _diary('entry-$index', 'orchard'),
      ]);
      final queries = searching(_SemanticIndex([]));
      final result = await queries.search(query: 'orchard', limit: 50);
      expect(result.rows, hasLength(50));
      expect(result.total, 50);
      expect(result.totalIsLowerBound, isTrue);
      final beyond = await queries.search(
        query: 'orchard',
        limit: 1,
        offset: 50,
      );
      expect(beyond.rows, isEmpty);
      expect(beyond.totalIsLowerBound, isTrue);
    });

    test(
      'keyword candidates are filtered before capping and sorted after',
      () async {
        await diaries.insertDiaries([
          for (var index = 0; index < 51; index++)
            _diary(
              'entry-$index',
              'orchard',
              time: DateTime.utc(2026, 1, index + 1),
              tagIds: await tagRepo.ensureTags(index == 0 ? ['travel'] : []),
            ),
        ]);
        final queries = searching(_SemanticIndex([]));
        final tagged = await queries.search(
          query: 'orchard',
          tag: 'travel',
          limit: 1,
        );
        expect(tagged.rows.single.diary.id, 'entry-0');
        expect(tagged.totalIsLowerBound, isFalse);
        final oldest = await queries.search(
          query: 'orchard',
          sort: 'oldest',
          limit: 1,
        );
        expect(oldest.rows.single.diary.id, 'entry-1');
        expect(oldest.total, 51);
        expect(oldest.totalIsLowerBound, isTrue);
      },
    );

    test(
      'browsing keeps paging beyond 50 even with an enabled index',
      () async {
        await diaries.insertDiaries([
          for (var index = 0; index < 51; index++)
            _diary(
              'entry-$index',
              'trees',
              time: DateTime.utc(2026, 1, index + 1),
            ),
        ]);
        final index = _SemanticIndex([]);
        final result = await searching(index).search(
          query: '',
          mode: 'meaning',
          sort: 'oldest',
          limit: 1,
          offset: 50,
        );
        expect(result.rows.single.diary.id, 'entry-50');
        expect(result.total, 51);
        expect(result.totalIsLowerBound, isFalse);
        expect(result.meaningRan, isFalse);
        expect(index.query, isNull);
      },
    );

    test(
      'filtering a full semantic window still marks the total as bounded',
      () async {
        await diaries.insertADiary(
          _diary(
            'tagged',
            'trees',
            tagIds: await tagRepo.ensureTags(['travel']),
          ),
        );
        final index = _SemanticIndex([
          for (var index = 0; index < 49; index++) 'stale-$index',
          'tagged',
        ]);
        final result = await searching(index)
            .search(query: 'trip', mode: 'meaning', tag: 'travel', limit: 1);
        expect(result.rows.single.diary.id, 'tagged');
        expect(result.total, 1);
        expect(result.totalIsLowerBound, isTrue);
      },
    );

    test(
      'an unavailable index falls back to keywords in meaning mode',
      () async {
        await diaries.insertADiary(_diary('keyword', 'orchard'));
        for (final index in [
          null,
          _SemanticIndex(['keyword'])..hasVectors = false,
          _SemanticIndex(['keyword'])..busy = true,
          _SemanticIndex(['keyword'])..fail = true,
        ]) {
          final result = await searching(index)
              .search(mode: 'meaning', query: 'orchard', limit: 2);
          expect(result.rows.single.diary.id, 'keyword');
          expect(result.rows.single.keyword, isTrue);
          expect(result.total, 1);
          expect(result.meaningRan, isFalse);
          expect(result.semanticAvailable, isFalse);
        }
      },
    );

    test('rank with reranker promotes relevant hits, drops low-score filler, and protects exact keywords', () async {
      await diaries.insertDiaries([
        _diary('kw', 'orchard note'),
        _diary('vec-weak', 'unrelated apple pie'),
        _diary('vec-strong', 'pruning fruit trees in spring'),
        _diary('vec-noise', 'random grocery receipt'),
      ]);
      final index = _HitIndex([
        (diaryId: 'vec-weak', distance: .40, startOff: 0, len: 19),
        (diaryId: 'vec-strong', distance: .70, startOff: 0, len: 29),
        (diaryId: 'vec-noise', distance: .72, startOff: 0, len: 22),
      ]);
      final query = DiarySearchQuery(diaries, 'orchard');

      // Without reranker: RRF keeps kw + vec-weak in head, and fills nearest.
      final withoutReranker = await HybridSearch(index).rank(query, fillTo: 4);
      expect(withoutReranker!.head.map((h) => h.diary.id), [
        'kw',
        'vec-weak',
        'vec-strong',
        'vec-noise',
      ]);
      expect(withoutReranker.nearest, {'vec-strong', 'vec-noise'});
      expect(withoutReranker.total, 2);

      // With reranker: vec-strong (0.92) promotes to #1 and out of nearest,
      // kw (0.001 < _minScore) is never dropped because it is a keyword hit,
      // and vec-weak (0.004) + vec-noise (0.002) are dropped.
      final seenPassages = <String>[];
      final withReranker = await HybridSearch(
        index,
        reranker: _Reranker((texts) async {
          seenPassages.addAll(texts);
          return [
            for (final text in texts)
              if (text.contains('pruning fruit trees'))
                .92
              else if (text.contains('orchard'))
                .001
              else
                .002,
          ];
        }),
      ).rank(query, fillTo: 4);
      expect(seenPassages, hasLength(4));
      expect(withReranker!.head.map((h) => h.diary.id), ['vec-strong', 'kw']);
      expect(withReranker.nearest, isEmpty);
      expect(withReranker.total, 2);
    });

    test('reranker drops unscored vector tail beyond 20 while preserving exact keywords', () async {
      await diaries.insertDiaries([
        for (var i = 0; i < 15; i++) _diary('vec-$i', 'unrelated note $i'),
        for (var i = 0; i < 21; i++)
          _diary(
            'kw-$i',
            'orchard entry $i',
            time: DateTime.utc(2026, 1, i + 1),
          ),
      ]);
      final lowReranker = _Reranker(
        (texts) async => List.filled(texts.length, .001),
      );
      final hybrid = await HybridSearch(
        _HitIndex([
          for (var i = 0; i < 15; i++)
            (diaryId: 'vec-$i', distance: .20, startOff: 0, len: 10),
        ]),
        reranker: lowReranker,
      ).rank(DiarySearchQuery(diaries, 'orchard'));
      expect(hybrid!.head, hasLength(21));
      expect(hybrid.head.every((h) => h.keyword), isTrue);
      expect(hybrid.total, 21);
      expect(hybrid.totalIsLowerBound, isTrue);

      final exact = await HybridSearch(
        _HitIndex(const []),
        reranker: lowReranker,
      ).rank(DiarySearchQuery(diaries, 'orchard'));
      expect(exact!.head, hasLength(21));
      expect(exact.totalIsLowerBound, isFalse);
    });

    test(
      'passage slicing with and without margin snaps UTF-16 surrogate pairs',
      () async {
        // Place astral scalars so both raw (startOff, startOff+len) and
        // (startOff - 48, startOff + len + 48) land inside surrogate pairs.
        final text = '😀${'a' * 47}𠮷body😀${'b' * 47}𠮷';
        await diaries.insertADiary(_diary('astral', text));
        // '😀' is [0,2), 'a'*47 is [2,49), '𠮷' is [49,51), 'body' is [51,55),
        // '😀' is [55,57), 'b'*47 is [57,104), '𠮷' is [104,106).
        // Set startOff=50 (low surrogate of first '𠮷', and 50-48=2 -> test 49-48=1!),
        // Let's set startOff=49? Wait: 49-48=1 (low surrogate of first '😀'!).
        // And if startOff=50 (low surrogate of '𠮷') and margin=0 -> snaps 50->49!
        // Let's test BOTH offsets via two diaries!
        await diaries.insertADiary(_diary('astral2', text));
        final index = _HitIndex([
          // margin=0: start=50 (splits '𠮷' at 49..51), end=56 (splits '😀' at 55..57)
          (diaryId: 'astral', distance: .2, startOff: 50, len: 6),
          // margin=48: 49-48=1 (splits '😀' at 0..2), 57+48=105 (splits '𠮷' at 104..106)
          (diaryId: 'astral2', distance: .3, startOff: 49, len: 8),
        ]);
        final rerankedPassages = <String>[];
        final ranked = await HybridSearch(
          index,
          reranker: _Reranker((texts) async {
            rerankedPassages.addAll(texts);
            return List.filled(texts.length, .8);
          }),
        ).rank(DiarySearchQuery(diaries, 'trip'));
        for (final s in [
          for (final h in ranked!.head) h.excerpt,
          ...rerankedPassages,
        ]) {
          expect(_hasLoneSurrogate(s), isFalse);
        }
        expect(ranked.head.first.excerpt, '𠮷body😀');
        expect(rerankedPassages.last, endsWith('\n$text'));
      },
    );

    test('reranker receives metadata header for category/tag matches while excerpt stays body-only', () async {
      final categories = CategoryRepository(db);
      final kyoto = Category.create(categoryName: 'Kyoto Trip');
      final work = Category.create(categoryName: 'Work');
      await categories.insertACategory(kyoto);
      await categories.insertACategory(work);
      final sakuraTag = await tagRepo.ensureTags(['sakura']);
      const body = 'walked by the river in the afternoon';
      await diaries.insertDiaries([
        _diary('trip-diary', body, categoryId: kyoto.id, tagIds: sakuraTag),
        _diary('work-diary', body, categoryId: work.id),
      ]);
      final index = _HitIndex([
        (diaryId: 'work-diary', distance: .25, startOff: 0, len: body.length),
        (diaryId: 'trip-diary', distance: .30, startOff: 0, len: body.length),
      ]);
      final reranked = await HybridSearch(
        index,
        reranker: _Reranker(
          (texts) async => [
            for (final t in texts)
              t.contains('Kyoto Trip') && t.contains('#sakura') ? .93 : .001,
          ],
        ),
      ).rank(DiarySearchQuery(diaries, 'sakura in kyoto'), meaningOnly: true);
      expect(reranked!.head.map((h) => h.diary.id), ['trip-diary']);
      expect(reranked.head.single.excerpt, body);
      expect(reranked.total, 1);
    });
  });
}

class _HitIndex extends Fake implements EmbedIndexService {
  _HitIndex(this.hits);
  final List<SemanticHit> hits;

  @override
  Future<({bool usable, bool complete})> coverage() async =>
      (usable: true, complete: true);

  @override
  Future<List<SemanticHit>?> search(
    DiarySearchQuery query, {
    InferenceRequest? request,
    required int limit,
  }) async => hits.take(limit).toList();
}

bool _hasLoneSurrogate(String s) {
  for (var i = 0; i < s.length; i++) {
    final c = s.codeUnitAt(i);
    if ((c & 0xFC00) == 0xD800) {
      if (i + 1 >= s.length || (s.codeUnitAt(i + 1) & 0xFC00) != 0xDC00) {
        return true;
      }
      i++;
    } else if ((c & 0xFC00) == 0xDC00) {
      return true;
    }
  }
  return false;
}
