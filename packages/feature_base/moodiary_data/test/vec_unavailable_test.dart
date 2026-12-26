import 'package:drift/drift.dart' show GeneratedDatabase;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:sqlite3_simple/sqlite3_simple.dart';

import 'drift/moodiary/generated/schema.dart';
import 'drift/moodiary/generated/schema_v3.dart' as v3;
import 'drift/moodiary/generated/schema_v4.dart' as v4;

/// Mobile never loads vec0 but still has tables created by older versions.
Future<void> _seed(GeneratedDatabase db) async {
  for (final sql in [
    'CREATE TABLE vec_diary_chunks_rowids (id INTEGER PRIMARY KEY)',
    'INSERT INTO vec_diary_chunks_rowids VALUES (1)',
    'PRAGMA writable_schema = ON',
    "INSERT INTO sqlite_master VALUES ('table', 'vec_diary_chunks', 'vec_diary_chunks', 0, "
        "'CREATE VIRTUAL TABLE vec_diary_chunks USING vec0(embedding float[2])')",
    'PRAGMA writable_schema = RESET',
    "INSERT INTO diary_chunks VALUES (1, 'a', 0, 0, 1, 'hash')",
  ]) {
    await db.customStatement(sql);
  }
}

Future<void> _expectGone(MoodiaryDatabase db) async {
  final left = await db
      .customSelect("SELECT 1 FROM sqlite_master WHERE name GLOB 'vec_*'")
      .get();
  expect(left, isEmpty);
  expect(await db.select(db.diaryChunks).get(), isEmpty);
  final check = await db.customSelect('PRAGMA integrity_check').getSingle();
  expect(check.data.values.single, 'ok');
}

void main() {
  final verifier = SchemaVerifier(GeneratedHelper());
  setUpAll(() {
    loadSimpleExtension();
    installJiebaDict();
  });

  test('v3 upgrades without vec0', () async {
    final schema = await verifier.schemaAt(3);
    final old = v3.DatabaseAtV3(schema.newConnection());
    await _seed(old);
    await old.close();
    final db = MoodiaryDatabase.forTesting(schema.newConnection());
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 4);
    await _expectGone(db);
  });

  test('v4 clears the index without vec0', () async {
    final schema = await verifier.schemaAt(4);
    final old = v4.DatabaseAtV4(schema.newConnection());
    await _seed(old);
    await old.close();
    final db = MoodiaryDatabase.forTesting(schema.newConnection());
    addTearDown(db.close);
    expect(await db.hasVectorTable(), isFalse);
    await db.clearEmbeddingIndex();
    await _expectGone(db);
  });
}
