library;

import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_models/moodiary_models.dart';

typedef DiarySearch = ({
  List<SearchRow> rows,
  int total,
  bool totalIsLowerBound,
  bool hasMore,
  bool meaningRan,
  bool semanticAvailable,
});

typedef SearchRow = ({
  Diary diary,
  bool keyword,
  bool nearest,
  double? score,
  String? excerpt,
});

const int maxBatchRead = 10;

class DiaryQueries {
  DiaryQueries({required this.diaries, this.semantic});

  final DiaryRepository diaries;
  final SemanticSearch? semantic;

  static const _fillTo = 10;

  Future<DiarySearch> search({
    String mode = 'auto',
    required String query,
    String? categoryId,
    DateTime? start,
    DateTime? endExclusive,
    String? sort,
    required int limit,
    int offset = 0,
    String? tag,
    DiaryMood? mood,
  }) async {
    final index = semantic;
    final coverage =
        await index?.coverage() ?? (usable: false, complete: false);
    final available = coverage.usable;
    final filter = DiarySearchFilter(
      categoryId: categoryId,
      tagName: tag,
      mood: mood,
      start: start,
      endExclusive: endExclusive,
    );
    final request = DiarySearchQuery(diaries, query, filter);
    if (query.isNotEmpty && mode != 'keyword' && index != null && available) {
      final ranked = await index.rank(
        request,
        meaningOnly: mode == 'meaning',
        fillTo: _fillTo,
      );
      if (ranked != null) {
        final hits = List.of(ranked.head);
        if (sort != null && sort != 'relevance') {
          final compare = diarySortComparator(parseDiarySort(sort));
          hits.sort((a, b) {
            final aNearest = ranked.nearest.contains(a.diary.id);
            final bNearest = ranked.nearest.contains(b.diary.id);
            if (aNearest != bNearest) return aNearest ? 1 : -1;
            return compare(a.diary, b.diary);
          });
        }
        return _result(
          hits,
          offset: offset,
          limit: limit,
          total: ranked.total,
          hasMore: offset + limit < hits.length,
          lowerBound: !coverage.complete || ranked.totalIsLowerBound,
          meaningRan: true,
          available: true,
          nearest: ranked.nearest,
        );
      }
    }
    if (query.isNotEmpty) {
      final modified = sort == 'modified';
      final hits = await request.keywords(
        sort: _parseSearchSort(sort),
        limit: modified ? -1 : limit,
        offset: modified ? 0 : offset,
      );
      if (modified) {
        final compare = diarySortComparator(DiarySort.lastModifiedDesc);
        hits.sort((a, b) => compare(a.diary, b.diary));
      }
      final total = modified
          ? hits.length
          : hits.length >= limit || (offset > 0 && hits.isEmpty)
          ? await request.count()
          : offset + hits.length;
      return _result(
        hits,
        offset: modified ? offset : 0,
        limit: limit,
        total: total,
        hasMore: offset + limit < total,
        available: available && mode == 'keyword',
      );
    }
    final (:page, :total) = await diaries.browseDiaries(
      filter,
      sort: parseDiarySort(sort),
      limit: limit,
      offset: offset,
    );
    return (
      rows: [
        for (final diary in page)
          (
            diary: diary,
            keyword: true,
            nearest: false,
            score: null,
            excerpt: null,
          ),
      ],
      total: total,
      hasMore: offset + page.length < total,
      meaningRan: false,
      semanticAvailable: available,
      totalIsLowerBound: false,
    );
  }

  DiarySearch _result(
    List<DiarySearchHit> hits, {
    required int offset,
    required int limit,
    required int total,
    required bool hasMore,
    required bool available,
    bool lowerBound = false,
    bool meaningRan = false,
    Set<String> nearest = const {},
  }) => (
    rows: [
      for (final hit in hits.skip(offset).take(limit))
        (
          diary: hit.diary,
          keyword: hit.keyword,
          nearest: nearest.contains(hit.diary.id),
          score: hit.similarity,
          excerpt: hit.excerpt,
        ),
    ],
    total: total,
    totalIsLowerBound: lowerBound,
    hasMore: hasMore,
    meaningRan: meaningRan,
    semanticAvailable: available,
  );

  /// Batch read by business id; hidden diaries count as missing.
  Future<({List<Diary> found, List<String> missing})> read(
    List<String> ids,
  ) async {
    final requested = ids.take(maxBatchRead).toList();
    final byId = {
      for (final diary in await diaries.getDiariesByIds(requested))
        diary.id: diary,
    };
    final found = <Diary>[];
    final missing = <String>[];
    for (final id in requested) {
      final diary = byId[id];
      if (diary == null || !diary.show) {
        missing.add(id);
        continue;
      }
      found.add(diary);
    }
    return (found: found, missing: missing);
  }
}

SearchSort _parseSearchSort(String? name) => switch (name) {
  'newest' => SearchSort.timeDesc,
  'oldest' => SearchSort.timeAsc,
  _ => SearchSort.relevance,
};

DiarySort parseDiarySort(String? name) => switch (name) {
  'oldest' => DiarySort.timeAsc,
  'modified' => DiarySort.lastModifiedDesc,
  _ => DiarySort.timeDesc,
};
