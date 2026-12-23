import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show GeneratedDatabase, TableInfo, Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3_vec/sqlite3_vec.dart';

Uint8List _f32(List<double> v) => Float32List.fromList(v).buffer.asUint8List();

class _BareDatabase extends GeneratedDatabase {
  _BareDatabase(super.e);

  @override
  Iterable<TableInfo> get allTables => const [];

  @override
  int get schemaVersion => 1;
}

void main() {
  test('vec0 在后台 isolate 连接（含 readPool 读连接）上可用', () async {
    // Process-wide: register once, before any connection opens.
    loadSqliteVec();

    final dir = await Directory.systemTemp.createTemp('vec_bg_test');
    addTearDown(() => dir.delete(recursive: true));
    final db = _BareDatabase(
      NativeDatabase.createInBackground(
        File('${dir.path}/test.db'),
        readPool: 2,
      ),
    );
    addTearDown(db.close);

    await db.customStatement(
      'CREATE VIRTUAL TABLE vec_t USING vec0(embedding float[4])',
    );
    await db.customStatement(
      'INSERT INTO vec_t(rowid, embedding) VALUES (1, ?)',
      [
        _f32([1, 0, 0, 0]),
      ],
    );

    final version = await db
        .customSelect('SELECT vec_version() AS v')
        .getSingle();
    expect(version.read<String>('v'), startsWith('v0.1.9'));

    final rows = await db
        .customSelect(
          'SELECT rowid FROM vec_t WHERE embedding MATCH ? AND k = 1',
          variables: [
            Variable(_f32([1, 0, 0, 0])),
          ],
        )
        .get();
    expect(rows.single.read<int>('rowid'), 1);
  });
}
