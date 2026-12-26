import 'dart:async';

import 'package:collection/collection.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'search_controller.freezed.dart';
part 'search_controller.g.dart';

@freezed
abstract class DiarySearchState with _$DiarySearchState {
  const factory DiarySearchState({
    @Default([]) List<DiarySearchHit> results,
    @Default(0) int totalCount,

    /// Found by meaning only, best first. [relatedHits] follows [sort].
    @Default([]) List<DiarySearchHit> related,
    @Default(false) bool findingRelated,
    @Default(false) bool isSearching,
    @Default(false) bool isLoadingMore,
    Duration? elapsed,
    @Default('') String query,
    String? categoryId,
    String? tagName,
    String? placeId,
    @Default(false) bool browsing,
    @Default(DateRangePreset.all) DateRangePreset datePreset,
    DateTime? customStart,
    DateTime? customEnd,
    @Default(SearchSort.relevance) SearchSort sort,
  }) = _DiarySearchState;

  const DiarySearchState._();

  bool get hasMore => results.length < totalCount;

  List<DiarySearchHit> get relatedHits => switch (sort) {
    .relevance => related,
    .timeDesc => related.sorted((a, b) => b.diary.time.compareTo(a.diary.time)),
    .timeAsc => related.sorted((a, b) => a.diary.time.compareTo(b.diary.time)),
  };
  bool get hasSearch =>
      query.isNotEmpty ||
      tagName != null ||
      placeId != null ||
      (browsing && (categoryId != null || datePreset != .all));
}

@riverpod
class DiarySearchController extends _$DiarySearchController {
  static const _pageSize = 30;

  late DiaryRepository _repository;

  int _seq = 0;
  RelatedRun? _run;
  DiarySearchQuery? _request;

  void _stopRelated() {
    _run?.cancel();
    _run = null;
  }

  Future<void> _findRelated() async {
    _stopRelated();
    final request = _request;
    final semantic = ref.read(semanticSearchProvider);
    if (request == null ||
        request.text.isEmpty ||
        semantic == null ||
        !ref.read(kvValueProvider(MoodiaryKVs.showSemanticResults))) {
      state = state.copyWith(related: [], findingRelated: false);
      return;
    }
    state = state.copyWith(related: [], findingRelated: true);
    final run = _run = semantic.related(request);
    var hits = const <DiarySearchHit>[];
    try {
      hits = await run.result;
    } catch (e, s) {
      logger.e('Related search failed', error: e, stackTrace: s);
    }
    if (_run != run) return;
    _run = null;
    state = state.copyWith(related: hits, findingRelated: false);
  }

  @override
  DiarySearchState build() {
    ref.onDispose(_stopRelated);
    void restart() => unawaited(_findRelated());
    ref.listen(semanticSearchProvider, (_, _) => restart());
    ref.listen(
      kvValueProvider(MoodiaryKVs.showSemanticResults),
      (_, _) => restart(),
    );
    _repository = ref.watch(diaryRepositoryProvider);
    unawaited(_repository.warmUpSearch());
    return const DiarySearchState();
  }

  Future<void> search(String text) {
    state = state.copyWith(query: text.trim());
    return _search();
  }

  Future<void> browse({
    String? tagName,
    String? placeId,
    DateRangePreset datePreset = .all,
  }) {
    state = DiarySearchState(
      browsing: true,
      tagName: tagName,
      placeId: placeId,
      datePreset: datePreset,
    );
    return _search();
  }

  Future<void> resetFilters() {
    state = DiarySearchState(query: state.query, sort: state.sort);
    return _search();
  }

  Future<void> setPlace(String? placeId) {
    state = state.copyWith(placeId: placeId);
    return _search();
  }

  Future<void> setCategory(String? categoryId) {
    state = state.copyWith(categoryId: categoryId);
    return _search();
  }

  Future<void> setTag(String? tagName) {
    state = state.copyWith(tagName: tagName);
    return _search();
  }

  Future<void> setDatePreset(DateRangePreset preset) {
    state = state.copyWith(
      datePreset: preset,
      customStart: null,
      customEnd: null,
    );
    return _search();
  }

  Future<void> setCustomRange(DateTime start, DateTime end) {
    state = state.copyWith(
      datePreset: .custom,
      customStart: start,
      customEnd: end,
    );
    return _search();
  }

  Future<void> setSort(SearchSort sort) {
    state = state.copyWith(sort: sort);
    return _search(related: false);
  }

  ({DateTime? start, DateTime? end}) _resolveRange() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (state.datePreset) {
      case .all:
        return (start: null, end: null);
      case .last7Days:
        return (start: today.subtract(const Duration(days: 7)), end: null);
      case .last30Days:
        return (start: today.subtract(const Duration(days: 30)), end: null);
      case .thisYear:
        return (start: DateTime(now.year), end: null);
      case .custom:
        final end = state.customEnd;
        return (
          start: state.customStart,
          end: end == null ? null : DateTime(end.year, end.month, end.day + 1),
        );
    }
  }

  Future<void> _search({bool related = true}) async {
    final operationRef = ref;
    final seq = ++_seq;
    if (!state.hasSearch) {
      _request = null;
      unawaited(_findRelated());
      state = state.copyWith(
        results: [],
        totalCount: 0,
        isSearching: false,
        isLoadingMore: false,
        elapsed: null,
      );
      return;
    }
    // An in-flight loadMore exits at its seq check without clearing the flag.
    state = state.copyWith(isSearching: true, isLoadingMore: false);
    final stopwatch = Stopwatch()..start();
    final range = _resolveRange();
    final request = _request = DiarySearchQuery(
      _repository,
      state.query,
      DiarySearchFilter(
        categoryId: state.categoryId,
        tagName: state.tagName,
        placeId: state.placeId,
        start: range.start,
        endExclusive: range.end,
      ),
    );
    final keywords = request.keywords(sort: state.sort, limit: _pageSize);
    if (related) unawaited(_findRelated());
    final results = await keywords;
    final total = results.length < _pageSize
        ? results.length
        : await request.count();
    stopwatch.stop();
    if (!operationRef.mounted || seq != _seq) return;
    state = state.copyWith(
      results: results,
      totalCount: total,
      isSearching: false,
      elapsed: stopwatch.elapsed,
    );
  }

  Future<void> loadMore() async {
    final operationRef = ref;
    if (state.isSearching || state.isLoadingMore || !state.hasMore) return;
    final seq = _seq;
    state = state.copyWith(isLoadingMore: true);
    final next = await _request!.keywords(
      sort: state.sort,
      limit: _pageSize,
      offset: state.results.length,
    );
    if (!operationRef.mounted || seq != _seq) return;
    final results = [...state.results, ...next];
    state = state.copyWith(
      results: results,
      // The result set can shrink between queries; stop at the loaded count.
      totalCount: next.length < _pageSize ? results.length : state.totalCount,
      isLoadingMore: false,
    );
  }

  void clear() {
    _seq++;
    _stopRelated();
    _request = null;
    if (!ref.mounted) return;
    state = const DiarySearchState();
  }

  static const _historyMax = 12;

  void recordHistory() {
    final q = state.query.trim();
    if (q.isEmpty) return;
    final hist = MoodiaryKVs.searchHistory.get() ?? const <String>[];
    final next = [q, ...hist.where((e) => e != q)].take(_historyMax).toList();
    MoodiaryKVs.searchHistory.set(next);
  }

  void removeHistory(String q) {
    final hist = MoodiaryKVs.searchHistory.get() ?? const <String>[];
    MoodiaryKVs.searchHistory.set(hist.where((e) => e != q).toList());
  }

  void clearHistory() => MoodiaryKVs.searchHistory.set(const <String>[]);
}
