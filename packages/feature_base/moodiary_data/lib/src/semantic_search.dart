import 'package:moodiary_models/moodiary_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'diary_repository.dart';
import 'diary_search_filter.dart';

part 'semantic_search.g.dart';

class RankedDiaries {
  const RankedDiaries(
    this.head,
    this.total,
    this.totalIsLowerBound, {
    this.nearest = const {},
  });

  final List<DiarySearchHit> head;

  /// Ids in [head] beyond the relevance cutoff. [total] leaves them out.
  final Set<String> nearest;
  final int total;
  final bool totalIsLowerBound;
}

/// Fixed bounds, so later pages match the first.
class DiarySearchQuery {
  const DiarySearchQuery(
    this.diaries,
    this.text, [
    this.filter = const DiarySearchFilter(),
  ]);

  final DiaryRepository diaries;
  final String text;
  final DiarySearchFilter filter;

  Future<int> count() =>
      diaries.countSearchDiaries(query: text, filter: filter);

  Future<List<DiarySearchHit>> keywords({
    required int limit,
    int offset = 0,
    SearchSort sort = .relevance,
    Iterable<String>? onlyIds,
  }) => diaries.searchDiaries(
    query: text,
    filter: filter,
    sort: sort,
    limit: limit,
    offset: offset,
    onlyIds: onlyIds,
  );

  Future<List<Diary>> candidates(Iterable<String> ids) =>
      diaries.searchCandidates(ids, filter);

  Future<({Map<String, String> categories, Map<String, String> tags})>
  metadataNames(Iterable<Diary> items) => diaries.metadataNames(items);
}

typedef RelatedRun = ({
  Future<List<DiarySearchHit>> result,
  void Function() cancel,
});

/// Search by meaning. Apps that do not bind it search by keyword only.
abstract interface class SemanticSearch {
  Future<({bool usable, bool complete})> coverage();

  /// Keyword and meaning matches in one list, for a model to read. [fillTo]
  /// adds the nearest diaries for it to judge. Null means meaning search was
  /// unavailable. An empty head is a valid answer.
  Future<RankedDiaries?> rank(
    DiarySearchQuery query, {
    bool meaningOnly = false,
    int fillTo = 0,
  });

  /// Diaries close in meaning that no keyword matches, best first. Empty when
  /// meaning search is unavailable.
  RelatedRun related(DiarySearchQuery query);
}

@Riverpod(keepAlive: true)
SemanticSearch? semanticSearch(Ref ref) => null;
