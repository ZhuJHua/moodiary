import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart'
    show MobileSystemPhoto;
import 'package:moodiary_editor/src/application/photo_imports.dart';
import 'package:moodiary_files/moodiary_files.dart';

PhotoAsset _asset(String id, {bool? local = true}) => PhotoAsset(
  id: id,
  isVideo: false,
  width: 1200,
  height: 900,
  createdMs: 1,
  modifiedMs: 2,
  durationMs: 0,
  isFavourite: false,
  isLocal: local,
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
  testWidgets(
    'system files retry in order without library access or deleting the source',
    (tester) async {
      final files = [
        for (final name in ['b.mp4', 'a.jpg'])
          File('${library.dir.path}/$name')..writeAsStringSync('data'),
      ];
      var fail = true;
      queue.add(
        library,
        [
          for (final file in files)
            MobileSystemPhoto(
              XFile(file.path),
              isVideo: file.path.endsWith('.mp4'),
            ),
        ],
        target,
        (a, file) async {
          if (fail) return null;
          return file.name;
        },
      );
      await tester.pump();
      expect(queue.visible.single.error, PhotoError.unknown);
      expect(target.added, isEmpty);
      fail = false;
      queue.retry(queue.visible.single);
      await tester.pump();
      expect(target.added, ['b.mp4', 'a.jpg']);
      expect(library.jobs, isEmpty);
      expect(files.every((f) => f.existsSync()), isTrue);
    },
  );
  testWidgets(
    'exports two, waits for retry and commits in order one at a time',
    (tester) async {
      final first = Completer<String>();
      final saves = <String>[];
      queue.add(library, [_asset('a'), _asset('b'), _asset('c')], target, (
        a,
        file,
      ) async {
        saves.add(a.id);
        return a.id == 'a' ? first.future : a.id;
      });
      expect(library.jobs.keys, ['a', 'b']);
      library.finish('b');
      await tester.pump();
      expect(library.jobs.keys, ['a', 'b', 'c']);
      expect(queue.visible, isEmpty);
      library.finish('c');
      library.jobs['a']!.completeError(const PhotoException(.offline));
      await tester.pump();
      expect(queue.visible.single.error, PhotoError.offline);
      expect(saves, isEmpty);
      queue.retry(queue.visible.single);
      library.finish('a');
      await tester.pump(const Duration(milliseconds: 301));
      expect(saves, ['a']);
      expect(queue.visible.length, 3);
      first.complete('a');
      await tester.pump();
      expect(target.added, ['a', 'b', 'c']);
      expect(target.closed, isTrue);
      expect(queue.active, isFalse);
    },
  );
  testWidgets(
    'a failed decode holds its place until removed and a local export drains on leave',
    (tester) async {
      queue.add(
        library,
        [_asset('broken'), _asset('next'), _asset('last')],
        target,
        (a, f) async => a.id == 'broken' ? null : f.name,
      );
      library.finish('next');
      library.finish('broken');
      await tester.pump();
      expect(queue.visible.single.error, PhotoError.unknown);
      expect(target.added, isEmpty);
      queue.remove(queue.visible.single);
      await tester.pump();
      expect(target.added, ['next']);
      final finish = queue.finish();
      expect(target.closed, isFalse);
      library.finish('last');
      await tester.pump();
      expect(await finish, 0);
      expect(target.added, ['next', 'last']);
      expect(target.closed, isTrue);
    },
  );
  testWidgets(
    'cancel frees a slot, leaving drops cloud and drains local work',
    (tester) async {
      queue.add(
        library,
        [
          _asset('cancel'),
          _asset('remote', local: null),
          _asset('local'),
          _asset('more', local: false),
        ],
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
      expect(library.jobs.containsKey('more'), isFalse);
      library.finish('local');
      await tester.pump();
      expect(await exit, 2);
      expect(target.added, ['local']);
      expect(queue.active, isFalse);
    },
  );
}
