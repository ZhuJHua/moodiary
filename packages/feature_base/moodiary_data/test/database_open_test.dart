import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

class _ProbeFailure extends QueryInterceptor {
  final error = StateError('probe failed');
  bool closed = false;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (statement == 'SELECT 1') throw error;
    return super.runSelect(executor, statement, args);
  }

  @override
  Future<void> close(QueryExecutor inner) async {
    await super.close(inner);
    closed = true;
  }
}

void main() {
  test(
    'failed readiness probe closes the connection before reporting the error',
    () async {
      final failure = _ProbeFailure();
      final db = MoodiaryDatabase.forTesting(
        NativeDatabase.memory().interceptWith(failure),
      );
      await expectLater(
        MoodiaryDatabase.probeConnection(db),
        throwsA(same(failure.error)),
      );
      expect(failure.closed, isTrue);
    },
  );

  test('open waits for a brief exclusive lock', () async {
    final dir = Directory.systemTemp.createTempSync('database_open_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/moodiary.db';
    final holder = sqlite3.sqlite3.open(path)..execute('BEGIN EXCLUSIVE');
    var released = false;
    Timer(const Duration(milliseconds: 500), () {
      released = true;
      holder.close();
    });

    final db = await MoodiaryDatabase.open(
      path: path,
      jiebaDictDir: '${dir.path}/jieba',
    );
    addTearDown(db.close);
    expect(released, isTrue);
  });
}
