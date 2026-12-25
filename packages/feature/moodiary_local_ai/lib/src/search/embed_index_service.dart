import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import '../models/inference.dart';
import '../models/inference_request.dart';
import 'embed_chunker.dart';

typedef SemanticHit = ({
  String diaryId,
  double distance,
  int startOff,
  int len,
});

typedef _DiarySnapshot = ({String text, String header});

final class _ChunkPlan {
  _ChunkPlan({
    required this.span,
    required this.hash,
    this.retained,
    this.passage,
  });

  final ChunkSpan span;
  final String hash;
  final DiaryChunkRow? retained;
  final String? passage;
  Float32List? vector;
}

typedef _PreparedDiary = ({
  EmbedQueueRow item,
  _DiarySnapshot? snapshot,
  List<DiaryChunkRow> unused,
  List<_ChunkPlan> chunks,
});

class EmbedIndexService {
  EmbedIndexService(this._db, this._engine, this._openDiaries);

  final MoodiaryDatabase _db;
  final SemanticEmbedder _engine;
  final OpenDiaryRegistry _openDiaries;

  static const int _embedBatch = 16;

  Future<int>? _drain;
  bool _drainAgain = false;
  bool _disposed = false;

  bool get enabled => !_disposed;

  final progress = ValueNotifier<int?>(null);

  Future<({bool usable, bool complete})> coverage() async {
    if (!await _ready()) return (usable: false, complete: false);
    final ids = _db.searchChunkIds();
    final row = await _db
        .customSelect(
          'WITH eligible(id) AS (${ids.sql}) '
          'SELECT NOT EXISTS(SELECT 1 FROM embed_queue) AS complete, '
          'EXISTS(SELECT 1 FROM eligible WHERE EXISTS('
          'SELECT 1 FROM vec_diary_chunks WHERE rowid = eligible.id)) AS usable',
          variables: ids.introducedVariables,
        )
        .getSingle();
    return (
      usable: row.read<bool>('usable'),
      complete: row.read<bool>('complete'),
    );
  }

  String get _identity => '${_engine.modelId}:${_engine.dim}';

  Future<bool> _ready() async =>
      enabled &&
      MoodiaryKVs.embeddingIndexIdentity.get() == _identity &&
      await _db.hasVectorTable();

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _engine.cancel();
    await _drain;
  }

  Future<int> drain() async {
    if (!enabled) return 0;
    if (_drain != null) {
      // A watcher timer can fire while a long backfill still owns the engine.
      _drainAgain = true;
      return 0;
    }
    try {
      _drain = _processQueue();
      return await _drain!;
    } finally {
      progress.value = null;
      _drain = null;
      if (_drainAgain) {
        _drainAgain = false;
        unawaited(drain());
      }
    }
  }

  Future<int> _processQueue() async {
    var processed = 0;
    try {
      if (!await _ready()) await _resetForRebuild();
      if (!enabled) return 0;
      final count = _db.embedQueue.diaryId.count();
      final row = await (_db.selectOnly(
        _db.embedQueue,
      )..addColumns([count])).getSingle();
      final total = row.read(count) ?? 0;
      if (total > 0) progress.value = 0;
      // Leave failed and superseded entries for the next watcher pass.
      final cutoff = dbTime(DateTime.timestamp());
      EmbedQueueRow? cursor;
      while (enabled) {
        final after = cursor;
        final queued =
            await (_db.select(_db.embedQueue)
                  ..where(
                    (q) =>
                        q.diaryId.isNotIn(_openDiaries.editingSnapshot()) &
                        q.enqueuedAt.isSmallerOrEqualValue(cutoff) &
                        (after == null
                            ? const Constant(true)
                            : q.enqueuedAt.isBiggerThanValue(after.enqueuedAt) |
                                  (q.enqueuedAt.equals(after.enqueuedAt) &
                                      q.diaryId.isBiggerThanValue(
                                        after.diaryId,
                                      ))),
                  )
                  ..orderBy([
                    (q) => OrderingTerm.asc(q.enqueuedAt),
                    (q) => OrderingTerm.asc(q.diaryId),
                  ])
                  ..limit(_embedBatch))
                .get();
        if (queued.isEmpty) break;

        final ids = [for (final item in queued) item.diaryId];
        final snapshots = await _loadSnapshots(ids);
        final oldRows = await (_db.select(
          _db.diaryChunks,
        )..where((c) => c.diaryId.isIn(ids))).get();
        final oldByDiary = <String, List<DiaryChunkRow>>{};
        for (final chunk in oldRows) {
          (oldByDiary[chunk.diaryId] ??= []).add(chunk);
        }

        final batch = <_PreparedDiary>[];
        var missingCount = 0;
        for (final item in queued) {
          final plan = _prepareDiary(
            item,
            snapshots[item.diaryId],
            oldByDiary[item.diaryId] ?? const [],
          );
          final missing = plan.chunks.where((c) => c.passage != null).length;
          if (batch.isNotEmpty && missingCount + missing > _embedBatch) {
            break;
          }
          batch.add(plan);
          missingCount += missing;
          cursor = item;
        }

        await _embedPlans(batch);
        if (!enabled) break;
        await _commitBatch(batch);
        processed += batch.length;
        if (total > 0) progress.value = min(100, processed * 100 ~/ total);
      }
      return processed;
    } on InferenceCancelled {
      return processed;
    } on InferenceOutOfMemory {
      return processed;
    } catch (e, s) {
      if (!enabled) return 0;
      logger.e('embed drain failed', error: e, stackTrace: s);
      return processed;
    }
  }

  /// The nearest diaries, closest first. Null when the index is unavailable.
  Future<List<SemanticHit>?> search(
    DiarySearchQuery query, {
    InferenceRequest? request,
    required int limit,
  }) async {
    if (!await _ready()) return null;
    final vector = _f32Blob(
      await _engine.embedQuery(query.text, request: request),
    );
    if (!enabled || request?.cancelled == true) return null;
    final best = <String, SemanticHit>{};
    // vec0 caps k at 4096. Remove whole winning diaries between passes.
    final k = min(4096, limit * 6);
    while (best.length < limit) {
      final ids = _db.searchChunkIds(
        filter: query.filter,
        excludeIds: best.keys,
      );
      final rows = await _db
          .customSelect(
            'SELECT v.distance, c.diary_id, c.start_off, c.len '
            'FROM vec_diary_chunks v JOIN diary_chunks c ON c.rid = v.rowid '
            'WHERE v.embedding MATCH ? AND k = ? AND v.rowid IN (${ids.sql}) '
            'ORDER BY v.distance, c.rid',
            variables: [
              Variable(vector),
              Variable(k),
              ...ids.introducedVariables,
            ],
          )
          .get();
      for (final row in rows) {
        final id = row.read<String>('diary_id');
        best.putIfAbsent(
          id,
          () => (
            diaryId: id,
            distance: row.read<double>('distance'),
            startOff: row.read<int>('start_off'),
            len: row.read<int>('len'),
          ),
        );
        if (best.length == limit) break;
      }
      if (rows.length < k) break;
    }
    return best.values.toList();
  }

  Future<Map<String, _DiarySnapshot>> _loadSnapshots(List<String> ids) async {
    if (ids.isEmpty) return const {};
    final placeholders = List.filled(ids.length, '?').join(', ');
    final vars = [for (final id in ids) Variable.withString(id)];
    final diaryRows = await _db
        .customSelect(
          'SELECT d.id, d.content_text, d.time, c.name AS category_name '
          'FROM diaries d '
          'LEFT JOIN categories c ON c.id = d.category_id AND c.deleted = 0 '
          'WHERE d.show = 1 AND d.id IN ($placeholders)',
          variables: vars,
        )
        .get();
    if (diaryRows.isEmpty) return const {};
    final tagRows = await _db
        .customSelect(
          'SELECT dt.diary_id, t.name '
          'FROM diary_tags dt JOIN tags t ON t.id = dt.tag_id '
          'WHERE t.deleted = 0 AND dt.diary_id IN ($placeholders) '
          'ORDER BY dt.diary_id, dt.seq',
          variables: vars,
        )
        .get();
    final tagsByDiary = <String, List<String>>{};
    for (final row in tagRows) {
      (tagsByDiary[row.read<String>('diary_id')] ??= []).add(
        row.read<String>('name'),
      );
    }
    return {
      for (final row in diaryRows)
        row.read<String>('id'): (
          text: row.read<String>('content_text'),
          header: formatHeader(
            row.read<int>('time'),
            row.readNullable<String>('category_name'),
            tagsByDiary[row.read<String>('id')] ?? const [],
          ),
        ),
    };
  }

  static const int _maxHeaderChars = 150;

  static String formatHeader(int time, String? category, List<String> tags) {
    final local = dbToTime(time).toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    final date =
        '${local.year.toString().padLeft(4, '0')}-${two(local.month)}-${two(local.day)}';
    final categoryName = category?.trim() ?? '';
    final raw = [
      date,
      if (categoryName.isNotEmpty) categoryName,
      if (tags.isNotEmpty) [for (final tag in tags) '#$tag'].join(' '),
    ].join(' · ');
    if (raw.length <= _maxHeaderChars) return raw;
    var end = _maxHeaderChars;
    if (splitsUtf16Surrogate(raw, end)) end--;
    return raw.substring(0, end).trimRight();
  }

  _PreparedDiary _prepareDiary(
    EmbedQueueRow item,
    _DiarySnapshot? snapshot,
    List<DiaryChunkRow> old,
  ) {
    final reusable = <String, List<DiaryChunkRow>>{};
    for (final chunk in old) {
      (reusable[chunk.textHash] ??= []).add(chunk);
    }
    final text = snapshot?.text ?? '';
    final spans = snapshot == null ? const <ChunkSpan>[] : chunkOffsets(text);
    final chunks = <_ChunkPlan>[];
    for (final span in spans) {
      final body = MediaMarkup.strip(
        text.substring(span.start, span.start + span.len),
      );
      final passage = '${snapshot!.header}\n$body';
      final hash = _hash(passage);
      final matches = reusable[hash];
      if (matches != null && matches.isNotEmpty) {
        chunks.add(
          _ChunkPlan(span: span, hash: hash, retained: matches.removeLast()),
        );
      } else {
        chunks.add(_ChunkPlan(span: span, hash: hash, passage: passage));
      }
    }
    return (
      item: item,
      snapshot: snapshot,
      unused: [for (final rows in reusable.values) ...rows],
      chunks: chunks,
    );
  }

  Future<void> _embedPlans(List<_PreparedDiary> plans) async {
    final targets = [
      for (final plan in plans)
        for (final chunk in plan.chunks)
          if (chunk.passage != null) chunk,
    ];
    for (var i = 0; i < targets.length; i += _embedBatch) {
      if (!enabled) return;
      final slice = targets.sublist(i, min(i + _embedBatch, targets.length));
      final values = await _engine.embedPassages([
        for (final chunk in slice) chunk.passage!,
      ]);
      if (values.length != slice.length) {
        throw StateError('Invalid embedding count');
      }
      for (final (j, chunk) in slice.indexed) {
        chunk.vector = values[j];
      }
    }
  }

  Future<void> _commitBatch(List<_PreparedDiary> plans) async {
    await _db.transaction(() async {
      if (!enabled || MoodiaryKVs.embeddingIndexIdentity.get() != _identity) {
        return;
      }
      final current = await _loadSnapshots([
        for (final plan in plans) plan.item.diaryId,
      ]);
      for (final plan in plans) {
        final id = plan.item.diaryId;
        if (current[id] != plan.snapshot) continue;
        final claimed =
            await (_db.delete(_db.embedQueue)..where(
                  (q) =>
                      q.diaryId.equals(id) &
                      q.enqueuedAt.equals(plan.item.enqueuedAt),
                ))
                .go();
        if (claimed != 1) continue;

        // Vacate the UNIQUE(diary_id, seq) slots before moving retained rows.
        if (plan.unused.isNotEmpty ||
            plan.chunks.any((c) => c.retained != null)) {
          await _db.customStatement(
            'UPDATE diary_chunks SET seq = -seq - 1 WHERE diary_id = ?',
            [id],
          );
        }
        for (final chunk in plan.unused) {
          await _db.customStatement(
            'DELETE FROM vec_diary_chunks WHERE rowid = ?',
            [chunk.rid],
          );
          await (_db.delete(
            _db.diaryChunks,
          )..where((c) => c.rid.equals(chunk.rid))).go();
        }
        for (final (i, chunk) in plan.chunks.indexed) {
          if (chunk.retained case final retained?) {
            await (_db.update(
              _db.diaryChunks,
            )..where((c) => c.rid.equals(retained.rid))).write(
              DiaryChunksCompanion(
                seq: Value(i),
                startOff: Value(chunk.span.start),
                len: Value(chunk.span.len),
              ),
            );
            continue;
          }
          final rid = await _db
              .into(_db.diaryChunks)
              .insert(
                DiaryChunksCompanion.insert(
                  diaryId: id,
                  seq: i,
                  startOff: chunk.span.start,
                  len: chunk.span.len,
                  textHash: chunk.hash,
                ),
              );
          await _db.customStatement(
            'INSERT INTO vec_diary_chunks(rowid, embedding) VALUES (?, ?)',
            [rid, _f32Blob(chunk.vector!)],
          );
        }
      }
    });
  }

  Future<void> _resetForRebuild() async {
    await _db.transaction(() async {
      await _db.clearEmbeddingIndex();
      await _db.customStatement(
        'CREATE VIRTUAL TABLE vec_diary_chunks '
        'USING vec0(embedding float[${_engine.dim}] distance_metric=cosine)',
      );
      await _db.customStatement(
        'INSERT INTO embed_queue(diary_id, enqueued_at) '
        'SELECT id, ? FROM diaries WHERE show = 1',
        [dbTime(DateTime.timestamp())],
      );
      // Inside the transaction, so the next edit is already queued.
      if (enabled) MoodiaryKVs.embeddingIndexIdentity.set(_identity);
    });
  }

  static String _hash(String text) => md5.convert(utf8.encode(text)).toString();

  static Uint8List _f32Blob(Float32List v) =>
      v.buffer.asUint8List(v.offsetInBytes, v.lengthInBytes);
}
