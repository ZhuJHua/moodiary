import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('storage-scanner-'));
  tearDown(() => root.deleteSync(recursive: true));

  String pathOf(String relative) =>
      p.joinAll([root.path, ...relative.split('/')]);
  String supportPath() => p.join(root.path, 'support');
  String cachePath() => p.join(root.path, 'cache');

  void write(String path, int bytes) {
    final file = File(pathOf(path));
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(List.filled(bytes, 0));
  }

  test('areas are disjoint, progress is cumulative, all areas finish', () async {
    final expected = <StorageArea, int>{
      .model: 10,
      .database: 15,
      .font: 3,
      .image: 12,
      .audio: 5,
      .video: 13,
      .file: 7,
      .cache: 24,
      .logs: 23,
      .legacyBackups: 31,
      .other: 37,
    };
    write('support/model/live.bin', 10);
    write('support/database/diary.sqlite', 8);
    write('support/database/jieba/dict', 7);
    write('support/font/a.ttf', 3);
    write('support/image/a.jpg', 10);
    write('support/image/thumb/a.jpg', 2);
    write('support/audio/a.m4a', 5);
    write('support/video/a.mp4', 11);
    write('support/video/thumbnail-a.jpeg', 2);
    write('support/file/a.txt', 7);
    write('cache/tmp', 8);
    write('cache/sync-media/in-use', 11);
    write('support/editor/index.html', 5);
    write('support/error.log', 13);
    write('support/error.log.1', 4);
    write('support/sync_logs/today', 6);
    write('support/database/default.isar.pre-sqlite.bak', 17);
    write('support/database/default.isar.v273bak', 10);
    write('support/migration_backup/diary.json', 4);
    write('support/mmkv/settings', 29);
    write('support/unknown', 8);
    // Enough files to exercise throttled intermediate progress within an area.
    for (var i = 0; i < 450; i++) {
      write('support/image/$i.jpg', 1);
    }
    expected[StorageArea.image] = expected[StorageArea.image]! + 450;
    final events = await StorageScanner(
      supportPath: supportPath(),
      cachePath: cachePath(),
    ).scan(StorageScanInput()).toList();
    expect(events.length, greaterThan(StorageArea.values.length + 1));
    var previousTotal = 0;
    var previousCount = 0;
    var previousDone = <StorageArea>{};
    var previousBytes = <StorageArea, int>{};
    for (final event in events) {
      expect(event.total, greaterThanOrEqualTo(previousTotal));
      expect(event.files, greaterThanOrEqualTo(previousCount));
      expect(event.done.containsAll(previousDone), isTrue);
      for (final area in StorageArea.values) {
        expect(
          event.bytes[area],
          greaterThanOrEqualTo(previousBytes[area] ?? 0),
        );
      }
      previousTotal = event.total;
      previousCount = event.files;
      previousDone = event.done;
      previousBytes = event.bytes;
    }
    expect(events.last.complete, isTrue);
    expect(events.last.done, StorageArea.values.toSet());
    expect(events.last.bytes, expected);
    expect(events.last.candidates[StorageCleanupKind.cache]!.bytes, 13);
    expect(events.last.total, expected.values.fold(0, (a, b) => a + b));
    expect(
      events[3].done,
      containsAll([StorageArea.model, StorageArea.database, StorageArea.font]),
    );
  });

  test(
    'candidates match references and publish only for finalized kinds',
    () async {
      final input = StorageScanInput(
        referencedMedia: (
          images: {'live.jpg'},
          audios: {'live.m4a'},
          videos: {'video-live.mp4'},
          files: {'live.txt'},
        ),
        includeLegacyBackups: true,
      );
      final sizes = {
        'model/live.bin': 1,
        'image/live.jpg': 10,
        'image/orphan.jpg': 11,
        'image/thumb/live_512.jpg': 12,
        'image/thumb/orphan_512.jpg': 13,
        'image/thumb/orphan_base.jpg': 14,
        'image/thumb/unrecognized.jpg': 15,
        'image/thumb/junk.bin': 16,
        'image/thumb/fresh.part': 17,
        'image/thumb/old.part': 18,
        'audio/live.m4a': 19,
        'audio/orphan.m4a': 20,
        'video/video-live.mp4': 21,
        'video/thumbnail-live.jpeg': 22,
        'video/video-orphan.mp4': 23,
        'video/thumbnail-orphan.jpeg': 24,
        'file/live.txt': 25,
        'file/orphan.txt': 26,
        'database/default.isar.pre-sqlite.bak': 27,
        'database/default.isar.v273bak': 28,
        'migration_backup/keep.json': 29,
        'legacy_abandoned/20261124-123456/image/photo.jpg': 30,
      };
      for (final entry in sizes.entries) {
        write('support/${entry.key}', entry.value);
      }
      File(
        pathOf('support/image/thumb/old.part'),
      ).setLastModifiedSync(DateTime.now().subtract(const Duration(hours: 2)));
      for (final name in const ['sync-media', 'export', 'import']) {
        write('cache/$name/in-use', 30);
      }
      write('cache/tmp/a', 31);
      // Neither storage usage nor cleanup follows symlinks.
      try {
        Link(pathOf('support/image/link.jpg'))
            .createSync(pathOf('support/image/orphan.jpg'));
      } on FileSystemException catch (e) {
        if (!Platform.isWindows || e.osError?.errorCode != 1314) rethrow;
      }
      try {
        Link(pathOf('support/model/cycle')).createSync(pathOf('support/model'));
      } on FileSystemException catch (e) {
        if (!Platform.isWindows || e.osError?.errorCode != 1314) rethrow;
      }
      final events = await StorageScanner(
        supportPath: supportPath(),
        cachePath: cachePath(),
      ).scan(input).toList();
      for (final report in events) {
        for (final kind in StorageCleanupKind.values) {
          expect(report.candidates.containsKey(kind), report.finished(kind));
          if (report.finished(kind)) {
            expect(
              report.candidates[kind]!.files.map((file) => file.path),
              events.last.candidates[kind]!.files.map((file) => file.path),
            );
          }
        }
      }
      final report = events.last;
      List<String> names(StorageCleanupKind kind) => report
          .candidates[kind]!
          .files
          .map(
            (f) => p.posix.joinAll(
              p.split(p.relative(f.path, from: supportPath())),
            ),
          )
          .toList();
      expect(
        names(.unusedMedia),
        unorderedEquals([
          'image/orphan.jpg',
          'image/thumb/orphan_512.jpg',
          'image/thumb/orphan_base.jpg',
          'image/thumb/junk.bin',
          'image/thumb/old.part',
          'audio/orphan.m4a',
          'video/video-orphan.mp4',
          'video/thumbnail-orphan.jpeg',
          'file/orphan.txt',
        ]),
      );
      final media = report.candidates[StorageCleanupKind.unusedMedia]!;
      expect(media.counts, {
        MediaType.image: 1,
        MediaType.audio: 1,
        MediaType.video: 1,
        MediaType.file: 1,
      });
      expect(media.areaBytes, {
        StorageArea.image: 72,
        StorageArea.audio: 20,
        StorageArea.video: 47,
        StorageArea.file: 26,
      });
      expect(report.candidates[StorageCleanupKind.cache]!.bytes, 31);
      expect(report.bytes[StorageArea.cache], 121);
      expect(report.candidates[StorageCleanupKind.legacyBackup]!.bytes, 85);
      expect(report.bytes[StorageArea.legacyBackups], 114);
      expect(report.total, sizes.values.fold(121, (sum, size) => sum + size));
      final disabled = await StorageScanner(
        supportPath: supportPath(),
        cachePath: cachePath(),
      ).scan(StorageScanInput()).last;
      expect(
        disabled.candidates[StorageCleanupKind.legacyBackup]!.files,
        isEmpty,
      );
      expect(disabled.bytes, report.bytes);
    },
  );

  test(
    'snapshot cache cleanup retains new files and protected workspaces',
    () async {
      write('cache/idle/scanned', 3);
      write('cache/idle/new', 5);
      write('cache/export/keep', 7);
      final paths = {pathOf('cache/idle/scanned'), pathOf('cache/export/keep')};
      expect(
        await AppFiles.clearCache(cachePath: cachePath(), filePaths: paths),
        3,
      );
      expect(File(pathOf('cache/idle/scanned')).existsSync(), isFalse);
      expect(File(pathOf('cache/idle/new')).existsSync(), isTrue);
      expect(File(pathOf('cache/export/keep')).existsSync(), isTrue);
    },
  );

  test('support cache entries are cleaned with the cache snapshot', () async {
    write('support/editor/index.html', 5);
    write('support/image/a.jpg', 3);
    expect(
      await AppFiles.clearCache(
        cachePath: cachePath(),
        supportPath: supportPath(),
        filePaths: {
          pathOf('support/editor/index.html'),
          pathOf('support/image/a.jpg'),
        },
      ),
      5,
    );
    expect(Directory(pathOf('support/editor')).existsSync(), isFalse);
    expect(File(pathOf('support/image/a.jpg')).existsSync(), isTrue);
  });

  test(
    'cache root and in-use workspaces survive; idle children are removed',
    () async {
      write('cache/sync-media/a', 1);
      write('cache/export/a', 1);
      write('cache/import/a', 1);
      write('cache/idle/a', 1);
      write('cache/temporary', 1);
      expect(await AppFiles.clearCache(cachePath: cachePath()), 2);
      expect(Directory(cachePath()).existsSync(), isTrue);
      for (final name in const ['sync-media', 'export', 'import']) {
        expect(File(pathOf('cache/$name/a')).existsSync(), isTrue);
      }
      expect(Directory(pathOf('cache/idle')).existsSync(), isFalse);
      expect(File(pathOf('cache/temporary')).existsSync(), isFalse);
      await AppFiles.clearCache(
        cachePath: cachePath(),
        protectWorkspaces: false,
      );
      expect(File(pathOf('cache/sync-media/a')).existsSync(), isFalse);
      expect(Directory(pathOf('cache/export')).existsSync(), isFalse);
    },
  );

  test(
    'protected workspaces survive scans and both cleanup modes until reset',
    () async {
      final protected = [
        'sync-media/a',
        'export/a',
        'import/a',
        'backup-import-123/a',
        'external-open-work/notes.pdf',
        'moodiary-backup-20261028.zip',
      ];
      for (final name in protected) {
        write('cache/$name', 7);
        expect(AppFiles.isProtectedCacheEntry(name.split('/').first), isTrue);
      }
      write('cache/idle.zip', 3);
      final report = await StorageScanner(
        supportPath: supportPath(),
        cachePath: cachePath(),
      ).scan(StorageScanInput()).last;
      expect(
        report.candidates[StorageCleanupKind.cache]!.files.single.path,
        pathOf('cache/idle.zip'),
      );
      final allPaths = {
        for (final name in protected) pathOf('cache/$name'),
        pathOf('cache/idle.zip'),
      };
      expect(
        await AppFiles.clearCache(cachePath: cachePath(), filePaths: allPaths),
        3,
      );
      expect(await AppFiles.clearCache(cachePath: cachePath()), 0);
      for (final name in protected) {
        expect(File(pathOf('cache/$name')).existsSync(), isTrue);
      }
      expect(
        await AppFiles.clearCache(
          cachePath: cachePath(),
          protectWorkspaces: false,
        ),
        42,
      );
    },
  );

  test('each candidate list crosses the isolate once', () async {
    write('cache/old.bin', 5);
    for (var i = 0; i < 450; i++) {
      write('support/image/$i.jpg', 1);
    }
    final payloads = <StorageReport>[];
    final reports = await StorageScanner(
      supportPath: supportPath(),
      cachePath: cachePath(),
      onWorkerReport: payloads.add,
    ).scan(StorageScanInput()).toList();
    final sent = <StorageCleanupKind>{};
    var previousDone = <StorageArea>{};
    for (final payload in payloads) {
      for (final kind in payload.candidates.keys) {
        expect(sent.add(kind), isTrue, reason: '$kind was sent twice');
        expect(previousDone.containsAll(kind.areas), isFalse);
        expect(payload.done.containsAll(kind.areas), isTrue);
      }
      if (payload.done.length == previousDone.length) {
        expect(payload.candidates, isEmpty);
      }
      previousDone = payload.done;
    }
    expect(sent, StorageCleanupKind.values.toSet());
    expect(payloads.where((p) => p.candidates.isEmpty).length, greaterThan(2));
    for (final report in reports.where(
      (r) => r.done.contains(StorageArea.cache),
    )) {
      expect(report.candidates[StorageCleanupKind.cache]!.bytes, 5);
    }
    expect(
      reports.last.candidates[StorageCleanupKind.unusedMedia]!.files,
      hasLength(450),
    );
  });

  test('cleaned kinds are removed from candidates and area totals', () {
    final report = StorageReport(
      bytes: const {StorageArea.file: 100, StorageArea.cache: 50},
      done: StorageArea.values.toSet(),
      area: .other,
      files: 3,
      candidates: {
        StorageCleanupKind.unusedMedia: StorageCandidates(const [
          StorageCandidate(path: '/a.txt', bytes: 40, area: .file),
        ]),
        StorageCleanupKind.cache: StorageCandidates(const [
          StorageCandidate(path: '/c', bytes: 50, area: .cache),
        ]),
      },
    );
    final left = report.without({StorageCleanupKind.unusedMedia});
    expect(left.bytes[StorageArea.file], 60);
    expect(left.bytes[StorageArea.cache], 50);
    expect(left.candidates.keys, [StorageCleanupKind.cache]);
    expect(left.complete, isTrue);
  });
}
