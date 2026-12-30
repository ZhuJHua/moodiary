import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_editor/src/application/photo_imports.dart';
import 'package:moodiary_files/moodiary_files.dart';

PhotoAsset _asset(String id) => PhotoAsset(
  id: id,
  isVideo: false,
  width: 1200,
  height: 900,
  createdMs: 1,
  modifiedMs: 2,
  durationMs: 0,
);

class _Target implements PhotoInsertion {
  final added = <String>[];
  bool closed = false;
  @override
  void insert(PhotoAsset a, String name) {
    added.add(name);
  }

  @override
  void dispose() {
    closed = true;
  }
}

class _Library extends Fake implements PhotoLibrary {
  final jobs = <String, Completer<PhotoFile>>{};
  final progress = <String, ValueChanged<double>>{};
  final cancelled = <String>[];
  final dir = Directory.systemTemp.createTempSync('import-');
  @override
  PhotoOperation<PhotoFile> export(
    String id, {
    ValueChanged<double>? onProgress,
  }) {
    final task = jobs[id] = Completer();
    progress[id] = onProgress!;
    return PhotoOperation(task.future, () async {
      cancelled.add(id);
      task.completeError(const PhotoException(.cancelled));
    });
  }

  void finish(String id) => jobs[id]!.complete((
    path: '${dir.path}/$id',
    mime: 'image/heic',
    name: id,
  ));
}

void main() {
  late _Library library;
  late PhotoImports queue;
  late _Target target;
  Future<String> save(PhotoAsset a, PhotoFile file) async => file.name;
  setUp(() {
    library = _Library();
    target = _Target();
    queue = PhotoImports();
  });
  tearDown(() {
    queue.dispose();
    library.dir.deleteSync(recursive: true);
  });
  testWidgets('imports in order, and a failure holds its place until retry', (
    tester,
  ) async {
    queue.add(library, [_asset('a'), _asset('b')], target, save);
    expect(library.jobs.keys, ['a']);
    expect(queue.visible, isEmpty);
    library.jobs['a']!.completeError(const PhotoException(.offline));
    await tester.pump();
    expect(queue.visible.first.error, PhotoError.offline);
    expect(library.jobs.keys, ['a']);
    queue.retry(queue.visible.first);
    library.finish('a');
    await tester.pump();
    library.finish('b');
    await tester.pump();
    expect(target.added, ['a', 'b']);
    expect(target.closed, isTrue);
    expect(queue.active, isFalse);
  });
  testWidgets('leaving drops a remote photo and finishes local ones', (
    tester,
  ) async {
    queue.add(
      library,
      [_asset('cancel'), _asset('remote'), _asset('local')],
      target,
      save,
    );
    await tester.pump(const Duration(milliseconds: 310));
    queue.remove(queue.visible.first);
    await tester.pump();
    final exit = queue.finish();
    library.progress['remote']!(.1);
    await tester.pump();
    expect(library.cancelled, ['cancel', 'remote']);
    library.finish('local');
    await tester.pump();
    expect(await exit, 1);
    expect(target.added, ['local']);
    expect(queue.active, isFalse);
  });
}
