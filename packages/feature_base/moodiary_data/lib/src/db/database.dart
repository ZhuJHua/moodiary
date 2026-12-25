import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:meta/meta.dart' show internal;
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;
import 'package:sqlite3_simple/sqlite3_simple.dart';

import 'database.steps.dart';
import 'db_codec.dart';

part 'database.g.dart';

@DriftDatabase(
  include: {
    'diary_tables.drift',
    'base_tables.drift',
    'sync_tables.drift',
    'assistant_tables.drift',
    'rag_tables.drift',
    'diary.drift',
  },
)
class MoodiaryDatabase extends _$MoodiaryDatabase {
  MoodiaryDatabase._(super.e);

  int? upgradedFrom;

  // Reset can close the connection before its owning provider is invalidated.
  bool _closed = false;

  @override
  Future<void> close() async {
    if (_closed) return;
    await super.close();
    _closed = true;
  }

  @visibleForTesting
  MoodiaryDatabase.forTesting(super.e) {
    loadSimpleExtension();
    installJiebaDict();
  }

  static Future<MoodiaryDatabase> open({
    required String path,
    required String jiebaDictDir,
  }) async {
    // Process-wide, so once is enough, but before the first connection: without
    // the dictionary the first query aborts the process.
    loadSimpleExtension(jiebaDictDir: jiebaDictDir);
    final executor = NativeDatabase.createInBackground(
      File(path),
      readPool: 3,
      setup: _setupConnection,
    );
    return probeConnection(MoodiaryDatabase._(executor));
  }

  @visibleForTesting
  static Future<MoodiaryDatabase> probeConnection(MoodiaryDatabase db) async {
    try {
      await db.customSelect('SELECT 1').get();
      return db;
    } catch (_) {
      try {
        await db.close();
      } catch (error, stack) {
        logger.e(
          'Closing database after failed probe',
          error: error,
          stackTrace: stack,
        );
      }
      rethrow;
    }
  }

  static void _setupConnection(sqlite3.Database db) {
    db.execute('PRAGMA journal_mode = WAL');
    db.execute('PRAGMA busy_timeout = 5000');
    db.execute('PRAGMA synchronous = NORMAL');
    db.execute('PRAGMA foreign_keys = ON');
  }

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) {
      upgradedFrom = from;
      return transaction(
        () => m.runMigrationSteps(
          from: from,
          to: to,
          steps: migrationSteps(
            from1To2: (m, schema) async {
              await m.createTable(schema.places);
              await m.addColumn(schema.diaries, schema.diaries.placeId);
              await _migratePositionsToPlaces();
              for (final column in ['latitude', 'longitude', 'place_name']) {
                await m.dropColumn(schema.diaries, column);
              }
            },
            from2To3: (m, schema) async {
              await m.addColumn(schema.diaries, schema.diaries.moodLevel);
              await m.createTable(schema.legacyMoodScenes);
              final moods = await customSelect('SELECT id, mood FROM diaries')
                  .get();
              for (final row in moods) {
                final legacy = LegacyMood.fromName(row.read<String>('mood'));
                await customStatement(
                  'UPDATE diaries SET mood_level = ? WHERE id = ?',
                  [legacy?.mood?.score, row.read<String>('id')],
                );
                if (legacy?.scene case final scene?) {
                  await customStatement(
                    'INSERT INTO legacy_mood_scenes (diary_id, scene) VALUES (?, ?)',
                    [row.read<String>('id'), scene.name],
                  );
                }
              }
              // mood is absent from all indexes and FTS triggers.
              await m.dropColumn(schema.diaries, 'mood');
              await m.addColumn(
                schema.chatMessages,
                schema.chatMessages.providerId,
              );
              await m.addColumn(schema.memories, schema.memories.source);
              await customStatement('DROP TABLE agent_presets');
              for (final column in [
                'agent_preset_id',
                'persona_snapshot',
                'tools_snapshot_json',
              ]) {
                await m.dropColumn(schema.chatSessions, column);
              }
              await _adoptMediaInfoNames();
              await m.deleteTable('media_infos');
              await customStatement(
                "DELETE FROM tombstones WHERE \"key\" LIKE 'm:%'",
              );
              await m.addColumn(schema.diaryMedia, schema.diaryMedia.name);
              await customStatement('DROP TABLE diary_fts');
              await m.createTable(schema.diaryFts);
              await customStatement('''
CREATE TRIGGER diary_fts_ai AFTER INSERT ON diaries BEGIN
  INSERT INTO diary_fts (rowid, title, content_text)
    VALUES (new.rid, new.title, new.content_text);
END''');
              await customStatement('''
CREATE TRIGGER diary_fts_ad AFTER DELETE ON diaries BEGIN
  INSERT INTO diary_fts (diary_fts, rowid, title, content_text)
    VALUES ('delete', old.rid, old.title, old.content_text);
END''');
              await customStatement('''
CREATE TRIGGER diary_fts_au AFTER UPDATE OF title, content_text ON diaries
WHEN old.title IS NOT new.title OR old.content_text IS NOT new.content_text
BEGIN
  INSERT INTO diary_fts (diary_fts, rowid, title, content_text)
    VALUES ('delete', old.rid, old.title, old.content_text);
  INSERT INTO diary_fts (rowid, title, content_text)
    VALUES (new.rid, new.title, new.content_text);
END''');
              await customStatement(
                "INSERT INTO diary_fts(diary_fts) VALUES('rebuild')",
              );
            },
            from3To4: (m, schema) async {
              for (final name in [
                'diary_fts_ai',
                'diary_fts_ad',
                'diary_fts_au',
              ]) {
                await customStatement('DROP TRIGGER IF EXISTS $name');
              }
              await m.deleteTable('diary_fts');
              await m.addColumn(schema.diaries, schema.diaries.tagsText);
              await m.addColumn(schema.diaries, schema.diaries.heading);
              await m.create(schema.idxDiariesShowCatLastmod);
              await _migrateDiaryDocuments();
              await m.dropColumn(schema.diaries, 'title');
              await m.addColumn(schema.categories, schema.categories.deleted);
              await m.createTable(schema.tags);
              await m.create(schema.idxTagsName);
              final old = await customSelect(
                'SELECT diary_id, tag FROM diary_tags ORDER BY diary_id, seq',
              ).get();
              await m.deleteTable('diary_tags');
              await m.createTable(schema.diaryTags);
              await m.create(schema.idxDiaryTagsTag);
              final ids = <String, String>{};
              String? previousDiary;
              final seen = <String>{};
              for (final row in old) {
                final diary = row.read<String>('diary_id');
                if (previousDiary != diary) seen.clear();
                previousDiary = diary;
                final name = Tag.normalize(row.read<String>('tag'));
                if (name == null || !seen.add(name)) continue;
                final id = ids[name] ?? Tag.legacyId(name);
                if (!ids.containsKey(name)) {
                  await customStatement(
                    'INSERT OR IGNORE INTO tags (id, name, deleted, last_modified) '
                    'VALUES (?, ?, 0, 0)',
                    [id, name],
                  );
                  ids[name] = id;
                }
                await customStatement(
                  'INSERT INTO diary_tags (diary_id, seq, tag_id) VALUES (?, ?, ?)',
                  [diary, seen.length - 1, id],
                );
              }
              await customStatement('''
UPDATE diaries SET tags_text = COALESCE((SELECT group_concat(name, ' ') FROM
  (SELECT t.name FROM diary_tags dt JOIN tags t ON t.id = dt.tag_id
   WHERE dt.diary_id = diaries.id AND t.deleted = 0 ORDER BY dt.seq)), '')''');
              await customStatement('''
INSERT INTO categories (id, name, deleted, last_modified)
SELECT substr("key", 3), '', 1, time_ms * 1000 FROM tombstones WHERE "key" GLOB 'c:*'
ON CONFLICT(id) DO UPDATE SET deleted = 1, last_modified = excluded.last_modified
''');
              await customStatement(
                "DELETE FROM tombstones WHERE \"key\" GLOB 'c:*'",
              );
              await m.createTable(schema.diaryFts);
              for (final trigger in [
                diaryFtsAi,
                diaryFtsAd,
                diaryFtsAu,
                tagsAi,
                tagsAu,
              ]) {
                await m.create(trigger);
              }
              await customStatement(
                "INSERT INTO diary_fts(diary_fts) VALUES('rebuild')",
              );
              await _dropVectorTable();
              await customStatement('DELETE FROM diary_chunks');
              await customStatement(
                'INSERT OR REPLACE INTO embed_queue (diary_id, enqueued_at) SELECT id, ? FROM diaries',
                [dbTime(DateTime.timestamp())],
              );
            },
          ),
        ),
      );
    },
  );

  Future<void> _migrateDiaryDocuments() async {
    int? cursor;
    while (true) {
      final rows = await customSelect(
        'SELECT rid, id, type, title, content, content_text FROM diaries '
        '${cursor == null ? '' : 'WHERE rid > ?'} ORDER BY rid LIMIT 100',
        variables: [if (cursor != null) Variable.withInt(cursor)],
      ).get();
      if (rows.isEmpty) return;
      for (final row in rows) {
        final id = row.read<String>('id');
        final type = row.read<String>('type');
        var content = row.read<String>('content');
        final text = row.read<String>('content_text');
        final convert = type != 'tiptap' || content.trim().isEmpty;
        final eligible = convert || TiptapContent.rawVersion(content) < 3;
        if (convert) {
          final media = await customSelect(
            'SELECT kind, file_name FROM diary_media WHERE diary_id = ? ORDER BY seq',
            variables: [Variable.withString(id)],
          ).get();
          List<String> files(String kind) => [
            for (final item in media)
              if (item.read<String>('kind') == kind)
                item.read<String>('file_name'),
          ];
          content = convertLegacyContentToTiptap(
            type: type,
            content: content,
            contentText: text,
            images: files('image'),
            audios: files('audio'),
            videos: files('video'),
            files: files('file'),
          );
        }
        content = TiptapContent.embedLegacyTitle(
          content,
          row.read<String>('title'),
          force: eligible,
        );
        final doc = TiptapContent.parse(content);
        if (type == 'markdown' && doc.links.isNotEmpty) {
          await customStatement('DELETE FROM diary_links WHERE src_id = ?', [
            id,
          ]);
          for (final target in doc.links) {
            await customStatement(
              'INSERT INTO diary_links (src_id, dst_id) VALUES (?, ?)',
              [id, target],
            );
          }
        }
        await customStatement(
          "UPDATE diaries SET type = 'tiptap', content = ?, content_text = ?, heading = ? WHERE rid = ?",
          [
            content,
            doc.plainText,
            TiptapContent.extractLeadHeading(content),
            row.read<int>('rid'),
          ],
        );
        for (final entry in doc.mediaNames.entries) {
          if (entry.value.isEmpty) continue;
          await customStatement(
            'UPDATE diary_media SET name = ? WHERE diary_id = ? AND file_name = ? AND name IS NULL',
            [entry.value, id, entry.key],
          );
        }
      }
      cursor = rows.last.read<int>('rid');
    }
  }

  Future<void> _migratePositionsToPlaces() async {
    final rows = await customSelect(
      'SELECT id, latitude, longitude, place_name FROM diaries '
      'WHERE latitude IS NOT NULL AND longitude IS NOT NULL '
      'ORDER BY time DESC',
    ).get();
    if (rows.isEmpty) return;
    final byName = <String, Place>{};
    final placeOf = <String, String>{};
    for (final row in rows) {
      final lat = row.read<double>('latitude');
      final lon = row.read<double>('longitude');
      var name = (row.readNullable<String>('place_name') ?? '').trim();
      if (name.isEmpty) name = Place.coordinateName(lat, lon);
      final place = byName.putIfAbsent(
        name,
        () => Place.forName(name, latitude: lat, longitude: lon),
      );
      placeOf[row.read<String>('id')] = place.id;
    }
    await batch((b) {
      for (final p in byName.values) {
        b.insert(
          places,
          PlacesCompanion.insert(
            id: p.id,
            name: p.name,
            latitude: p.latitude,
            longitude: p.longitude,
            lastModified: dbTime(p.lastModified),
          ),
          mode: InsertMode.insertOrIgnore,
        );
      }
      for (final MapEntry(key: diaryId, value: placeId) in placeOf.entries) {
        b.update(
          diaries,
          DiariesCompanion(placeId: Value(placeId)),
          where: (d) => d.id.equals(diaryId),
        );
      }
    });
  }

  // Schema v2 keeps audio names only in media_infos.
  Future<void> _adoptMediaInfoNames() async {
    final names = {
      for (final row in await customSelect(
        'SELECT file_name, name FROM media_infos WHERE name IS NOT NULL',
      ).get())
        if (row.read<String>('name').trim() case final name
            when name.isNotEmpty)
          row.read<String>('file_name'): name,
    };
    if (names.isEmpty) return;
    final rows = await customSelect(
      'SELECT DISTINCT d.id, d.content FROM diaries d '
      'JOIN diary_media m ON m.diary_id = d.id '
      "WHERE m.kind = 'audio' AND d.type = 'tiptap'",
    ).get();
    for (final row in rows) {
      final content = row.read<String>('content');
      final named = TiptapContent.mapMediaNames(
        content,
        (type, src, name) =>
            type == 'audio' && (name == null || name.trim().isEmpty)
            ? names[src] ?? name
            : name,
      );
      if (identical(named, content)) continue;
      await customStatement('UPDATE diaries SET content = ? WHERE id = ?', [
        named,
        row.read<String>('id'),
      ]);
    }
  }

  Future<void> _insertLegacyTag(String id, String name) => customStatement(
    'INSERT OR IGNORE INTO tags (id, name, deleted, last_modified) VALUES (?, ?, 0, 0)',
    [id, name],
  );

  @internal
  Future<void> refreshTagsText([List<String>? diaryIds]) async {
    const update = '''
UPDATE diaries SET tags_text = COALESCE((SELECT group_concat(name, ' ') FROM
  (SELECT t.name FROM diary_tags dt JOIN tags t ON t.id = dt.tag_id
   WHERE dt.diary_id = diaries.id AND t.deleted = 0 ORDER BY dt.seq)), '')''';
    if (diaryIds == null) return customStatement(update);
    for (var start = 0; start < diaryIds.length; start += 500) {
      final chunk = diaryIds.sublist(start, min(start + 500, diaryIds.length));
      await customStatement(
        '$update WHERE id IN (${List.filled(chunk.length, '?').join(',')})',
        chunk,
      );
    }
  }

  /// After locale loading, before sync. Transactional, so a retry adds no
  /// duplicate scene tags.
  Future<void> applyLegacyMoodScenes(String Function(LegacyMoodScene) label) =>
      transaction(() async {
        final pending = await select(legacyMoodScenes).get();
        for (final row in pending) {
          final scene = LegacyMoodScene.values.byName(row.scene);
          final name = Tag.normalize(label(scene));
          if (name == null) continue;
          final tag = Tag.legacyId(name);
          await _insertLegacyTag(tag, name);
          await customStatement(
            'INSERT INTO diary_tags (diary_id, seq, tag_id) '
            'SELECT ?, COALESCE(MAX(seq), -1) + 1, ? FROM diary_tags '
            'WHERE diary_id = ? HAVING NOT EXISTS '
            '(SELECT 1 FROM diary_tags WHERE diary_id = ? AND tag_id = ?)',
            [row.diaryId, tag, row.diaryId, row.diaryId, tag],
          );
        }
        await refreshTagsText([for (final row in pending) row.diaryId]);
        await delete(legacyMoodScenes).go();
      });

  @internal
  bool get hasEmbeddingIndex =>
      KVStore.isInstalled && MoodiaryKVs.embeddingIndexIdentity.get() != null;

  @internal
  Future<void> enqueueEmbed({
    Iterable<String>? diaryIds,
    String? categoryId,
    List<String>? tagIds,
  }) async {
    // Building the index queues every diary, so edits count only after that.
    if (!hasEmbeddingIndex) return;
    Future<void> upsert(String source, List<Object?> args) => customStatement(
      'INSERT INTO embed_queue(diary_id, enqueued_at) $source '
      'ON CONFLICT(diary_id) DO UPDATE SET enqueued_at = '
      'max(enqueued_at + 1, excluded.enqueued_at)',
      args,
    );
    final at = dbTime(.timestamp());
    if (diaryIds != null) {
      final ids = diaryIds.toList();
      for (var i = 0; i < ids.length; i += 400) {
        final chunk = ids.sublist(i, min(i + 400, ids.length));
        await upsert(
          'VALUES ${List.filled(chunk.length, '(?, ?)').join(', ')}',
          [
            for (final id in chunk) ...[id, at],
          ],
        );
      }
    } else if (categoryId != null) {
      await upsert(
        'SELECT id, ? FROM diaries WHERE show = 1 AND category_id = ?',
        [at, categoryId],
      );
    } else if (tagIds != null && tagIds.isNotEmpty) {
      final placeholders = List.filled(tagIds.length, '?').join(', ');
      await upsert(
        'SELECT DISTINCT d.id, ? FROM diaries d '
        'JOIN diary_tags dt ON dt.diary_id = d.id '
        'WHERE d.show = 1 AND dt.tag_id IN ($placeholders)',
        [at, ...tagIds],
      );
    }
  }

  Future<bool> hasVectorTable() async =>
      (await customSelect(
        "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'vec_diary_chunks' "
        "AND EXISTS(SELECT 1 FROM pragma_module_list WHERE name = 'vec0')",
      ).getSingleOrNull()) !=
      null;

  Future<void> _dropVectorTable() async {
    if (await hasVectorTable()) {
      return customStatement('DROP TABLE vec_diary_chunks');
    }
    final tables = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name GLOB 'vec_diary_chunks*'",
    ).get();
    if (tables.isEmpty) return;
    // Only desktop loads vec0, and DROP TABLE fails without it.
    await customStatement('PRAGMA writable_schema = ON');
    try {
      await customStatement(
        "DELETE FROM sqlite_master WHERE name = 'vec_diary_chunks'",
      );
    } finally {
      await customStatement('PRAGMA writable_schema = RESET');
    }
    for (final table in tables) {
      final name = table.read<String>('name');
      if (name != 'vec_diary_chunks') {
        await customStatement('DROP TABLE "$name"');
      }
    }
  }

  Future<void> clearEmbeddingIndex() => transaction(() async {
    await _dropVectorTable();
    await delete(diaryChunks).go();
    await delete(embedQueue).go();
  });

  Future<void> clearAll() async {
    await transaction(() async {
      await customStatement('PRAGMA defer_foreign_keys = ON');
      for (final table in allTables) {
        // The delete trigger on diaries empties diary_fts.
        if (table is VirtualTableInfo) continue;
        await delete(table).go();
      }
      // allTables omits vec0 virtual tables.
      await _dropVectorTable();
    });
  }
}
