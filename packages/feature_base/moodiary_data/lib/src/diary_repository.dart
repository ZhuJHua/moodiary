import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:drift/drift.dart';
import 'package:drift/extensions/fts5.dart';
import 'package:meta/meta.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import 'db/database.dart';
import 'db/db_codec.dart';
import 'diary_content.dart';
import 'diary_derive.dart';
import 'media_item.dart';

enum IndexMode { inline, skip }

@immutable
class DiaryWindowPage {
  DiaryWindowPage({
    required List<DiarySummary> items,
    required this.hasMoreBefore,
    required this.hasMoreAfter,
    required this.resolvedAnchorId,
  }) : items = List.unmodifiable(items);

  final List<DiarySummary> items;
  final bool hasMoreBefore;
  final bool hasMoreAfter;
  final String? resolvedAnchorId;
}

typedef _DiaryCursor = ({int stamp, String id});

typedef PlaceFootprint = ({int count, DateTime first, DateTime last});

DiarySummary diarySummaryFromDiary(Diary diary) {
  final heading = TiptapContent.extractLeadHeading(diary.content);
  return _diarySummary(
    id: diary.id,
    heading: heading,
    contentPreview: diaryPlainPreview(diary.contentText, heading: heading),
    time: diary.time,
    lastModified: diary.lastModified,
    mood: diary.mood,
    weatherIcon: diary.weather?.icon,
    weatherTemp: diary.weather?.temp,
    placeId: diary.placeId,
    aspect: diary.aspect,
    videos: diary.videoName,
    images: diary.imageName,
    audioCount: diary.audioName.length,
    fileCount: diary.fileName.length,
  );
}

DiarySummary _diarySummary({
  required String id,
  required String heading,
  required String contentPreview,
  required DateTime time,
  required DateTime lastModified,
  required DiaryMood? mood,
  required String? weatherIcon,
  required String? weatherTemp,
  required String? placeId,
  required double? aspect,
  required List<String> videos,
  required List<String> images,
  required int audioCount,
  required int fileCount,
}) => DiarySummary(
  id: id,
  heading: heading,
  contentPreview: contentPreview,
  time: time,
  lastModified: lastModified,
  mood: mood,
  weatherIcon: weatherIcon,
  weatherTemp: weatherTemp,
  placeId: placeId,
  aspect: aspect,
  visualMedia: [
    for (final name in videos.take(3))
      DiaryVisualMedia(name: name, isVideo: true),
    for (final name in images.take(3 - min(3, videos.length)))
      DiaryVisualMedia(name: name, isVideo: false),
  ],
  moreVisualCount: max(0, videos.length + images.length - 3),
  audioCount: audioCount,
  fileCount: fileCount,
);

class DiaryRepository {
  DiaryRepository(this._db);

  final MoodiaryDatabase _db;

  // SQLite 变量数上限 32766，留足余量
  static const int _inChunk = 5000;

  final StreamController<DiaryEvent> _events =
      StreamController<DiaryEvent>.broadcast();

  Stream<DiaryEvent> get diaryEvents => _events.stream;

  Future<void> dispose() => _events.close();

  static Diary _toDiary(
    DiaryRow r, {
    required List<String> images,
    required List<String> audios,
    required List<String> videos,
    required List<String> files,
    required List<String> tagIds,
  }) {
    final icon = r.weatherIcon;
    return Diary(
      id: r.id,
      categoryId: r.categoryId,
      content: r.content,
      contentText: r.contentText,
      time: dbToTime(r.time),
      lastModified: dbToTime(r.lastModified),
      show: r.show != 0,
      mood: DiaryMood.fromScore(r.moodLevel),
      weather: icon == null
          ? null
          : DiaryWeather(
              icon: icon,
              temp: r.weatherTemp,
              text: r.weatherText ?? '',
            ),
      imageName: images,
      audioName: audios,
      videoName: videos,
      fileName: files,
      tagIds: tagIds,
      placeId: r.placeId,
      type: r.type,
      aspect: r.aspect,
    );
  }

  static DiariesCompanion _toCompanion(Diary d) => DiariesCompanion.insert(
    id: d.id,
    categoryId: Value(d.categoryId),
    heading: Value(TiptapContent.extractLeadHeading(d.content)),
    content: d.content,
    contentText: d.contentText,
    time: dbTime(d.time),
    lastModified: dbTime(d.lastModified),
    show: d.show ? 1 : 0,
    moodLevel: Value(d.mood?.score),
    type: d.type,
    aspect: Value(d.aspect),
    placeId: Value(d.placeId),
    weatherIcon: Value(d.weather?.icon),
    weatherTemp: Value(d.weather?.temp),
    weatherText: Value(d.weather?.text),
  );

  Future<List<Diary>> _assemble(List<DiaryRow> rows) async {
    if (rows.isEmpty) return const [];
    final mediaById = <String, Map<String, List<String>>>{};
    final tagsById = <String, List<String>>{};
    final ids = [for (final r in rows) r.id];
    for (var start = 0; start < ids.length; start += _inChunk) {
      final chunk = ids.sublist(start, min(start + _inChunk, ids.length));
      final mediaFuture =
          (_db.select(_db.diaryMedia)
                ..where((m) => m.diaryId.isIn(chunk))
                ..orderBy([(m) => OrderingTerm(expression: m.seq)]))
              .get();
      final tagsFuture =
          (_db.select(_db.diaryTags)
                ..where((t) => t.diaryId.isIn(chunk))
                ..orderBy([(t) => OrderingTerm(expression: t.seq)]))
              .get();
      await Future.wait<Object?>([mediaFuture, tagsFuture]);
      for (final m in await mediaFuture) {
        mediaById
            .putIfAbsent(m.diaryId, () => {})
            .putIfAbsent(m.kind, () => [])
            .add(m.fileName);
      }
      for (final t in await tagsFuture) {
        tagsById.putIfAbsent(t.diaryId, () => []).add(t.tagId);
      }
    }
    return [
      for (final r in rows)
        _toDiary(
          r,
          images: mediaById[r.id]?['image'] ?? const [],
          audios: mediaById[r.id]?['audio'] ?? const [],
          videos: mediaById[r.id]?['video'] ?? const [],
          files: mediaById[r.id]?['file'] ?? const [],
          tagIds: tagsById[r.id] ?? const [],
        ),
    ];
  }

  Future<int> _upsertRow(Diary d) async {
    final companion = _toCompanion(d);
    final row = await _db
        .into(_db.diaries)
        .insertReturning(
          companion,
          onConflict: DoUpdate((_) => companion, target: [_db.diaries.id]),
        );
    return row.rid;
  }

  Future<void> _syncChildren(Diary d, [DiaryContent? derived]) async {
    await (_db.delete(
      _db.diaryMedia,
    )..where((m) => m.diaryId.equals(d.id))).go();
    await (_db.delete(
      _db.diaryTags,
    )..where((t) => t.diaryId.equals(d.id))).go();
    final mediaNames = (derived ?? DiaryContent.of(d)).mediaNames;
    await _db.batch((b) {
      b.insertAll(_db.diaryMedia, [
        for (final (kind, names) in [
          ('image', d.imageName),
          ('audio', d.audioName),
          ('video', d.videoName),
          ('file', d.fileName),
        ])
          for (var i = 0; i < names.length; i++)
            DiaryMediaCompanion.insert(
              diaryId: d.id,
              kind: kind,
              seq: i,
              fileName: names[i],
              name: Value(mediaNames[names[i]]),
            ),
      ]);
      b.insertAll(_db.diaryTags, [
        for (final (seq, id) in d.tagIds.indexed)
          DiaryTagsCompanion.insert(diaryId: d.id, seq: seq, tagId: id),
      ]);
    });
    await _db.refreshTagsText([d.id]);
  }

  Future<void> _applyLinks(String id, List<String> links) async {
    await (_db.delete(_db.diaryLinks)..where((l) => l.srcId.equals(id))).go();
    if (links.isEmpty) return;
    await _db.batch((b) {
      b.insertAll(_db.diaryLinks, [
        for (final dst in links)
          DiaryLinksCompanion.insert(srcId: id, dstId: dst),
      ]);
    });
  }

  Future<void> insertADiary(
    Diary diary, {
    bool fromSync = false,
    IndexMode index = .inline,
  }) => insertDiaries([diary], fromSync: fromSync, index: index);

  // contentText 一律由正文重新生成，不信任调用方（同步、导入）带来的值
  static (Diary, DiaryContent) _canonical(Diary d, [DiaryContent? derived]) {
    final tagIds = d.tagIds.toSet();
    if (tagIds.length != d.tagIds.length) {
      d = d.copyWith(tagIds: tagIds.toList());
    }
    derived ??= DiaryContent.of(d);
    final content = derived.normalizedContent;
    if (!identical(content, d.content)) {
      final next = d.copyWith(content: content);
      final nextDerived = DiaryContent.of(next);
      return (_rederived(next, nextDerived), nextDerived);
    }
    final text = derived.plainText;
    return (text == d.contentText ? d : d.copyWith(contentText: text), derived);
  }

  static Diary _rederived(Diary d, [DiaryContent? derived]) {
    derived ??= DiaryContent.of(d);
    final media = derived.media;
    return d.copyWith(
      contentText: derived.plainText,
      imageName: media.images,
      audioName: media.audios,
      videoName: media.videos,
      fileName: media.files,
    );
  }

  Future<void> insertDiaries(
    List<Diary> incoming, {
    bool fromSync = false,
    IndexMode index = .inline,
  }) async {
    if (incoming.isEmpty) return;
    final diaries = [for (final d in incoming) _canonical(d)];
    await _db.transaction(() async {
      for (final (diary, derived) in diaries) {
        await _upsertRow(diary);
        await _syncChildren(diary, derived);
        if (index == .inline) {
          await _applyLinks(diary.id, derived.links);
        }
      }
      await (_db.delete(_db.tombstones)..where(
            (t) => t.key.isIn([
              for (final (diary, _) in diaries)
                SyncTombstone.diaryKey(diary.id),
            ]),
          ))
          .go();
      if (index == .inline) {
        await _enqueueEmbed([for (final (diary, _) in diaries) diary.id]);
      }
    });
    for (final (diary, _) in diaries) {
      _events.add(DiaryCreated(diary, fromSync: fromSync));
    }
  }

  Future<void> updateADiary({
    required Diary newDiary,
    IndexMode index = .inline,
    bool fromSync = false,
  }) async {
    var derived = DiaryContent.of(newDiary);
    assert(() {
      if (index == .skip) return true;
      final media = derived.media;
      return _sameNameSet(newDiary.imageName, media.images) &&
          _sameNameSet(newDiary.videoName, media.videos) &&
          _sameNameSet(newDiary.audioName, media.audios) &&
          _sameNameSet(newDiary.fileName, media.files);
    }(), '媒体列与正文引用不一致：写入方漏了 withDerivedMedia（见 diary_derive.dart）');
    (newDiary, derived) = _canonical(newDiary, derived);
    await _db.transaction(() async {
      await _upsertRow(newDiary);
      await _syncChildren(newDiary, derived);
      if (index == .inline) {
        await _applyLinks(newDiary.id, derived.links);
        await _enqueueEmbed([newDiary.id]);
      }
    });
    _events.add(DiaryUpdated(newDiary, fromSync: fromSync));
  }

  Future<int> renameMedia(MediaType type, String fileName, String? name) async {
    final trimmed = name?.trim();
    final value = trimmed == null || trimmed.isEmpty ? null : trimmed;
    final nodeType = type == .file ? 'attachment' : type.value;
    final m = _db.diaryMedia;
    final referencing = _db.selectOnly(m, distinct: true)
      ..addColumns([m.diaryId])
      ..where(m.kind.equals(type.value) & m.fileName.equals(fileName));
    final written = await _db.transaction(() async {
      final rows =
          await (_db.select(_db.diaries)..where(
                (d) =>
                    d.id.isInQuery(referencing) &
                    d.type.equals(DiaryType.tiptap.value),
              ))
              .get();
      final out = <Diary>[];
      for (final diary in await _assemble(rows)) {
        final content = TiptapContent.mapMediaNames(
          diary.content,
          (t, src, current) =>
              t == nodeType && src == fileName ? value : current,
        );
        if (identical(content, diary.content)) continue;
        final edited = touched(diary.copyWith(content: content));
        final derived = DiaryContent.of(edited);
        final next = _rederived(edited, derived);
        await _upsertRow(next);
        await _syncChildren(next, derived);
        out.add(next);
      }
      await _enqueueEmbed(out.map((diary) => diary.id));
      return out;
    });
    for (final diary in written) {
      _events.add(DiaryUpdated(diary));
    }
    return written.length;
  }

  Future<void> setVisibility(Diary diary, {required bool show}) => updateADiary(
    newDiary: diary.copyWith(show: show, lastModified: .timestamp()),
    index: .skip,
  );

  Future<bool> deleteADiary(String id) async {
    final diary = await getDiaryByBusinessId(id);
    if (diary == null) return false;
    await _tombstoneAndDelete(diary);
    await _cleanLocalMedia(diary);
    return true;
  }

  Future<SyncTombstone> tombstoneDiaryForSync(
    Diary diary, {
    bool fromSync = false,
  }) => _tombstoneAndDelete(diary, fromSync: fromSync);

  Future<SyncTombstone> _tombstoneAndDelete(
    Diary diary, {
    bool fromSync = false,
  }) async {
    final tombstone = SyncTombstone.forDiary(diary.id, at: .timestamp());
    await _db.transaction(() async {
      await _deleteRow(diary.id);
      await _db
          .into(_db.tombstones)
          .insertOnConflictUpdate(_tombstoneCompanion(tombstone));
    });
    _events.add(DiaryDeleted(diary.id, fromSync: fromSync));
    return tombstone;
  }

  static TombstonesCompanion _tombstoneCompanion(SyncTombstone t) =>
      TombstonesCompanion.insert(
        key: t.key,
        timeMs: t.timeMs,
        pushedBackendsJson: Value(dbStringList(t.pushedBackends)),
      );

  Future<void> _deleteRow(String id) async {
    final deleted = await (_db.delete(
      _db.diaries,
    )..where((d) => d.id.equals(id))).go();
    if (deleted == 0) return;
    await _enqueueEmbed([id]);
  }

  Future<void> _enqueueEmbed(Iterable<String> ids) async {
    final at = dbTime(.timestamp());
    await _db.batch((b) {
      b.insertAllOnConflictUpdate(_db.embedQueue, [
        for (final id in ids)
          EmbedQueueCompanion.insert(diaryId: id, enqueuedAt: at),
      ]);
    });
  }

  Future<void> deleteDiariesByIds(List<String> ids) async {
    if (ids.isEmpty) return;
    await _db.transaction(() async {
      for (final id in ids) {
        await _deleteRow(id);
      }
    });
    for (final id in ids) {
      _events.add(DiaryDeleted(id));
    }
  }

  Future<bool> hardDeleteDiary(String id) async {
    final diary = await getDiaryByBusinessId(id);
    if (diary == null) return false;
    await _cleanLocalMedia(diary);
    await deleteDiariesByIds([id]);
    return true;
  }

  static Future<void> _cleanLocalMedia(Diary diary) async {
    for (final name in diary.imageName) {
      try {
        await AppFiles.deleteImage(name);
      } catch (_) {}
    }
    for (final name in diary.audioName) {
      try {
        await AppFiles.deleteFile(AppFiles.getRealPath('audio', name));
      } catch (_) {}
    }
    for (final name in diary.videoName) {
      try {
        await AppFiles.deleteFile(AppFiles.getRealPath('video', name));
        final thumbName = AppFiles.thumbnailNameOf(name);
        if (thumbName != null) {
          await AppFiles.deleteFile(AppFiles.getRealPath('video', thumbName));
        }
      } catch (_) {}
    }
    for (final name in diary.fileName) {
      try {
        await AppFiles.deleteFile(AppFiles.getRealPath('file', name));
      } catch (_) {}
    }
  }

  SimpleSelectStatement<Diaries, DiaryRow> _visible() =>
      _db.select(_db.diaries)..where((d) => d.show.equals(1));

  List<OrderClauseGenerator<Diaries>> _diaryOrdering(
    DiarySort sort, {
    bool reverse = false,
  }) {
    final mode = (sort == .timeAsc) != reverse
        ? OrderingMode.asc
        : OrderingMode.desc;
    return [
      (diary) => OrderingTerm(
        expression: sort == .lastModifiedDesc ? diary.lastModified : diary.time,
        mode: mode,
      ),
      (diary) => OrderingTerm(expression: diary.id, mode: mode),
    ];
  }

  void _orderBy(SimpleSelectStatement<Diaries, DiaryRow> q, DiarySort sort) =>
      q.orderBy(_diaryOrdering(sort));

  static const _uncategorized = CustomExpression<bool>(
    '(diaries.category_id IS NULL OR NOT EXISTS (SELECT 1 FROM categories c '
    'WHERE c.id = diaries.category_id AND c.deleted = 0))',
  );

  Expression<bool>? _homeFilter(
    String? categoryId,
    bool uncategorized,
    String? tagName,
  ) {
    assert(!(uncategorized && categoryId != null));
    assert(tagName == null || (!uncategorized && categoryId == null));
    if (uncategorized) return _uncategorized;
    if (categoryId != null) return _db.diaries.categoryId.equals(categoryId);
    return tagName == null ? null : _hasLiveTag(tagName);
  }

  Expression<bool> _hasLiveTag(String tagName) {
    final links = _db.diaryTags;
    final tags = _db.tags;
    final matchingDiaries = _db.selectOnly(links)
      ..addColumns([links.diaryId])
      ..join([
        innerJoin(tags, tags.id.equalsExp(links.tagId), useColumns: false),
      ])
      ..where(tags.name.equals(tagName) & tags.deleted.equals(0));
    return _db.diaries.id.isInQuery(matchingDiaries);
  }

  Future<List<Diary>> getDiaryByCategory({
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
    int? offset,
    int? limit,
    DiarySort sort = .timeDesc,
  }) async {
    final q = _visible();
    final filter = _homeFilter(categoryId, uncategorized, tagName);
    if (filter != null) q.where((_) => filter);
    _orderBy(q, sort);
    if (limit != null) q.limit(limit, offset: offset);
    return _assemble(await q.get());
  }

  Future<List<DiarySummary>> getDiarySummariesByCategory({
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
    int? offset,
    int? limit,
    DiarySort sort = .timeDesc,
  }) async {
    final rows = await _summaryRows(
      sort,
      _homeFilter(categoryId, uncategorized, tagName),
      limit: limit,
      offset: offset,
    );
    return _buildDiarySummaries(rows);
  }

  late final _excerpt = _db.diaries.contentText.substr(
    1,
    MediaMarkup.previewRawLimit,
  );
  late final _hasMoreContent = _db.diaries.contentText
      .substr(MediaMarkup.previewRawLimit + 1, 1)
      .isNotValue('');

  Future<List<TypedResult>> _summaryRows(
    DiarySort sort,
    Expression<bool>? filter, {
    int? limit,
    int? offset,
    String? exactId,
    _DiaryCursor? cursor,
    bool before = false,
  }) {
    final diary = _db.diaries;
    final query = _db.selectOnly(diary)
      ..addColumns([
        diary.id,
        diary.heading,
        _excerpt,
        _hasMoreContent,
        diary.time,
        diary.lastModified,
        diary.moodLevel,
        diary.aspect,
        diary.placeId,
        diary.weatherIcon,
        diary.weatherTemp,
      ])
      ..where(diary.show.equals(1))
      ..orderBy([
        for (final order in _diaryOrdering(sort, reverse: before)) order(diary),
      ]);
    if (filter != null) query.where(filter);
    if (exactId != null) query.where(diary.id.equals(exactId));
    if (cursor != null) {
      final stamp = sort == .lastModifiedDesc ? diary.lastModified : diary.time;
      final greater = (sort == .timeAsc) != before;
      final range = greater
          ? stamp.isBiggerOrEqualValue(cursor.stamp)
          : stamp.isSmallerOrEqualValue(cursor.stamp);
      final tiedId = greater
          ? diary.id.isBiggerThanValue(cursor.id)
          : diary.id.isSmallerThanValue(cursor.id);
      query.where(range & (stamp.isNotValue(cursor.stamp) | tiedId));
    }
    if (limit != null) query.limit(limit, offset: offset);
    return query.get();
  }

  Future<List<DiarySummary>> _buildDiarySummaries(
    List<TypedResult> rows,
  ) async {
    if (rows.isEmpty) return const [];
    final diary = _db.diaries;
    final ids = [for (final row in rows) row.read(diary.id)!];
    final media = _db.diaryMedia;
    final mediaById = <String, Map<String, List<String>>>{};
    for (var start = 0; start < ids.length; start += _inChunk) {
      final chunk = ids.sublist(start, min(start + _inChunk, ids.length));
      final mediaQuery = _db.selectOnly(media)
        ..addColumns([media.diaryId, media.kind, media.fileName])
        ..where(media.diaryId.isIn(chunk))
        ..orderBy([OrderingTerm.asc(media.seq)]);
      for (final row in await mediaQuery.get()) {
        mediaById
            .putIfAbsent(row.read(media.diaryId)!, () => {})
            .putIfAbsent(row.read(media.kind)!, () => [])
            .add(row.read(media.fileName)!);
      }
    }
    return rows.map((row) {
      final id = row.read(diary.id)!;
      final media = mediaById[id];
      final weatherIcon = row.read(diary.weatherIcon);
      final heading = row.read(diary.heading)!;
      final preview = diaryPlainPreview(
        row.read(_excerpt) ?? '',
        heading: heading,
        hasMore: row.read(_hasMoreContent) ?? false,
      );
      return _diarySummary(
        id: id,
        heading: heading,
        contentPreview: preview,
        time: dbToTime(row.read(diary.time)!),
        lastModified: dbToTime(row.read(diary.lastModified)!),
        mood: DiaryMood.fromScore(row.read(diary.moodLevel)),
        weatherIcon: weatherIcon,
        weatherTemp: weatherIcon == null ? null : row.read(diary.weatherTemp),
        placeId: row.read(diary.placeId),
        aspect: row.read(diary.aspect),
        videos: media?['video'] ?? const [],
        images: media?['image'] ?? const [],
        audioCount: media?['audio']?.length ?? 0,
        fileCount: media?['file']?.length ?? 0,
      );
    }).toList();
  }

  Future<DiaryWindowPage> getDiarySummaryWindowAround({
    required String diaryId,
    DateTime? fallbackStamp,
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
    DiarySort sort = .timeDesc,
    int beforeLimit = 15,
    int afterLimit = 30,
  }) => _db.transaction(() async {
    RangeError.checkNotNegative(beforeLimit, 'beforeLimit');
    RangeError.checkNotNegative(afterLimit, 'afterLimit');
    final filter = _homeFilter(categoryId, uncategorized, tagName);
    var target = (await _summaryRows(
      sort,
      filter,
      exactId: diaryId,
      limit: 1,
    )).firstOrNull;
    if (target == null && fallbackStamp != null) {
      final cursor = (stamp: dbTime(fallbackStamp), id: diaryId);
      target =
          (await _summaryRows(
            sort,
            filter,
            cursor: cursor,
            limit: 1,
          )).firstOrNull ??
          (await _summaryRows(
            sort,
            filter,
            cursor: cursor,
            before: true,
            limit: 1,
          )).firstOrNull;
    }
    if (target == null) {
      return DiaryWindowPage(
        items: const [],
        hasMoreBefore: false,
        hasMoreAfter: false,
        resolvedAnchorId: null,
      );
    }
    final diary = _db.diaries;
    final cursor = (
      id: target.read(diary.id)!,
      stamp: target.read(
        sort == .lastModifiedDesc ? diary.lastModified : diary.time,
      )!,
    );
    final before = await _summaryRows(
      sort,
      filter,
      cursor: cursor,
      before: true,
      limit: beforeLimit + 1,
    );
    final after = await _summaryRows(
      sort,
      filter,
      cursor: cursor,
      limit: afterLimit + 1,
    );
    return DiaryWindowPage(
      items: await _buildDiarySummaries([
        ...before.take(beforeLimit).toList().reversed,
        target,
        ...after.take(afterLimit),
      ]),
      hasMoreBefore: before.length > beforeLimit,
      hasMoreAfter: after.length > afterLimit,
      resolvedAnchorId: cursor.id,
    );
  });

  Future<({List<DiarySummary> items, bool hasMore})> getDiarySummariesBefore({
    required DiarySummary boundary,
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
    DiarySort sort = .timeDesc,
    int limit = 30,
  }) => _adjacentSummaries(
    boundary,
    _homeFilter(categoryId, uncategorized, tagName),
    sort,
    limit,
    before: true,
  );

  Future<({List<DiarySummary> items, bool hasMore})> getDiarySummariesAfter({
    required DiarySummary boundary,
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
    DiarySort sort = .timeDesc,
    int limit = 30,
  }) => _adjacentSummaries(
    boundary,
    _homeFilter(categoryId, uncategorized, tagName),
    sort,
    limit,
    before: false,
  );

  Future<({List<DiarySummary> items, bool hasMore})> _adjacentSummaries(
    DiarySummary boundary,
    Expression<bool>? filter,
    DiarySort sort,
    int limit, {
    required bool before,
  }) => _db.transaction(() async {
    RangeError.checkNotNegative(limit, 'limit');
    final cursor = (
      id: boundary.id,
      stamp: dbTime(
        sort == .lastModifiedDesc ? boundary.lastModified : boundary.time,
      ),
    );
    final rows = await _summaryRows(
      sort,
      filter,
      cursor: cursor,
      before: before,
      limit: limit + 1,
    );
    final page = rows.take(limit).toList();
    return (
      items: await _buildDiarySummaries(before ? page.reversed.toList() : page),
      hasMore: rows.length > limit,
    );
  });

  Future<Map<DateTime, int>> diaryCountByMonth({
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
    DiarySort sort = .timeDesc,
  }) async {
    final col = sort == .lastModifiedDesc
        ? _db.diaries.lastModified
        : _db.diaries.time;
    final q = _db.selectOnly(_db.diaries)
      ..addColumns([col])
      ..where(_db.diaries.show.equals(1));
    final filter = _homeFilter(categoryId, uncategorized, tagName);
    if (filter != null) q.where(filter);
    final counts = <DateTime, int>{};
    for (final row in await q.get()) {
      final local = dbToTime(row.read(col)!).toLocal();
      final key = DateTime(local.year, local.month);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    return counts;
  }

  Future<({Map<String, int> byCategory, int total})>
  diaryCountByCategory() async {
    final cat = _db.categories.id;
    final count = countAll();
    final q = _db.selectOnly(_db.diaries)
      ..join([
        leftOuterJoin(
          _db.categories,
          cat.equalsExp(_db.diaries.categoryId) &
              _db.categories.deleted.equals(0),
          useColumns: false,
        ),
      ])
      ..addColumns([cat, count])
      ..where(_db.diaries.show.equals(1))
      ..groupBy([cat]);
    final byCategory = <String, int>{};
    var total = 0;
    for (final row in await q.get()) {
      final n = row.read(count)!;
      total += n;
      final id = row.read(cat);
      if (id != null && id.isNotEmpty) byCategory[id] = n;
    }
    return (byCategory: byCategory, total: total);
  }

  Future<int> countAllDiaries() async {
    final count = countAll();
    final q = _db.selectOnly(_db.diaries)..addColumns([count]);
    final row = await q.getSingle();
    return row.read(count)!;
  }

  Future<List<String>> matchVisibleDiaryIds(
    String partial, {
    required int limit,
  }) async {
    final diary = _db.diaries;
    final query = _db.selectOnly(diary)
      ..addColumns([diary.id])
      ..where(diary.show.equals(1))
      ..orderBy([OrderingTerm.desc(diary.time), OrderingTerm.desc(diary.id)])
      ..limit(limit);
    if (partial.isNotEmpty) {
      final literal = RegExp.escape(partial);
      query.where(
        diary.id.regexp(literal, caseSensitive: false, unicode: true) |
            diary.contentText.regexp(
              literal,
              caseSensitive: false,
              unicode: true,
            ),
      );
    }
    return query.map((row) => row.read(diary.id)!).get();
  }

  Future<Diary?> getDiaryByBusinessId(String id) async {
    final rowFuture = (_db.select(
      _db.diaries,
    )..where((d) => d.id.equals(id))).getSingleOrNull();
    final mediaFuture =
        (_db.select(_db.diaryMedia)
              ..where((m) => m.diaryId.equals(id))
              ..orderBy([(m) => OrderingTerm(expression: m.seq)]))
            .get();
    final tagsFuture =
        (_db.select(_db.diaryTags)
              ..where((t) => t.diaryId.equals(id))
              ..orderBy([(t) => OrderingTerm(expression: t.seq)]))
            .get();
    await Future.wait<Object?>([rowFuture, mediaFuture, tagsFuture]);
    final row = await rowFuture;
    if (row == null) return null;
    final mediaByKind = <String, List<String>>{};
    for (final m in await mediaFuture) {
      mediaByKind.putIfAbsent(m.kind, () => []).add(m.fileName);
    }
    return _toDiary(
      row,
      images: mediaByKind['image'] ?? const [],
      audios: mediaByKind['audio'] ?? const [],
      videos: mediaByKind['video'] ?? const [],
      files: mediaByKind['file'] ?? const [],
      tagIds: [for (final t in await tagsFuture) t.tagId],
    );
  }

  Future<List<Diary>> getDiariesByDateRange(
    DateTime start,
    DateTime end, {
    bool visibleOnly = true,
  }) async {
    final rows =
        await (_db.select(_db.diaries)..where(
              (d) =>
                  d.show.equals(visibleOnly ? 1 : 0) &
                  d.time.isBetweenValues(dbTime(start), dbTime(end)),
            ))
            .get();
    return _assemble(rows);
  }

  Future<List<Diary>> getAllDiaries() async {
    return _assemble(await _db.select(_db.diaries).get());
  }

  Future<List<Diary>> getDiariesReferencingMedia({
    required MediaType kind,
    required List<String> suffixes,
  }) async {
    if (suffixes.isEmpty) return const [];
    final m = _db.diaryMedia;
    var match = m.fileName.lower().like('%${suffixes.first}');
    for (final suffix in suffixes.skip(1)) {
      match = match | m.fileName.lower().like('%$suffix');
    }
    final ids = _db.selectOnly(m, distinct: true)
      ..addColumns([m.diaryId])
      ..where(m.kind.equals(kind.value) & match);
    final hit = [for (final r in await ids.get()) r.read(m.diaryId)!];
    if (hit.isEmpty) return const [];
    return _assemble(
      await (_db.select(_db.diaries)..where((d) => d.id.isIn(hit))).get(),
    );
  }

  Future<List<Diary>> getLegacyFormatDiaries() async {
    final rows = await (_db.select(
      _db.diaries,
    )..where((d) => d.type.equals(DiaryType.tiptap.value).not())).get();
    return _assemble(rows);
  }

  Future<bool> hasLegacyFormatDiaries() async {
    final row =
        await (_db.select(_db.diaries)
              ..where((d) => d.type.equals(DiaryType.tiptap.value).not())
              ..limit(1))
            .getSingleOrNull();
    return row != null;
  }

  Future<List<Diary>> getDiariesAtPlace(String placeId) async {
    final q = _visible()..where((d) => d.placeId.equals(placeId));
    _orderBy(q, .timeDesc);
    return _assemble(await q.get());
  }

  @internal
  Future<int> countDiariesWithPlaceIds(List<String> placeIds) async {
    final count = countAll();
    final query = _db.selectOnly(_db.diaries)
      ..addColumns([count])
      ..where(_db.diaries.placeId.isIn(placeIds));
    return (await query.getSingle()).read(count)!;
  }

  @internal
  Future<List<Diary>> getDiariesWithPlaceIds(List<String> placeIds) async {
    if (placeIds.isEmpty) return const [];
    final rows = await (_db.select(
      _db.diaries,
    )..where((d) => d.placeId.isIn(placeIds))).get();
    return _assemble(rows);
  }

  Future<List<Diary>> getDiariesByIds(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final rows = await (_db.select(
      _db.diaries,
    )..where((d) => d.id.isIn(ids))).get();
    return _assemble(rows);
  }

  // 事件等事务提交后再发，避免界面读到回滚的数据。
  @internal
  Future<List<Diary>> repointDiaries(
    List<Diary> diaries,
    String placeId, {
    required DateTime at,
  }) async {
    if (diaries.isEmpty) return const [];
    final atMs = dbTime(at);
    final ids = [for (final diary in diaries) diary.id];
    for (var start = 0; start < ids.length; start += _inChunk) {
      final chunk = ids.sublist(start, min(start + _inChunk, ids.length));
      await (_db.update(_db.diaries)..where((d) => d.id.isIn(chunk))).write(
        DiariesCompanion(placeId: Value(placeId), lastModified: Value(atMs)),
      );
    }
    return [
      for (final diary in diaries)
        diary.copyWith(placeId: placeId, lastModified: at),
    ];
  }

  @internal
  void publishDiaryUpdates(Iterable<Diary> diaries) {
    for (final diary in diaries) {
      _events.add(DiaryUpdated(diary));
    }
  }

  Future<Map<String, PlaceFootprint>> placeFootprints() async {
    final d = _db.diaries;
    final count = countAll();
    final first = d.time.min();
    final last = d.time.max();
    final q = _db.selectOnly(d)
      ..addColumns([d.placeId, count, first, last])
      ..where(d.show.equals(1) & d.placeId.isNotNull())
      ..groupBy([d.placeId]);
    return {
      for (final row in await q.get())
        row.read(d.placeId)!: (
          count: row.read(count)!,
          first: dbToTime(row.read(first)!),
          last: dbToTime(row.read(last)!),
        ),
    };
  }

  Future<List<Diary>> getRecycleBinDiaries() async {
    final q = _db.select(_db.diaries)
      ..where((d) => d.show.equals(0))
      ..orderBy([
        (d) => OrderingTerm.desc(d.time),
        (d) => OrderingTerm.desc(d.id),
      ]);
    return _assemble(await q.get());
  }

  Future<List<Diary>> getMediaSourceDiaries({
    required MediaType type,
    int? offset,
    int? limit,
  }) async {
    final kind = type.value;
    final q = _visible()
      ..where(
        (d) => existsQuery(
          _db.select(_db.diaryMedia)
            ..where((m) => m.diaryId.equalsExp(d.id) & m.kind.equals(kind)),
        ),
      );
    _orderBy(q, .timeDesc);
    if (limit != null) q.limit(limit, offset: offset);
    return _assemble(await q.get());
  }

  Future<List<MediaItem>> getMediaItems({
    required MediaType type,
    int? offset,
    int? limit,
  }) async {
    final m = _db.diaryMedia;
    final d = _db.diaries;
    final q = _db.selectOnly(m).join([innerJoin(d, d.id.equalsExp(m.diaryId))])
      ..addColumns([m.fileName, m.name, d.id, d.time])
      ..where(d.show.equals(1) & m.kind.equals(type.value))
      ..orderBy([
        OrderingTerm.desc(d.time),
        OrderingTerm.desc(d.id),
        OrderingTerm.asc(m.seq),
      ]);
    if (limit != null) q.limit(limit, offset: offset);
    final rows = await q.get();
    final mimes = <String, Map<String, String>>{};
    if (type == .file) {
      final ids = rows.map((row) => row.read(d.id)!).toSet().toList();
      for (var start = 0; start < ids.length; start += _inChunk) {
        final chunk = ids.sublist(start, min(start + _inChunk, ids.length));
        final documents = _db.selectOnly(d)
          ..addColumns([d.id, d.content])
          ..where(d.id.isIn(chunk) & d.type.equals(DiaryType.tiptap.value));
        for (final row in await documents.get()) {
          mimes[row.read(d.id)!] = TiptapContent.parse(row.read(d.content)!)
              .mediaMimes;
        }
      }
    }
    return [
      for (final r in rows)
        MediaItem(
          fileName: r.read(m.fileName)!,
          name: r.read(m.name),
          mime: mimes[r.read(d.id)]?[r.read(m.fileName)],
          diaryId: r.read(d.id)!,
          time: dbToTime(r.read(d.time)!),
        ),
    ];
  }

  Future<
    ({
      Set<String> images,
      Set<String> audios,
      Set<String> videos,
      Set<String> files,
    })
  >
  collectReferencedMedia() async {
    final images = <String>{};
    final audios = <String>{};
    final videos = <String>{};
    final files = <String>{};
    for (final m in await _db.select(_db.diaryMedia).get()) {
      switch (m.kind) {
        case 'image':
          images.add(m.fileName);
        case 'audio':
          audios.add(m.fileName);
        case 'video':
          videos.add(m.fileName);
          final thumb = AppFiles.thumbnailNameOf(m.fileName);
          if (thumb != null) videos.add(thumb);
        case 'file':
          files.add(m.fileName);
      }
    }
    final chatImages = _db.selectOnly(_db.chatMessages)
      ..addColumns([_db.chatMessages.imageName])
      ..where(_db.chatMessages.imageName.isNotNull());
    for (final row in await chatImages.get()) {
      final name = row.read(_db.chatMessages.imageName);
      if (name != null && name.isNotEmpty) images.add(name);
    }
    return (images: images, audios: audios, videos: videos, files: files);
  }

  static const _ftsRowId = CustomExpression<int>('${DiaryFts.$name}.rowid');

  /// 汉字切成词短语、拉丁串展开成拼音候选，多个词之间是 AND。
  Future<String> _matchExpression(String query) async {
    final trimmed = MediaMarkup.strip(query).trim();
    if (trimmed.isEmpty) return '';
    final row = await _db
        .customSelect(
          'SELECT jieba_query(?) AS q',
          variables: [Variable<String>(trimmed)],
        )
        .getSingle();
    return row.read<String?>('q') ?? '';
  }

  /// 首次查询要现构造分词器，是百毫秒级的，所以搜索页打开时先热一次。
  Future<void> warmUpSearch() =>
      _db.customSelect("SELECT jieba_query('预热')").getSingle();

  Expression<bool> _searchPredicate(
    Diaries d,
    String? categoryId,
    String? tagName,
    DateTime? start,
    DateTime? end,
  ) {
    var where = d.show.equals(1);
    if (tagName != null) where = where & _hasLiveTag(tagName);
    if (categoryId != null) where = where & d.categoryId.equals(categoryId);
    if (start != null) {
      where = where & d.time.isBiggerOrEqualValue(dbTime(start));
    }
    if (end != null) where = where & d.time.isSmallerThanValue(dbTime(end));
    return where;
  }

  /// 不取 highlight / snippet，所以可以对全量算。
  Future<int> countSearchDiaries({
    required String query,
    String? categoryId,
    String? tagName,
    DateTime? start,
    DateTime? end,
  }) async {
    final match = await _matchExpression(query);
    if (match.isEmpty && tagName == null) return 0;
    final fts = _db.diaryFts;
    final d = _db.diaries;
    final count = countAll();
    final predicate = _searchPredicate(d, categoryId, tagName, start, end);
    final select = _db.selectOnly(d)
      ..addColumns([count])
      ..where(predicate);
    if (match.isNotEmpty) {
      select
        ..join([innerJoin(fts, d.rid.equalsExp(_ftsRowId), useColumns: false)])
        ..where(fts.match(match));
    }
    return (await select.getSingle()).read(count) ?? 0;
  }

  /// highlight / snippet 要重新分词，成本按返回行数走，所以只给当前页算。
  Future<List<DiarySearchHit>> searchDiaries({
    required String query,
    String? categoryId,
    String? tagName,
    DateTime? start,
    DateTime? end,
    SearchSort sort = .relevance,
    int limit = -1,
    int offset = 0,
  }) async {
    final match = await _matchExpression(query);
    final fts = _db.diaryFts;
    final d = _db.diaries;
    final predicate = _searchPredicate(d, categoryId, tagName, start, end);
    if (match.isEmpty) {
      if (tagName == null) return const [];
      const excerptLength = 120;
      final select = _db.select(d)..where((_) => predicate);
      _orderBy(select, sort == .timeAsc ? .timeAsc : .timeDesc);
      if (limit >= 0 || offset > 0) select.limit(limit, offset: offset);
      return [
        for (final diary in await _assemble(await select.get()))
          DiarySearchHit(
            diary: diary,
            excerpt: MediaMarkup.leadingExcerpt(
              diary.contentText,
              excerptLength,
            ),
          ),
      ];
    }
    final bodyHit = fts.snippet(
      fts.contentText,
      before: searchHitStart,
      after: searchHitEnd,
      ellipsis: '…',
      tokenCount: 24,
    );

    final select = _db.selectOnly(fts)
      ..addColumns([bodyHit])
      ..join([innerJoin(d, d.rid.equalsExp(_ftsRowId), useColumns: true)])
      ..where(fts.match(match) & predicate);

    select.orderBy(switch (sort) {
      .relevance => [
        OrderingTerm.asc(fts.bm25(weights: const [1.0, 1.25])),
        OrderingTerm.desc(d.time),
        OrderingTerm.desc(d.id),
      ],
      .timeDesc => [OrderingTerm.desc(d.time), OrderingTerm.desc(d.id)],
      .timeAsc => [OrderingTerm.asc(d.time), OrderingTerm.asc(d.id)],
    });
    if (limit >= 0 || offset > 0) select.limit(limit, offset: offset);

    final rows = await select.get();
    final diaries = await _assemble([for (final r in rows) r.readTable(d)]);
    return [
      for (var i = 0; i < diaries.length; i++)
        DiarySearchHit(diary: diaries[i], excerpt: rows[i].read(bodyHit) ?? ''),
    ];
  }

  Future<List<Diary>> getBacklinks(String toId) async {
    if (toId.isEmpty) return const [];
    final rows = await _db.backlinks(toId).get();
    return _assemble([for (final r in rows) r.d]);
  }

  Future<List<Diary>> getForwardLinks(String fromId) async {
    if (fromId.isEmpty) return const [];
    final rows = await _db.forwardLinks(fromId).get();
    return _assemble([for (final r in rows) r.d]);
  }

  Future<bool> hasAnyLink(String id) async {
    if (id.isEmpty) return false;
    return await _db.hasAnyLink(id).getSingle();
  }

  static const _graphPreviewChars = 24;

  static String? _graphPreview(String contentText) {
    final flat = MediaMarkup.body(contentText)
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (flat.isEmpty) return null;
    final runes = flat.runes.toList();
    return runes.length <= _graphPreviewChars
        ? flat
        : .fromCharCodes(runes.take(_graphPreviewChars));
  }

  Future<Map<String, DiaryRow>> _visibleRowsByIds(Iterable<String> ids) async {
    final list = ids.toList();
    final out = <String, DiaryRow>{};
    for (var start = 0; start < list.length; start += _inChunk) {
      final chunk = list.sublist(start, min(start + _inChunk, list.length));
      final rows = await (_db.select(
        _db.diaries,
      )..where((d) => d.id.isIn(chunk) & d.show.equals(1))).get();
      for (final r in rows) {
        out[r.id] = r;
      }
    }
    return out;
  }

  static DiaryGraphNode _node(int index, DiaryRow d, {int? depth}) =>
      DiaryGraphNode(
        index: index,
        id: d.id,
        time: dbToTime(d.time),
        categoryId: d.categoryId,
        depth: depth,
        preview: _graphPreview(d.contentText),
      );

  Future<DiaryGraphData> buildLinkGraph() async {
    final edges = await _db.visibleLinkEdges().get();
    if (edges.isEmpty) {
      return DiaryGraphData(nodes: const [], edges: Int32List(0));
    }
    final endpoints = <String>{};
    for (final e in edges) {
      endpoints
        ..add(e.srcId)
        ..add(e.dstId);
    }
    final byId = await _visibleRowsByIds(endpoints);
    final nodesSorted = byId.values.toList()
      ..sort((a, b) {
        final c = b.time.compareTo(a.time);
        return c != 0 ? c : a.id.compareTo(b.id);
      });
    final indexOf = <String, int>{};
    final nodes = <DiaryGraphNode>[];
    for (var i = 0; i < nodesSorted.length; i++) {
      indexOf[nodesSorted[i].id] = i;
      nodes.add(_node(i, nodesSorted[i]));
    }
    final out = Int32List(edges.length * 2);
    for (var i = 0; i < edges.length; i++) {
      out[i * 2] = indexOf[edges[i].srcId]!;
      out[i * 2 + 1] = indexOf[edges[i].dstId]!;
    }
    return DiaryGraphData(nodes: nodes, edges: out);
  }

  // centerIndex 恒为 0：中心节点排最前，Rust 布局的中心 pin 依赖这个顺序
  Future<DiaryGraphData> buildEgoGraph(
    String rootId, {
    int depth = 1,
    int maxNodes = 300,
  }) async {
    if (rootId.isEmpty) {
      return DiaryGraphData(nodes: const [], edges: Int32List(0));
    }
    final clampedDepth = depth.clamp(1, 3);
    final visitedDepth = <String, int>{rootId: 0};
    var frontier = <String>[rootId];
    final candidateEdges = <(String, String)>{};

    for (var currentDepth = 0; frontier.isNotEmpty; currentDepth++) {
      final discovered = <String>{};
      for (final e in await _db.outEdgesOf(frontier).get()) {
        candidateEdges.add((e.srcId, e.dstId));
        if (!visitedDepth.containsKey(e.dstId)) discovered.add(e.dstId);
      }
      for (final e in await _db.inEdgesOf(frontier).get()) {
        candidateEdges.add((e.srcId, e.dstId));
        if (!visitedDepth.containsKey(e.srcId)) discovered.add(e.srcId);
      }
      if (currentDepth >= clampedDepth) break;
      final budget = maxNodes - visitedDepth.length;
      if (budget <= 0) break;
      final next = discovered.toList()..sort();
      if (next.length > budget) next.length = budget;
      for (final id in next) {
        visitedDepth[id] = currentDepth + 1;
      }
      frontier = next;
    }

    final visible = await _visibleRowsByIds(visitedDepth.keys);
    if (!visible.containsKey(rootId)) {
      return DiaryGraphData(nodes: const [], edges: Int32List(0));
    }
    final validEdges = <(String, String)>[];
    final connected = <String>{rootId};
    for (final (s, d) in candidateEdges) {
      if (!visible.containsKey(s) || !visible.containsKey(d)) continue;
      validEdges.add((s, d));
      connected
        ..add(s)
        ..add(d);
    }
    visible.removeWhere((id, _) => !connected.contains(id));

    final nodesSorted = visible.values.toList()
      ..sort((a, b) {
        final c = visitedDepth[a.id]!.compareTo(visitedDepth[b.id]!);
        if (c != 0) return c;
        final t = b.time.compareTo(a.time);
        return t != 0 ? t : a.id.compareTo(b.id);
      });
    final indexOf = <String, int>{};
    final nodes = <DiaryGraphNode>[];
    for (var i = 0; i < nodesSorted.length; i++) {
      final d = nodesSorted[i];
      indexOf[d.id] = i;
      nodes.add(_node(i, d, depth: visitedDepth[d.id]));
    }
    final out = Int32List(validEdges.length * 2);
    for (var i = 0; i < validEdges.length; i++) {
      out[i * 2] = indexOf[validEdges[i].$1]!;
      out[i * 2 + 1] = indexOf[validEdges[i].$2]!;
    }
    return DiaryGraphData(
      nodes: nodes,
      edges: out,
      centerIndex: indexOf[rootId],
    );
  }

  Future<int> rebuildAllIndexes() async {
    final diaries = await _assemble(await _db.select(_db.diaries).get());
    await _db.transaction(() async {
      await _db.delete(_db.diaryLinks).go();
      for (final diary in diaries) {
        final links = DiaryContent.of(diary).links;
        if (links.isEmpty) continue;
        await _db.batch((b) {
          b.insertAll(_db.diaryLinks, [
            for (final dst in links)
              DiaryLinksCompanion.insert(srcId: diary.id, dstId: dst),
          ]);
        });
      }
      await _db.refreshTagsText();
      await _db.customStatement(
        "INSERT INTO diary_fts(diary_fts) VALUES('rebuild')",
      );
    });
    MoodiaryKVs.searchIndexBackfilled.set(true);
    return diaries.length;
  }

  Future<DiaryRepairReport> repairData() async {
    final rows = await _db.select(_db.diaries).get();
    final diaries = await _assemble(rows);

    final updates = <Diary>[];
    var contentTextFixed = 0;
    var mediaFixed = 0;

    for (final diary in diaries) {
      var (next, derived) = _canonical(diary);
      var changed = !identical(next, diary);

      final plain = derived.plainText;
      if (plain != diary.contentText) {
        next = next.copyWith(contentText: plain);
        changed = true;
        contentTextFixed++;
      }
      final media = derived.media;
      if (!_sameNameSet(media.images, diary.imageName) ||
          !_sameNameSet(media.videos, diary.videoName) ||
          !_sameNameSet(media.audios, diary.audioName) ||
          !_sameNameSet(media.files, diary.fileName)) {
        next = next.copyWith(
          imageName: media.images,
          videoName: media.videos,
          audioName: media.audios,
          fileName: media.files,
        );
        changed = true;
        mediaFixed++;
      }
      if (changed) updates.add(next);
    }

    if (updates.isNotEmpty) {
      await _db.transaction(() async {
        for (final diary in updates) {
          await _upsertRow(diary);
          await _syncChildren(diary);
        }
      });
      for (final diary in updates) {
        _events.add(DiaryUpdated(diary, fromSync: true));
      }
    }

    final reindexed = await rebuildAllIndexes();
    return DiaryRepairReport(
      scanned: diaries.length,
      changed: updates.length,
      contentTextFixed: contentTextFixed,
      mediaFixed: mediaFixed,
      reindexed: reindexed,
    );
  }

  Future<int> upgradeContentSchema({
    void Function(int done, int total)? onProgress,
    int batchSize = 50,
  }) async {
    final idCol = _db.diaries.id;
    final ids = [
      for (final row
          in await (_db.selectOnly(_db.diaries)
                ..addColumns([idCol])
                ..orderBy([OrderingTerm.asc(idCol)]))
              .get())
        row.read(idCol)!,
    ];
    var changed = 0;
    onProgress?.call(0, ids.length);
    for (var start = 0; start < ids.length; start += batchSize) {
      final end = min(start + batchSize, ids.length);
      final rows = await (_db.select(
        _db.diaries,
      )..where((d) => d.id.isIn(ids.sublist(start, end)))).get();
      final batch = await _assemble(rows);
      final updates = [
        for (var i = 0; i < rows.length; i++)
          if (_rederived(
                batch[i].copyWith(
                  content: DiaryContent.of(batch[i]).normalizedContent,
                ),
              )
              case final next
              when next != batch[i] ||
                  rows[i].heading !=
                      TiptapContent.extractLeadHeading(next.content))
            (rows[i], next),
      ];
      if (updates.isNotEmpty) {
        final written = <Diary>[];
        await _db.transaction(() async {
          for (final (row, diary) in updates) {
            // 读到写之间同步拉取可能已改写或删除这行（它落库时已归一），行变了就跳过
            final n =
                await (_db.update(_db.diaries)..where(
                      (d) =>
                          d.id.equals(row.id) &
                          d.lastModified.equals(row.lastModified) &
                          d.content.equals(row.content),
                    ))
                    .write(_toCompanion(diary));
            if (n == 0) continue;
            await _syncChildren(diary);
            written.add(diary);
          }
          await _enqueueEmbed([for (final diary in written) diary.id]);
        });
        for (final diary in written) {
          _events.add(DiaryUpdated(diary, fromSync: true));
        }
        changed += written.length;
      }
      onProgress?.call(end, ids.length);
      await Future<void>.delayed(Duration.zero);
    }
    await rebuildAllIndexes();
    return changed;
  }

  static bool _sameNameSet(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    final setA = a.toSet();
    final setB = b.toSet();
    return setA.length == setB.length && setA.containsAll(setB);
  }
}

class DiaryRepairReport {
  final int scanned;

  final int changed;

  final int contentTextFixed;

  final int mediaFixed;

  final int reindexed;

  const DiaryRepairReport({
    required this.scanned,
    required this.changed,
    required this.contentTextFixed,
    required this.mediaFixed,
    required this.reindexed,
  });

  bool get hasFix => changed > 0;
}
