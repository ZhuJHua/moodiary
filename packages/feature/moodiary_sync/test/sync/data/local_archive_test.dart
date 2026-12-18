import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/src/data/archive_apply.dart';
import 'package:moodiary_sync/src/data/codec.dart';
import 'package:moodiary_sync/src/data/impl/backup_archive_impl.dart';
import 'package:moodiary_sync/src/data/impl/local_archive.dart';
import 'package:moodiary_sync/src/data/incremental_engine.dart';
import 'package:moodiary_sync/src/data/model/manifest.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_cancellation_token.dart';
import 'package:moodiary_sync/src/data/sync_stores.dart';
import 'package:path/path.dart' as p;

import '../sync_test_harness.dart';

final class MemoryArchiveSink implements ArchiveSink {
  final Map<String, Uint8List> entries = {};
  final List<String> localFiles = [];
  bool finished = false;

  @override
  Future<void> addBytes(String zipPath, Uint8List data) async {
    entries[zipPath] = data;
  }

  @override
  Future<void> addLocalFile(String zipPath, String filePath) async {
    localFiles.add('$zipPath <- $filePath');
    entries[zipPath] = await File(filePath).readAsBytes();
  }

  @override
  Future<void> finish() async => finished = true;

  Map<String, dynamic> json(String zipPath) =>
      jsonDecode(utf8.decode(entries[zipPath]!)) as Map<String, dynamic>;
}

final class DirArchiveSink implements ArchiveSink {
  final String root;

  DirArchiveSink(this.root);

  File _file(String zipPath) => File(p.join(root, zipPath));

  @override
  Future<void> addBytes(String zipPath, Uint8List data) async {
    final f = _file(zipPath);
    await f.parent.create(recursive: true);
    await f.writeAsBytes(data);
  }

  @override
  Future<void> addLocalFile(String zipPath, String filePath) async {
    final f = _file(zipPath);
    await f.parent.create(recursive: true);
    await File(filePath).copy(f.path);
  }

  @override
  Future<void> finish() async {}
}

final class _EditingTagRepository extends TagRepository {
  _EditingTagRepository(super.db, this._diaries, this._editedDiary);

  final FakeDiaryStore _diaries;
  final Diary _editedDiary;

  @override
  Future<List<String>> adoptLegacyTags(
    List<String> names, {
    bool fromSync = true,
    bool restoring = false,
  }) async {
    await _diaries.insertADiary(_editedDiary);
    return super.adoptLegacyTags(
      names,
      fromSync: fromSync,
      restoring: restoring,
    );
  }
}

void main() {
  late SyncTestEnv env;
  late Directory tmp;

  setUp(() async {
    env = await setUpSyncEnv();
    tmp = await Directory.systemTemp.createTemp('local-archive-test-');
  });

  tearDown(() async {
    await tearDownSyncEnv();
    await tmp.delete(recursive: true);
  });

  LocalArchive makeArchive({
    SyncDiaryStore? diaries,
    SyncCategoryStore? categories,
    SyncTagStore? tags,
    SyncPlaceStore? places,
    SyncTombstoneStore? tombstones,
  }) => LocalArchive(
    (
      diaries: diaries ?? FakeDiaryStore(),
      categories: categories ?? FakeCategoryStore(),
      tags: tags ?? FakeTagStore(),
      places: places ?? FakePlaceStore(),
      tombstones: tombstones ?? FakeTombstoneStore(),
    ),
    env.logger,
    env.container.read(openDiaryRegistryProvider),
    env.container.read(syncPendingStateProvider.notifier),
  );

  Future<void> putMedia(String type, String name) async {
    final f = File(p.join(tmp.path, 'media-src', type, name));
    await f.parent.create(recursive: true);
    await f.writeAsBytes(utf8.encode(name));
  }

  String mediaSrc() => p.join(tmp.path, 'media-src');

  test('a cancelled archive leaves a fresh export usable', () async {
    Future<int> write(SyncCancellationToken token, MemoryArchiveSink sink) =>
        LocalArchive.writeArchive(
          cancellation: token,
          sink: sink,
          diaries: [buildDiary(id: 'entry')],
          categories: [],
          tombstones: [],
          mediaBaseDir: mediaSrc(),
        );
    final cancelled = MemoryArchiveSink();
    await expectLater(
      write(SyncCancellationToken()..requestStop(), cancelled),
      throwsStateError,
    );
    final next = MemoryArchiveSink();
    expect(await write(SyncCancellationToken(), next), 1);
    expect(next.entries, contains(SyncKeys.diaryObjectPath('entry')));
  });

  group('writeArchive 布局', () {
    test('普通条目 + tombstone + 媒体缺失 → 与远端布局一致', () async {
      await putMedia('image', 'img-1.png');
      await putMedia('video', 'video-abc.mp4');
      await putMedia('video', 'thumbnail-abc.jpeg');

      final sink = MemoryArchiveSink();
      await LocalArchive.writeArchive(
        cancellation: SyncCancellationToken(),
        sink: sink,
        diaries: [
          buildDiary(
            id: 'd1',
            modifiedMs: 100,
            text: 'hello',
            images: ['img-1.png'],
            audios: ['audio-1.m4a'],
            videos: ['video-abc.mp4'],
          ),
        ],
        categories: [buildCategory(id: 'c1', modifiedMs: 50)],
        tombstones: [
          buildDiaryTombstone('d2', modifiedMs: 200),
          buildCategoryTombstone('c2', modifiedMs: 60),
        ],
        mediaBaseDir: mediaSrc(),
      );

      expect(sink.finished, isTrue);
      expect(
        sink.entries.keys,
        containsAll([
          'manifest.json',
          'diary/d1.json',
          'category/c1.json',
          'media/image/img-1.png',
          'media/video/video-abc.mp4',
          'media/video/thumbnail-abc.jpeg',
        ]),
      );
      expect(sink.entries.containsKey('diary/d2.json'), isFalse);
      expect(sink.entries.containsKey('category/c2.json'), isFalse);
      expect(sink.entries.containsKey('media/audio/audio-1.m4a'), isFalse);

      final manifest = SyncManifest.fromJson(sink.json('manifest.json'));
      expect(manifest.version, SyncManifest.archiveVersion);
      final d1 = manifest.entries['d:d1']!;
      expect(d1.deleted, isFalse);
      expect(d1.timeMs, atMs(100).millisecondsSinceEpoch);
      expect(
        d1.media,
        unorderedEquals([
          'image/img-1.png',
          'video/video-abc.mp4',
          'video/thumbnail-abc.jpeg',
        ]),
      );
      expect(manifest.entries['d:d2']!.deleted, isTrue);
      expect(manifest.entries['c:c1']!.deleted, isFalse);
      expect(manifest.entries, isNot(contains('c:c2')));

      final diaryJson = sink.json('diary/d1.json');
      expect(diaryJson.containsKey('title'), isFalse);
      expect(diaryJson['contentText'], 'hello');
    });

    test('多篇日记共享同一媒体只进包一次，但都写进各自 manifest 条目', () async {
      await putMedia('image', 'shared.png');
      final sink = MemoryArchiveSink();
      await LocalArchive.writeArchive(
        cancellation: SyncCancellationToken(),
        sink: sink,
        diaries: [
          buildDiary(id: 'a', images: ['shared.png']),
          buildDiary(id: 'b', images: ['shared.png']),
        ],
        categories: const [],
        tombstones: const [],
        mediaBaseDir: mediaSrc(),
      );
      expect(sink.localFiles, hasLength(1));
      final manifest = SyncManifest.fromJson(sink.json('manifest.json'));
      expect(manifest.entries['d:a']!.media, ['image/shared.png']);
      expect(manifest.entries['d:b']!.media, ['image/shared.png']);
    });
  });

  group('writeArchive 增量（remote 非 null）', () {
    test('LWW 过滤：只发比对方新的，含 tombstone；对方没有的不发 tombstone', () async {
      final remote = SyncManifest(
        version: SyncManifest.currentVersion,
        updatedAtMs: 0,
        entries: {
          'd:newer-remote': ManifestEntry(
            timeMs: atMs(2000).millisecondsSinceEpoch,
          ),
          'd:older-remote': ManifestEntry(
            timeMs: atMs(1000).millisecondsSinceEpoch,
          ),
          'd:alive-remote': ManifestEntry(
            timeMs: atMs(1000).millisecondsSinceEpoch,
          ),
          'c:cat-old': ManifestEntry(timeMs: atMs(0).millisecondsSinceEpoch),
        },
      );
      final sink = MemoryArchiveSink();
      final count = await LocalArchive.writeArchive(
        cancellation: SyncCancellationToken(),
        sink: sink,
        diaries: [
          buildDiary(id: 'newer-remote', modifiedMs: 1000),
          buildDiary(id: 'older-remote', modifiedMs: 2000),
          buildDiary(id: 'brand-new', modifiedMs: 100),
        ],
        categories: [buildCategory(id: 'cat-old', modifiedMs: 500)],
        tombstones: [
          buildDiaryTombstone('alive-remote', modifiedMs: 2000),
          buildDiaryTombstone('unknown-tomb', modifiedMs: 2000),
        ],
        mediaBaseDir: mediaSrc(),
        remote: remote,
      );

      final manifest = SyncManifest.fromJson(sink.json('manifest.json'));
      expect(
        manifest.entries.keys,
        unorderedEquals([
          'd:older-remote',
          'd:alive-remote',
          'd:brand-new',
          'c:cat-old',
        ]),
      );
      expect(count, 4);
      expect(manifest.entries['d:alive-remote']!.deleted, isTrue);
      expect(sink.entries.containsKey('diary/newer-remote.json'), isFalse);
      expect(manifest.entries.containsKey('d:unknown-tomb'), isFalse);
      expect(sink.entries.containsKey('diary/older-remote.json'), isTrue);
      expect(sink.entries.containsKey('diary/brand-new.json'), isTrue);
      expect(sink.entries.containsKey('category/cat-old.json'), isTrue);
    });

    test('对方已有的媒体不进包，但仍留在条目 media 列表', () async {
      await putMedia('image', 'both.png');
      await putMedia('image', 'only-local.png');
      final remote = SyncManifest(
        version: SyncManifest.currentVersion,
        updatedAtMs: 0,
        entries: {
          'd:x': ManifestEntry(
            timeMs: atMs(0).millisecondsSinceEpoch,
            media: const ['image/both.png'],
          ),
        },
      );
      final sink = MemoryArchiveSink();
      await LocalArchive.writeArchive(
        cancellation: SyncCancellationToken(),
        sink: sink,
        diaries: [
          buildDiary(
            id: 'x',
            modifiedMs: 1000,
            images: ['both.png', 'only-local.png'],
          ),
        ],
        categories: const [],
        tombstones: const [],
        mediaBaseDir: mediaSrc(),
        remote: remote,
      );
      expect(sink.entries.containsKey('media/image/both.png'), isFalse);
      expect(sink.entries.containsKey('media/image/only-local.png'), isTrue);
      final manifest = SyncManifest.fromJson(sink.json('manifest.json'));
      expect(
        manifest.entries['d:x']!.media,
        unorderedEquals(['image/both.png', 'image/only-local.png']),
      );
    });

    test('对方已是最新 → 条目数 0', () async {
      final remote = SyncManifest(
        version: SyncManifest.currentVersion,
        updatedAtMs: 0,
        entries: {
          'd:a': ManifestEntry(timeMs: atMs(1000).millisecondsSinceEpoch),
        },
      );
      final sink = MemoryArchiveSink();
      final count = await LocalArchive.writeArchive(
        cancellation: SyncCancellationToken(),
        sink: sink,
        diaries: [buildDiary(id: 'a', modifiedMs: 1000)],
        categories: const [],
        tombstones: const [],
        mediaBaseDir: mediaSrc(),
        remote: remote,
      );
      expect(count, 0);
      final manifest = SyncManifest.fromJson(sink.json('manifest.json'));
      expect(manifest.entries, isEmpty);
    });
  });

  test('tag-only LAN delta includes the changed tag object', () async {
    final tag = Tag.legacy('work');
    final sink = MemoryArchiveSink();
    final count = await LocalArchive.writeArchive(
      cancellation: SyncCancellationToken(),
      sink: sink,
      diaries: [],
      categories: [],
      tags: [tag],
      tombstones: [],
      mediaBaseDir: mediaSrc(),
      remote: SyncManifest.empty(),
    );
    expect(count, 1);
    expect(sink.json(SyncKeys.tagObjectPath(tag.id)), tag.toJson());
    expect(SyncManifest.fromJson(sink.json('manifest.json')).entries.keys, [
      SyncKeys.tag(tag.id),
    ]);
  });

  group('importDirectory LWW', () {
    Future<String> buildArchiveDir({
      required List<Diary> diaries,
      List<Category> categories = const [],
      List<Tag> tags = const [],
      List<SyncTombstone> tombstones = const [],
    }) async {
      final dir = p.join(tmp.path, 'archive');
      await LocalArchive.writeArchive(
        cancellation: SyncCancellationToken(),
        sink: DirArchiveSink(dir),
        diaries: diaries,
        categories: categories,
        tags: tags,
        tombstones: tombstones,
        mediaBaseDir: mediaSrc(),
      );
      return dir;
    }

    test(
      'restores tag names and only adds absent deleted catalog rows',
      () async {
        final first = Tag(id: 'tag', name: 'work', lastModified: atMs(100));
        final removed = first.copyWith(id: 'gone', deleted: true);
        final active = first.copyWith(id: 'keep');
        final category = buildCategory(id: 'keep', modifiedMs: 100);
        final dir = await buildArchiveDir(
          diaries: [
            buildDiary(
              id: 'diary',
              modifiedMs: 100,
            ).copyWith(tagIds: [first.id]),
          ],
          tags: [first, removed, active.copyWith(deleted: true)],
          categories: [
            category.copyWith(deleted: true),
            category.copyWith(id: 'gone', deleted: true),
          ],
        );
        final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final tags = TagRepository(db);
        await tags.insertATag(active.copyWith(lastModified: atMs(1)));
        final categories = FakeCategoryStore([
          category.copyWith(lastModified: atMs(1)),
        ]);
        final diaries = FakeDiaryStore();
        final report =
            await makeArchive(
              diaries: diaries,
              categories: categories,
              tombstones: diaries.tombstones,
              tags: RepoSyncTagStore(tags),
            ).importDirectory(
              dir,
              cancellation: SyncCancellationToken(),
              policy: const RestorePolicy(),
              mediaFiles: FakeMediaFiles(),
              cipherProvider: () async => SyncCipher.plaintext,
            );
        expect(report.failed, 0);
        expect(report.tagCount, 2);
        final ids = diaries.diaries['diary']!.tagIds;
        expect(
          resolveTagNames(ids, await tags.getTagsByIds(ids)).single.name,
          'work',
        );
        expect((await tags.getTagById('gone'))!.deleted, isTrue);
        expect((await tags.getTagById('keep'))!.deleted, isFalse);
        expect(categories.categories['keep']!.deleted, isFalse);
        expect(categories.categories['gone']!.deleted, isTrue);
      },
    );

    test(
      'restore preserves archived deletion times on absent catalog rows',
      () async {
        final tag = Tag(
          id: 'tag',
          name: 'work',
          lastModified: atMs(100),
          deleted: true,
        );
        final category = buildCategory(
          id: 'category',
          modifiedMs: 200,
        ).copyWith(deleted: true);
        final dir = await buildArchiveDir(
          diaries: [],
          tags: [tag],
          categories: [category],
        );
        final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final tags = TagRepository(db);
        final categories = CategoryRepository(db);
        final diaries = FakeDiaryStore();

        final report =
            await makeArchive(
              diaries: diaries,
              categories: RepoSyncCategoryStore(categories),
              tombstones: diaries.tombstones,
              tags: RepoSyncTagStore(tags),
            ).importDirectory(
              dir,
              cancellation: SyncCancellationToken(),
              policy: const RestorePolicy(),
              mediaFiles: FakeMediaFiles(),
            );

        expect(report.failed, 0);
        final restoredTag = await tags.getTagById(tag.id);
        expect(restoredTag?.deleted, isTrue);
        expect(restoredTag?.lastModified, tag.lastModified);
        final restoredCategory = await categories.getCategoryById(category.id);
        expect(restoredCategory?.deleted, isTrue);
        expect(restoredCategory?.lastModified, category.lastModified);
      },
    );

    for (final restoring in [true, false]) {
      final policy = restoring ? const RestorePolicy() : const SyncPullPolicy();

      test(
        restoring
            ? 'restore revives categories and tags backed up live'
            : 'sync import keeps newer local category and tag deletions',
        () async {
          final archivedCategory = buildCategory(
            id: 'category',
            modifiedMs: 100,
          ).copyWith(categoryName: 'Archived name');
          final localCategory = archivedCategory.copyWith(
            categoryName: 'Local name',
            deleted: true,
            lastModified: atMs(200),
          );
          final deletedCategory = localCategory.copyWith(id: 'deleted-in-both');
          final archivedTag = Tag(
            id: 'tag',
            name: 'Archived name',
            lastModified: atMs(100),
          );
          final localTag = archivedTag.copyWith(
            name: 'Local name',
            deleted: true,
            lastModified: atMs(200),
          );
          final deletedTag = localTag.copyWith(id: 'deleted-in-both');
          final dir = await buildArchiveDir(
            diaries: [],
            categories: [
              archivedCategory,
              archivedCategory.copyWith(id: deletedCategory.id, deleted: true),
            ],
            tags: [
              archivedTag,
              archivedTag.copyWith(id: deletedTag.id, deleted: true),
            ],
          );
          final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
          addTearDown(db.close);
          final categories = CategoryRepository(db);
          final tags = TagRepository(db);
          await categories.insertACategory(localCategory);
          await categories.insertACategory(deletedCategory);
          await tags.insertATag(localTag);
          await tags.insertATag(deletedTag);
          final diaries = FakeDiaryStore();

          final report =
              await makeArchive(
                diaries: diaries,
                categories: RepoSyncCategoryStore(categories),
                tombstones: diaries.tombstones,
                tags: RepoSyncTagStore(tags),
              ).importDirectory(
                dir,
                cancellation: SyncCancellationToken(),
                policy: policy,
                mediaFiles: FakeMediaFiles(),
                cipherProvider: () async => SyncCipher.plaintext,
              );

          expect(report.failed, 0);
          expect(report.categoryCount, restoring ? 1 : 0);
          expect(report.tagCount, restoring ? 1 : 0);
          expect(report.skipped, restoring ? 2 : 4);
          final category = (await categories.getCategoryById(
            archivedCategory.id,
          ))!;
          final tag = (await tags.getTagById(archivedTag.id))!;
          if (restoring) {
            expect(category.deleted, isFalse);
            expect(category.categoryName, archivedCategory.categoryName);
            expect(
              category.lastModified.isAfter(localCategory.lastModified),
              isTrue,
            );
            expect(tag.deleted, isFalse);
            expect(tag.name, archivedTag.name);
            expect(tag.lastModified.isAfter(localTag.lastModified), isTrue);
          } else {
            expect(category, localCategory);
            expect(tag, localTag);
          }
          expect(
            await categories.getCategoryById(deletedCategory.id),
            deletedCategory,
          );
          expect(await tags.getTagById(deletedTag.id), deletedTag);
        },
      );

      test(
        restoring
            ? 'restores 2.9 diary tag names to resolvable tag IDs'
            : 'sync import keeps deleted legacy tags referenced by 2.9 diaries',
        () async {
          final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
          addTearDown(db.close);
          final tags = TagRepository(db);
          final local = Tag.legacy('travel').copyWith(
            name: 'Local name',
            deleted: true,
            lastModified: atMs(200),
          );
          await tags.insertATag(local);
          final diary = buildDiary(id: 'legacy-tags', modifiedMs: 1000);
          final dir = await buildArchiveDir(diaries: [diary]);
          final legacy = diary.toJson()
            ..remove('tagIds')
            ..['tags'] = ['周末', 'travel'];
          await File(p.join(dir, SyncKeys.diaryObjectPath(diary.id)))
              .writeAsString(jsonEncode(legacy));
          final diaries = FakeDiaryStore();
          final newTagEvent = tags.tagEvents.first;
          final beforeImport = DateTime.timestamp();

          final report =
              await makeArchive(
                diaries: diaries,
                tombstones: diaries.tombstones,
                tags: RepoSyncTagStore(tags),
              ).importDirectory(
                dir,
                cancellation: SyncCancellationToken(),
                policy: policy,
                mediaFiles: FakeMediaFiles(),
                cipherProvider: () async => SyncCipher.plaintext,
              );

          expect(report.failed, 0);
          final ids = diaries.diaries[diary.id]!.tagIds;
          expect(ids, [Tag.legacyId('周末'), local.id]);
          final imported = await tags.getTagsByIds(ids);
          final created = imported[ids.first]!;
          expect(created.deleted, isFalse);
          expect(
            resolveTagNames(ids, imported).map((tag) => tag.name),
            restoring ? ['周末', 'travel'] : ['周末'],
          );
          if (restoring) {
            expect(created.lastModified.isBefore(beforeImport), isFalse);
            expect((await newTagEvent).fromSync, isFalse);
            expect(
              imported[local.id]!.lastModified.isAfter(local.lastModified),
              isTrue,
            );
          } else {
            expect(created.lastModified.millisecondsSinceEpoch, 0);
            expect(imported[local.id], local);
          }
        },
      );
    }

    test('restore skips diaries edited during legacy tag adoption', () async {
      final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final archived = buildDiary(id: 'legacy-tags', modifiedMs: 200);
      final local = archived.copyWith(lastModified: atMs(100));
      final edited = local.copyWith(
        content: TiptapContent.wrapPlainText('Edited'),
        contentText: 'Edited',
        lastModified: atMs(300),
      );
      final diaries = FakeDiaryStore([local]);
      final tags = _EditingTagRepository(db, diaries, edited);
      final dir = await buildArchiveDir(diaries: [archived]);
      final legacy = archived.toJson()
        ..remove('tagIds')
        ..['tags'] = ['travel'];
      await File(p.join(dir, SyncKeys.diaryObjectPath(archived.id)))
          .writeAsString(jsonEncode(legacy));

      final report =
          await makeArchive(
            diaries: diaries,
            tombstones: diaries.tombstones,
            tags: RepoSyncTagStore(tags),
          ).importDirectory(
            dir,
            cancellation: SyncCancellationToken(),
            policy: const RestorePolicy(),
            mediaFiles: FakeMediaFiles(),
            cipherProvider: () async => SyncCipher.plaintext,
          );

      expect(report.failed, 0);
      expect(report.diaryCount, 0);
      expect(report.skipped, 1);
      expect(diaries.diaries[archived.id], edited);
    });

    test('缺 manifest.json 且非旧包 → errNotBackup', () async {
      final dir = p.join(tmp.path, 'empty');
      await Directory(dir).create(recursive: true);
      await expectLater(
        () => makeArchive().importDirectory(
          dir,
          cancellation: SyncCancellationToken(),
        ),
        throwsA(
          isA<SyncException>().having(
            (e) => e.message,
            'message',
            l10n.sync.errNotBackup,
          ),
        ),
      );
    });

    test('2.7.3 真实布局（根目录 <毫秒戳>.isar）→ errLegacyBackup', () async {
      final dir = p.join(tmp.path, 'legacy273');
      await Directory(dir).create(recursive: true);
      await File(p.join(dir, '1699999999999.isar')).writeAsBytes([0]);
      for (final d in ['image', 'audio', 'video', 'font']) {
        await Directory(p.join(dir, d)).create();
      }
      await expectLater(
        () => makeArchive().importDirectory(
          dir,
          cancellation: SyncCancellationToken(),
        ),
        throwsA(
          isA<SyncException>().having(
            (e) => e.message,
            'message',
            l10n.sync.errLegacyBackup,
          ),
        ),
      );
    });

    test('手工拷数据目录打的包（database/default.isar）→ errLegacyBackup', () async {
      final dir = p.join(tmp.path, 'legacyDataDir');
      await Directory(p.join(dir, 'database')).create(recursive: true);
      await File(p.join(dir, 'database', 'default.isar')).writeAsBytes([0]);
      await expectLater(
        () => makeArchive().importDirectory(
          dir,
          cancellation: SyncCancellationToken(),
        ),
        throwsA(
          isA<SyncException>().having(
            (e) => e.message,
            'message',
            l10n.sync.errLegacyBackup,
          ),
        ),
      );
    });

    test('2.8.0 导出的备份（manifest v1、日记带 position 快照）→ 归并成地点后恢复', () async {
      final dir = p.join(tmp.path, 'v1-backup');
      await Directory(p.join(dir, 'diary')).create(recursive: true);
      Map<String, dynamic> legacyDiary(
        String id,
        Map<String, dynamic> position,
      ) => {
        'id': id,
        'title': 't-$id',
        'content': '',
        'contentText': 'Recovered body',
        'time': '2026-01-01T00:00:00.000Z',
        'lastModified': '2026-01-01T00:00:00.000Z',
        'show': true,
        'mood': 'neutral',
        'weather': {'icon': '100', 'temp': '26', 'text': '晴'},
        'imageName': <String>[],
        'audioName': <String>[],
        'videoName': <String>[],
        'tags': <String>[],
        'type': 'tiptap',
        'position': position,
      };
      await File(p.join(dir, SyncKeys.manifestPath)).writeAsString(
        jsonEncode({
          'version': SyncManifest.legacyVersion,
          'updatedAt': 1,
          'entries': {
            'd:a': {'t': 1000},
            'd:b': {'t': 1000},
          },
        }),
      );
      await File(p.join(dir, SyncKeys.diaryObjectPath('a'))).writeAsString(
        jsonEncode(
          legacyDiary('a', {
            'latitude': 30.28,
            'longitude': 120.15,
            'name': '杭州市 西湖区',
          }),
        ),
      );
      await File(p.join(dir, SyncKeys.diaryObjectPath('b'))).writeAsString(
        jsonEncode(
          legacyDiary('b', {
            'latitude': 30.29,
            'longitude': 120.16,
            'name': '杭州市 西湖区',
          }),
        ),
      );

      final diaryStore = FakeDiaryStore();
      final placeStore = FakePlaceStore();
      final report =
          await makeArchive(
            diaries: diaryStore,
            places: placeStore,
            tombstones: diaryStore.tombstones,
          ).importDirectory(
            dir,
            cancellation: SyncCancellationToken(),
            mediaFiles: FakeMediaFiles(),
            cipherProvider: () async => SyncCipher.plaintext,
          );
      expect(report.failed, 0);
      expect(report.diaryCount, 2);
      expect(diaryStore.diaries['a']!.contentText, 't-a\nRecovered body');
      final xihu = Place.idForName('杭州市 西湖区');
      expect(placeStore.places.keys, [xihu], reason: '同名归并成一个地点');
      expect(diaryStore.diaries['a']!.placeId, xihu);
      expect(diaryStore.diaries['b']!.placeId, xihu);
      expect(diaryStore.diaries['a']!.weather?.temp, '26');
    });

    test('归档较新 → 覆盖本地；本地较新 → 保留', () async {
      final dir = await buildArchiveDir(
        diaries: [
          buildDiary(id: 'newer', modifiedMs: 2000, text: 'from-archive'),
          buildDiary(id: 'older', modifiedMs: 1000, text: 'from-archive'),
        ],
      );
      final diaryStore = FakeDiaryStore([
        buildDiary(id: 'newer', modifiedMs: 1000, text: 'local'),
        buildDiary(id: 'older', modifiedMs: 2000, text: 'local'),
      ]);
      final report =
          await makeArchive(
            diaries: diaryStore,
            tombstones: diaryStore.tombstones,
          ).importDirectory(
            dir,
            cancellation: SyncCancellationToken(),
            mediaFiles: FakeMediaFiles(),
          );
      expect(report.failed, 0);
      expect(report.diaryCount, 1);
      expect(diaryStore.diaries['newer']!.contentText, 'from-archive');
      expect(diaryStore.diaries['older']!.contentText, 'local');
    });

    test('新增日记连媒体一起落地', () async {
      await putMedia('image', 'img-1.png');
      final dir = await buildArchiveDir(
        diaries: [
          buildDiary(id: 'fresh', modifiedMs: 100, images: ['img-1.png']),
        ],
        categories: [buildCategory(id: 'c1', modifiedMs: 100)],
      );
      final diaryStore = FakeDiaryStore();
      final categoryStore = FakeCategoryStore();
      final mediaFiles = FakeMediaFiles();
      final report =
          await makeArchive(
            diaries: diaryStore,
            categories: categoryStore,
            tombstones: diaryStore.tombstones,
          ).importDirectory(
            dir,
            cancellation: SyncCancellationToken(),
            mediaFiles: mediaFiles,
          );
      expect(report.failed, 0);
      expect(report.diaryCount, 1);
      expect(report.categoryCount, 1);
      expect(diaryStore.diaries.containsKey('fresh'), isTrue);
      expect(diaryStore.writeOrigins['fresh'], isFalse);
      expect(categoryStore.categories.containsKey('c1'), isTrue);
      expect(mediaFiles.files.containsKey('image/img-1.png'), isTrue);
      expect(mediaFiles.files['image/img-1.png'], utf8.encode('img-1.png'));
    });

    test('归档 tombstone 较新 → 删本地落墓碑并清媒体；本地较新 → 保留', () async {
      final dir = await buildArchiveDir(
        diaries: const [],
        tombstones: [
          buildDiaryTombstone('dead', modifiedMs: 2000),
          buildDiaryTombstone('alive', modifiedMs: 1000),
        ],
      );
      final diaryStore = FakeDiaryStore([
        buildDiary(id: 'dead', modifiedMs: 1000, images: ['img-1.png']),
        buildDiary(id: 'alive', modifiedMs: 2000),
      ]);
      final mediaFiles = FakeMediaFiles()..put('image', 'img-1.png');
      final report =
          await makeArchive(
            diaries: diaryStore,
            tombstones: diaryStore.tombstones,
          ).importDirectory(
            dir,
            cancellation: SyncCancellationToken(),
            mediaFiles: mediaFiles,
          );
      expect(report.failed, 0);
      expect(diaryStore.diaries.containsKey('dead'), isFalse);
      expect(diaryStore.tombstones.rows.containsKey('d:dead'), isTrue);
      expect(
        diaryStore.writeOrigins['dead'],
        isFalse,
        reason: '归档导入应用的删除仍需推送到云端',
      );
      expect(mediaFiles.files.containsKey('image/img-1.png'), isFalse);
      expect(
        diaryStore.diaries.containsKey('alive'),
        isTrue,
        reason: '本地比归档 tombstone 新 → 保留',
      );
    });

    test('E6：恢复模式下归档 tombstone 不删本地日记，也不动磁盘媒体', () async {
      final dir = await buildArchiveDir(
        diaries: const [],
        tombstones: [buildDiaryTombstone('dead', modifiedMs: 2000)],
      );
      final diaryStore = FakeDiaryStore([
        buildDiary(id: 'dead', modifiedMs: 1000, images: ['img-1.png']),
      ]);
      final mediaFiles = FakeMediaFiles()..put('image', 'img-1.png');

      final report =
          await makeArchive(
            diaries: diaryStore,
            tombstones: diaryStore.tombstones,
          ).importDirectory(
            dir,
            cancellation: SyncCancellationToken(),
            policy: const RestorePolicy(),
            mediaFiles: mediaFiles,
          );

      expect(report.failed, 0);
      expect(
        diaryStore.diaries.containsKey('dead'),
        isTrue,
        reason: '备份是「当时存在过什么」的快照，不是删除命令',
      );
      expect(mediaFiles.files.containsKey('image/img-1.png'), isTrue);
      expect(report.diaryCount, 0, reason: '没删也没恢复，不该计进 diaryCount');
    });

    test('E5：恢复模式下本机墓碑不否决恢复（误删能找回）', () async {
      final dir = await buildArchiveDir(
        diaries: [
          buildDiary(id: 'oops', modifiedMs: 1000, text: 'from-archive'),
        ],
      );
      final diaryStore = FakeDiaryStore();
      diaryStore.tombstones.rows['d:oops'] = buildDiaryTombstone(
        'oops',
        modifiedMs: 5000,
      );

      final report =
          await makeArchive(
            diaries: diaryStore,
            tombstones: diaryStore.tombstones,
          ).importDirectory(
            dir,
            cancellation: SyncCancellationToken(),
            policy: const RestorePolicy(),
            mediaFiles: FakeMediaFiles(),
          );

      expect(report.diaryCount, 1);
      expect(diaryStore.diaries['oops']!.contentText, 'from-archive');
    });

    test('a cloud key does not change archive decoding or allow overwriting an editor', () async {
      await installTestKey(List.filled(32, 8));
      final dir = await buildArchiveDir(
        diaries: [
          buildDiary(id: 'a'),
          buildDiary(id: 'b'),
        ],
      );
      final thisToken = Object();
      final registry = env.container.read(openDiaryRegistryProvider);
      await registry.beginEditing('a', thisToken);
      final diaries = FakeDiaryStore();
      final report = await makeArchive(diaries: diaries).importDirectory(
        dir,
        cancellation: SyncCancellationToken(),
        policy: const RestorePolicy(),
        mediaFiles: FakeMediaFiles(),
      );
      expect(report.deferredEditing, 1);
      final backup = SyncBackupArchive.withDependencies(
        () async => dir,
        (_) async => report,
      );
      expect((await backup.import(dir)).failed, 1);
      expect(diaries.diaries.keys, ['b']);
      registry.setEditing('a', editing: false, token: thisToken);
    });
    test('恢复模式下本机更新的编辑仍然赢，并计入 skipped', () async {
      final dir = await buildArchiveDir(
        diaries: [buildDiary(id: 'd1', modifiedMs: 1000, text: 'from-archive')],
      );
      final diaryStore = FakeDiaryStore([
        buildDiary(id: 'd1', modifiedMs: 3000, text: 'local-newer'),
      ]);

      final report =
          await makeArchive(
            diaries: diaryStore,
            tombstones: diaryStore.tombstones,
          ).importDirectory(
            dir,
            cancellation: SyncCancellationToken(),
            policy: const RestorePolicy(),
            mediaFiles: FakeMediaFiles(),
          );

      expect(diaryStore.diaries['d1']!.contentText, 'local-newer');
      expect(report.diaryCount, 0);
      expect(report.skipped, 1, reason: '「跳过」要能和「备份已是最新」区分开');
    });

    test('导入持有同步家族互斥锁（不与 push/pull 交错）', () async {
      final dir = await buildArchiveDir(
        diaries: [buildDiary(id: 'd1', modifiedMs: 100)],
      );
      final gate = Completer<void>();
      final holder = IncrementalSyncEngine.runExclusive(() => gate.future);

      final diaryStore = FakeDiaryStore();
      final importing =
          makeArchive(
            diaries: diaryStore,
            tombstones: diaryStore.tombstones,
          ).importDirectory(
            dir,
            cancellation: SyncCancellationToken(),
            mediaFiles: FakeMediaFiles(),
          );
      await pumpEventQueue();
      expect(diaryStore.diaries, isEmpty, reason: '锁被别的同步家族操作占着时，导入不得落库');

      gate.complete();
      await holder;
      await importing;
      expect(diaryStore.diaries.containsKey('d1'), isTrue);
    });

    test('导入不推进 lastSyncTime', () async {
      final dir = await buildArchiveDir(
        diaries: [buildDiary(id: 'd1', modifiedMs: 100)],
      );
      await makeArchive().importDirectory(
        dir,
        cancellation: SyncCancellationToken(),
        mediaFiles: FakeMediaFiles(),
      );
      expect(MoodiaryKVs.lastSyncTime.get(), anyOf(isNull, 0));
    });
  });
}
