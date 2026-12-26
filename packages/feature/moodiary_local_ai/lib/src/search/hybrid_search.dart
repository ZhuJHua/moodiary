import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_models/moodiary_models.dart';

import '../models/inference.dart';
import '../models/inference_request.dart';
import 'embed_chunker.dart';
import 'embed_index_service.dart';

typedef _Match = ({SemanticHit match, Diary diary});

/// [capped] means more diaries may lie within the cutoff.
typedef _Nearest = ({List<_Match> hits, bool capped, bool full});

class HybridSearch implements SemanticSearch {
  HybridSearch(this.index, {this.reranker});

  final EmbedIndexService index;
  final Reranker? reranker;

  static const _window = 50;
  static const _maxDistance = 0.62;
  static const _minScore = 0.01;
  static const _rrfK = 60;
  static const _rerankLimit = 20;

  @override
  Future<({bool usable, bool complete})> coverage() => index.coverage();

  @override
  Future<RankedDiaries?> rank(
    DiarySearchQuery query, {
    bool meaningOnly = false,
    int fillTo = 0,
  }) async {
    if (query.text.isEmpty) return null;
    final (words, nearest) = await (
      meaningOnly
          ? Future.value(<DiarySearchHit>[])
          : query.keywords(limit: _window),
      _nearest(query),
    ).wait;
    if (nearest == null) return null;
    final candidates = nearest.hits;
    final byWords = {for (final hit in words) hit.diary.id: hit};
    // A vector winner may also match FTS beyond its voting window.
    if (words.length == _window) {
      final extra = candidates
          .map((c) => c.diary.id)
          .where((id) => !byWords.containsKey(id));
      if (extra.isNotEmpty) {
        for (final hit in await query.keywords(
          limit: _window,
          onlyIds: extra,
        )) {
          byWords[hit.diary.id] = hit;
        }
      }
    }
    var head = _fuse(words, [
      for (final c in candidates)
        if (c.match.distance <= _maxDistance) _matched(c, byWords[c.diary.id]),
    ]);
    final found = {for (final hit in head) hit.diary.id};
    var filler = <DiarySearchHit>[];
    var reranked = false;
    var rerankCapped = false;
    if (reranker != null) {
      final bySemantic = {for (final c in candidates) c.diary.id: c};
      final all = [
        ...head,
        for (final c in candidates)
          if (!found.contains(c.diary.id)) _matched(c, byWords[c.diary.id]),
      ];
      final scored = await _rerank(
        query,
        all.take(_rerankLimit).toList(),
        bySemantic,
      );
      if (scored != null) {
        reranked = true;
        rerankCapped = all.skip(_rerankLimit).any((hit) => !hit.keyword);
        head = [
          ...scored,
          for (final hit in head.skip(_rerankLimit))
            if (hit.keyword) hit,
        ];
      }
    }
    if (!reranked) {
      filler = [
        for (final c in candidates)
          if (!found.contains(c.diary.id)) _matched(c, null),
      ].take(max(0, fillTo - head.length)).toList();
    }
    final countWords = words.length < _window
        ? words.length
        : await query.count();
    return RankedDiaries(
      [...head, ...filler],
      countWords + head.where((hit) => !hit.keyword).length,
      nearest.capped ||
          (reranked && nearest.full) ||
          words.length == _window ||
          rerankCapped,
      nearest: {for (final hit in filler) hit.diary.id},
    );
  }

  @override
  RelatedRun related(DiarySearchQuery query) {
    final request = InferenceRequest();
    return (result: _related(query, request), cancel: request.cancel);
  }

  Future<List<DiarySearchHit>> _related(
    DiarySearchQuery query,
    InferenceRequest request,
  ) async {
    final candidates = (await _nearest(query, request))?.hits;
    if (candidates == null || reranker == null) return const [];
    final words = {
      for (final hit in await query.keywords(
        limit: _window,
        onlyIds: candidates.map((c) => c.diary.id),
      ))
        hit.diary.id,
    };
    final others = candidates
        .where((c) => !words.contains(c.diary.id))
        .take(_rerankLimit)
        .toList();
    return await _rerank(
          query,
          [for (final c in others) _matched(c, null)],
          {for (final c in others) c.diary.id: c},
          request: request,
        ) ??
        const [];
  }

  Future<List<DiarySearchHit>?> _rerank(
    DiarySearchQuery query,
    List<DiarySearchHit> pool,
    Map<String, _Match> bySemantic, {
    InferenceRequest? request,
  }) async {
    final model = reranker;
    if (model == null || pool.isEmpty || request?.cancelled == true) {
      return null;
    }
    final meta = await query.metadataNames([for (final hit in pool) hit.diary]);
    if (request?.cancelled == true) return null;
    final scores = await _attempt(
      () => model.rerank(query.text, [
        for (final hit in pool)
          _withHeader(hit.diary, switch (bySemantic[hit.diary.id]) {
            final c? => _passage(c, margin: 48),
            null => _cleanExcerpt(hit),
          }, meta),
      ], request: request),
    );
    if (scores == null || scores.length != pool.length) return null;
    // The bar is absolute so that one diary never hides another.
    final order = [
      for (final (i, score) in scores.indexed)
        if (pool[i].keyword || score >= _minScore) i,
    ];
    mergeSort(order, compare: (a, b) => scores[b].compareTo(scores[a]));
    return [for (final i in order) pool[i]];
  }

  String _withHeader(
    Diary diary,
    String body,
    ({Map<String, String> categories, Map<String, String> tags}) meta,
  ) {
    final header = EmbedIndexService.formatHeader(
      dbTime(diary.time),
      diary.categoryId == null ? null : meta.categories[diary.categoryId!],
      [for (final id in diary.tagIds) ?meta.tags[id]],
    );
    return '$header\n$body';
  }

  String _passage(_Match candidate, {int margin = 0}) {
    final (:match, :diary) = candidate;
    final text = diary.contentText;
    var start = (match.startOff - margin).clamp(0, text.length);
    var end = (match.startOff + match.len + margin).clamp(start, text.length);
    if (splitsUtf16Surrogate(text, start)) start--;
    if (splitsUtf16Surrogate(text, end)) end++;
    return MediaMarkup.strip(text.substring(start, end));
  }

  String _cleanExcerpt(DiarySearchHit hit) {
    final excerpt = hit.excerpt
        .replaceAll(searchHitStart, '')
        .replaceAll(searchHitEnd, '')
        .trim();
    return excerpt.isNotEmpty
        ? excerpt
        : MediaMarkup.strip(hit.diary.contentText);
  }

  DiarySearchHit _matched(_Match candidate, DiarySearchHit? word) =>
      DiarySearchHit(
        diary: candidate.diary,
        keyword: word != null,
        excerpt: word?.excerpt ?? _passage(candidate),
        similarity: (1 - candidate.match.distance).clamp(-1.0, 1.0),
      );

  /// Reciprocal rank fusion. Ties keep keyword order first.
  List<DiarySearchHit> _fuse(
    List<DiarySearchHit> words,
    List<DiarySearchHit> meanings,
  ) {
    final hits = <String, DiarySearchHit>{};
    final scores = <String, double>{};
    for (final list in [words, meanings]) {
      for (final (i, hit) in list.indexed) {
        final id = hit.diary.id;
        hits[id] = hit;
        scores[id] = (scores[id] ?? 0) + 1 / (_rrfK + 1 + i);
      }
    }
    final ids = scores.keys.toList();
    mergeSort(ids, compare: (a, b) => scores[b]!.compareTo(scores[a]!));
    return [for (final id in ids) hits[id]!];
  }

  /// The nearest visible diaries, closest first. Null when unavailable.
  Future<_Nearest?> _nearest(
    DiarySearchQuery query, [
    InferenceRequest? request,
  ]) => _attempt(() async {
    final hits = await index.search(query, request: request, limit: _window);
    if (hits == null) return null;
    final byId = {
      for (final d in await query.candidates(hits.map((hit) => hit.diaryId)))
        d.id: d,
    };
    if (request?.cancelled == true) return null;
    return (
      hits: [
        for (final match in hits)
          if (byId[match.diaryId] case final diary?)
            (match: match, diary: diary),
      ],
      capped: hits.length == _window && hits.last.distance <= _maxDistance,
      full: hits.length == _window,
    );
  });

  /// Null when the model is busy, stopped or failing.
  Future<T?> _attempt<T>(Future<T?> Function() run) async {
    try {
      return await run();
    } on InferenceCancelled {
      return null;
    } on InferenceOutOfMemory {
      return null;
    } catch (e, s) {
      logger.e('Semantic search failed', error: e, stackTrace: s);
      return null;
    }
  }
}
