import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/src/data/codec.dart';
import 'package:moodiary_sync/src/data/incremental_engine.dart';
import 'package:moodiary_sync/src/data/model/manifest.dart';
import 'package:moodiary_sync/src/data/model/sync_event.dart';
import 'package:moodiary_sync/src/data/remote_lease.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_cancellation_token.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';
import 'package:moodiary_sync/src/data/sync_key_manager.dart';
import 'package:moodiary_sync/src/data/sync_keyfile.dart';
import 'package:moodiary_sync/src/data/sync_logger.dart';
import 'package:moodiary_sync/src/data/sync_stores.dart';

import '../sync_test_harness.dart';

void main() {
  late SyncTestEnv env;
  late SyncLogger logger;

  setUp(() async {
    env = await setUpSyncEnv();
    logger = env.logger;
    await env.configureBackend(.webdav);
  });

  tearDown(tearDownSyncEnv);

  IncrementalSyncEngine engineOn(
    FakeRemoteBackend backend, {
    FakeDiaryStore? diaries,
    FakeCategoryStore? categories,
    SyncTagStore? tags,
    FakeTombstoneStore? tombstones,
    FakeMediaFiles? media,
    Future<SyncCipher> Function()? cipherProvider,
    SyncCancellationToken? cancellation,
    int concurrency = 4,
    Set<String>? configured,
  }) {
    final tombstoneStore =
        tombstones ??
        diaries?.tombstones ??
        categories?.tombstones ??
        FakeTombstoneStore();
    return IncrementalSyncEngine(
      backend,
      logger: logger,
      cancellation: cancellation ?? SyncCancellationToken(),
      openDiaries: env.container.read(openDiaryRegistryProvider),
      dirty: env.container.read(syncDirtyDiaryIdsProvider.notifier),
      pending: env.container.read(syncPendingStateProvider.notifier),
      configuredBackends: () async =>
          configured ??
          (await env.configuredBackends())
              .map((id) => id.split(':').first)
              .toSet(),
      diaryStore: diaries ?? FakeDiaryStore(const [], tombstoneStore),
      categoryStore: categories ?? FakeCategoryStore(const [], tombstoneStore),
      tagStore: tags ?? FakeTagStore(),
      placeStore: FakePlaceStore(const [], tombstoneStore),
      tombstoneStore: tombstoneStore,
      mediaFiles: media ?? FakeMediaFiles(),
      cipherProvider: cipherProvider ?? () async => SyncCipher.plaintext,
      concurrency: concurrency,
    );
  }

  Future<void> seedRemote(
    FakeRemoteBackend backend, {
    List<dynamic> diaries = const [],
    List<dynamic> cats = const [],
    FakeMediaFiles? media,
  }) async {
    await IncrementalSyncEngine(
      backend,
      logger: logger,
      cancellation: SyncCancellationToken(),
      openDiaries: env.container.read(openDiaryRegistryProvider),
      dirty: env.container.read(syncDirtyDiaryIdsProvider.notifier),
      pending: env.container.read(syncPendingStateProvider.notifier),
      configuredBackends: () async => (await env.configuredBackends())
          .map((id) => id.split(':').first)
          .toSet(),
      diaryStore: FakeDiaryStore(diaries.cast()),
      categoryStore: FakeCategoryStore(cats.cast()),
      tagStore: FakeTagStore(),
      placeStore: FakePlaceStore(),
      tombstoneStore: FakeTombstoneStore(),
      mediaFiles: media ?? FakeMediaFiles(),
      cipherProvider: () async => SyncCipher.plaintext,
      concurrency: 4,
    ).push();
  }

  Uint8List jsonBytes(Object v) => .fromList(utf8.encode(jsonEncode(v)));

  test('manifest 4 can mix legacy and single-document diaries', () async {
    final backend = FakeRemoteBackend();
    final current = TiptapContent.wrapPlainText('body');
    final objects = [
      ('md', 'markdown', '# Heading', 'Heading', 'Heading'),
      (
        'legacy',
        'tiptap',
        jsonEncode({
          ...jsonDecode(current) as Map,
          'attrs': {'v': 2},
        }),
        'Title',
        'Title\nbody',
      ),
      ('current', 'tiptap', current, 'stale', 'body'),
      ('empty', 'tiptap', '', 'Recovered', 'Recovered\nbody'),
    ];
    final sources = [
      for (final (id, _, _, _, _) in objects)
        buildDiary(id: id, modifiedMs: 123, text: 'body'),
    ];
    await seedRemote(backend, diaries: sources);
    for (final (idx, (_, type, content, title, _)) in objects.indexed) {
      final diary = sources[idx];
      backend.objects[SyncKeys.diaryObjectPath(diary.id)] = jsonBytes({
        ...diary.toJson(),
        'type': type,
        'content': content,
        'title': title,
      });
    }
    final store = FakeDiaryStore();
    expect((await engineOn(backend, diaries: store).pull()).failed, 0);
    for (final (id, _, _, _, expected) in objects) {
      final diary = store.diaries[id]!;
      expect(
        (
          diary.type,
          TiptapContent.rawVersion(diary.content),
          diary.contentText,
          diary.lastModified,
        ),
        ('tiptap', 3, expected, atMs(123)),
      );
    }
  });

  test(
    'pull converts legacy moods and scene tags in the current UI language',
    () async {
      final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final tags = TagRepository(db);
      addTearDown(() => LocaleSettings.setLocale(AppLocale.zh));
      for (final locale in AppLocale.values) {
        await LocaleSettings.setLocale(locale);
        final backend = FakeRemoteBackend();
        final legacy = {
          'positive': DiaryMood.good,
          'love': DiaryMood.great,
          'neutral': null,
          'travel': null,
        };
        final source = [
          for (final name in legacy.keys) buildDiary(id: name, modifiedMs: 100),
        ];
        await seedRemote(backend, diaries: source);
        for (final diary in source) {
          final json = diary.toJson()
            ..remove('tagIds')
            ..['mood'] = diary.id;
          if (diary.id == 'travel') {
            json['tags'] = [l10n.common.legacySceneTravel];
          }
          backend.objects[SyncKeys.diaryObjectPath(diary.id)] = jsonBytes(json);
        }
        final store = FakeDiaryStore();
        final report = await engineOn(
          backend,
          diaries: store,
          tags: RepoSyncTagStore(tags),
        ).pull();
        expect(report.failed, 0);
        expect(store.diaries, hasLength(4));
        for (final entry in legacy.entries) {
          final diary = store.diaries[entry.key]!;
          expect(diary.mood, entry.value, reason: entry.key);
          expect(diary.lastModified, atMs(100));
        }
        expect(store.diaries['travel']!.tagIds, [
          Tag.legacyId(l10n.common.legacySceneTravel),
        ]);
      }
    },
  );

  test('legacy pull skips tag adoption when a newer local edit wins', () async {
    final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final tags = TagRepository(db);
    final backend = FakeRemoteBackend();
    final diary = buildDiary(id: 'a', modifiedMs: 100);
    await seedRemote(backend, diaries: [diary]);
    final path = SyncKeys.diaryObjectPath(diary.id);
    backend.objects[path] = jsonBytes(
      diary.toJson()
        ..remove('tagIds')
        ..['tags'] = ['legacy'],
    );
    final store = FakeDiaryStore();
    backend.beforeOp = (op, key) {
      if (op == 'read' && key == path) {
        store.diaries[diary.id] = diary.copyWith(lastModified: atMs(200));
      }
    };
    final report = await engineOn(
      backend,
      diaries: store,
      tags: RepoSyncTagStore(tags),
    ).pull();
    expect(report.failed, 0);
    expect(report.diaryCount, 0);
    expect(store.diaries[diary.id]!.lastModified, atMs(200));
    expect(await tags.getAllTags(includeDeleted: true), isEmpty);
  });

  test('two devices exchange tags before diaries and rename and delete independently', () async {
    final backend = FakeRemoteBackend();
    final first = Tag(id: 'a', name: 'work', lastModified: atMs(10));
    final second = first.copyWith(id: 'b');
    final tagsA = FakeTagStore([first]);
    final tagsB = FakeTagStore([second]);
    final diary = buildDiary(
      id: 'diary',
      modifiedMs: 20,
    ).copyWith(tagIds: ['a', 'b']);
    final diariesB = FakeDiaryStore();
    final deviceA = engineOn(
      backend,
      tags: tagsA,
      diaries: FakeDiaryStore([diary]),
    );
    final deviceB = engineOn(backend, tags: tagsB, diaries: diariesB);
    await deviceA.push();
    expect(
      backend.ops.indexOf('write tag/a.json'),
      lessThan(backend.ops.indexOf('write diary/diary.json')),
    );
    backend.ops.clear();
    expect((await deviceB.sync()).failed, 0);
    expect(
      backend.ops.indexOf('read tag/a.json'),
      lessThan(backend.ops.indexOf('read diary/diary.json')),
    );
    expect(
      resolveTagNames(diary.tagIds, tagsB.tags).map((entry) => entry.name),
      ['work'],
    );
    tagsA.tags['a'] = first.copyWith(name: 'home', lastModified: atMs(30));
    await deviceA.push();
    expect((await deviceB.pull()).tagCount, 1);
    expect(tagsB.tags['a']!.name, 'home');
    expect(diariesB.diaries['diary'], diary);
    tagsA.tags['a'] = tagsA.tags['a']!.copyWith(
      deleted: true,
      lastModified: atMs(40),
    );
    await deviceA.push();
    expect((await deviceB.pull()).tagCount, 1);
    expect(tagsB.tags['a']!.deleted, isTrue);
    expect(diariesB.diaries['diary']!.lastModified, atMs(20));
    backend.objects.remove('tag/a.json');
    expect((await engineOn(backend).pull()).failed, 1);
  });

  test(
    'legacy category tombstones create deleted rows unless local is newer',
    () async {
      final backend = FakeRemoteBackend();
      backend.objects[SyncKeys.manifestPath] = jsonBytes({
        'version': 3,
        'entries': {
          for (final id in ['old', 'absent', 'new'])
            'c:$id': {'t': atMs(20).millisecondsSinceEpoch, 'd': true},
        },
      });
      final categories = FakeCategoryStore([
        buildCategory(id: 'old', modifiedMs: 10, name: 'old name'),
        buildCategory(id: 'new', modifiedMs: 30),
      ]);
      final report = await engineOn(backend, categories: categories).pull();
      expect(report.categoryCount, 2);
      expect(categories.categories['old']!.categoryName, 'old name');
      expect(categories.categories['absent']!.categoryName, '');
      for (final id in ['old', 'absent']) {
        expect(categories.categories[id]!.deleted, isTrue);
        expect(categories.categories[id]!.lastModified, atMs(20));
      }
      expect(categories.categories['new']!.deleted, isFalse);
      await engineOn(backend, categories: categories).push();
      expect(backend.manifest()!.entries['c:old']!.deleted, isFalse);
      expect(backend.objects, contains('category/old.json'));
    },
  );

  test('pull pauses before migrating plaintext with a local DEK', () async {
    final backend = FakeRemoteBackend();
    backend.objects[SyncKeys.manifestPath] = jsonBytes({
      'version': 3,
      'entries': {},
    });
    await SyncKeyManager.storeDek(SyncKeyManager.generateDek());
    final before = Map.of(backend.objects);
    await expectLater(
      engineOn(backend, cipherProvider: SyncCipher.current).pull(),
      throwsA(isA<SyncKeyConflictException>()),
    );
    expect(backend.objects, before);
  });
  for (final interruption in ['none', 'before', 'readback']) {
    test('v3 format barrier with interruption $interruption', () async {
      final backend = FakeRemoteBackend();
      backend.objects[SyncKeys.manifestPath] = jsonBytes({
        'version': 3,
        'entries': {
          'd:old': {'t': 1},
        },
      });
      final tags = FakeTagStore([Tag.legacy('work')]);
      SyncManifest readAsLegacyClient() {
        final json = jsonDecode(
          utf8.decode(backend.objects[SyncKeys.manifestPath]!),
        ) as Map<String, dynamic>;
        final version = json['version'] as int;
        if (version < 1 || version > 3) {
          throw SyncException(
            l10n.sync.errManifestVersion(remote: version, local: 3),
          );
        }
        return SyncManifest.fromJson(json);
      }

      expect(readAsLegacyClient().entries.keys, ['d:old']);
      backend.beforeOp = (op, key) {
        if (op == 'write' && key.startsWith('tag/')) {
          expect(readAsLegacyClient, throwsA(isA<SyncException>()));
        }
        if (key != SyncKeys.manifestPath) return;
        if (interruption == 'before' && op == 'write') {
          throw StateError('interrupted');
        }
        if (op == 'read' &&
            backend.manifest()!.version == 5 &&
            interruption == 'readback') {
          throw StateError('interrupted');
        }
      };
      final run = engineOn(backend, tags: tags).push();
      if (interruption == 'none') {
        expect((await run).tagCount, 1);
        final writes = backend.ops.where(
          (op) => op.startsWith('write ') && op != 'write sync.lock',
        );
        expect(writes.first, 'write keys.json');
        expect(writes.last, 'write manifest.json');
        expect(backend.manifest()!.version, greaterThan(3));
      } else {
        await expectLater(run, throwsA(isA<StateError>()));
        expect(backend.manifest()!.version, interruption == 'before' ? 3 : 5);
        expect(backend.manifest()!.entries.keys, ['d:old']);
        expect(
          backend.objects.keys.where((key) => key.startsWith('tag/')),
          isEmpty,
        );
      }
    });
  }

  group('push — first sync', () {
    test('uploads all diaries + categories and writes a v5 manifest', () async {
      final backend = FakeRemoteBackend();
      final store = FakeDiaryStore([
        buildDiary(id: 'a', modifiedMs: 100, text: 'A'),
        buildDiary(id: 'b', modifiedMs: 200, text: 'B'),
      ]);
      final cats = FakeCategoryStore([buildCategory(id: 'c1', modifiedMs: 50)]);

      final report = await engineOn(
        backend,
        diaries: store,
        categories: cats,
      ).push();

      expect(report.diaryCount, 2);
      expect(report.categoryCount, 1);
      expect(report.failed, 0);
      expect(backend.hasObject(SyncKeys.diaryObjectPath('a')), isTrue);
      expect(backend.hasObject(SyncKeys.diaryObjectPath('b')), isTrue);
      expect(backend.hasObject(SyncKeys.categoryObjectPath('c1')), isTrue);

      final manifest = backend.manifest()!;
      expect(manifest.version, SyncManifest.currentVersion);
      expect(manifest.entries.keys, containsAll(['d:a', 'd:b', 'c:c1']));
      expect(manifest.entries['d:a']!.timeMs, atMs(100).millisecondsSinceEpoch);
      expect(MoodiaryKVs.lastSyncTime.get(), greaterThan(0));
    });

    test('initializes an empty destination before first push', () async {
      final backend = FakeRemoteBackend();
      final report = await engineOn(backend).push();
      expect(report.diaryCount, 0);
      expect(backend.opCount('write', SyncKeys.manifestPath), 1);
      expect(backend.manifest()!.entries, isEmpty);
      expect(backend.objects[SyncKeys.keysPath], SyncKeyfile.sentinel);
    });
  });

  group('push — open-diary skip', () {
    test('skips diaries open in the editor, uploads the rest', () async {
      final backend = FakeRemoteBackend();
      final store = FakeDiaryStore([
        buildDiary(id: 'open', modifiedMs: 100, text: 'editing'),
        buildDiary(id: 'closed', modifiedMs: 100, text: 'done'),
      ]);
      env.container
          .read(openDiaryRegistryProvider)
          .setEditing('open', editing: true);
      addTearDown(
        () => env.container
            .read(openDiaryRegistryProvider)
            .setEditing('open', editing: false),
      );

      final report = await engineOn(backend, diaries: store).push();

      expect(report.diaryCount, 1);
      expect(report.skippedOpen, 1);
      expect(backend.hasObject(SyncKeys.diaryObjectPath('closed')), isTrue);
      expect(backend.hasObject(SyncKeys.diaryObjectPath('open')), isFalse);
      expect(backend.manifest()!.entries.keys, isNot(contains('d:open')));
    });

    test('uploads a previously-open diary once it is closed', () async {
      final backend = FakeRemoteBackend();
      final store = FakeDiaryStore([buildDiary(id: 'a', modifiedMs: 100)]);

      env.container
          .read(openDiaryRegistryProvider)
          .setEditing('a', editing: true);
      addTearDown(
        () => env.container
            .read(openDiaryRegistryProvider)
            .setEditing('a', editing: false),
      );
      final first = await engineOn(backend, diaries: store).push();
      expect(first.diaryCount, 0);
      expect(backend.hasObject(SyncKeys.diaryObjectPath('a')), isFalse);

      env.container
          .read(openDiaryRegistryProvider)
          .setEditing('a', editing: false);
      final second = await engineOn(backend, diaries: store).push();
      expect(second.diaryCount, 1);
      expect(backend.hasObject(SyncKeys.diaryObjectPath('a')), isTrue);
    });
  });

  group('sync — report keeps the two directions apart', () {
    test(
      'one local-only + one remote-only diary → pushed 1 / pulled 1',
      () async {
        final backend = FakeRemoteBackend();
        await seedRemote(
          backend,
          diaries: [buildDiary(id: 'remote', modifiedMs: 100, text: 'R')],
        );
        final store = FakeDiaryStore([
          buildDiary(id: 'local', modifiedMs: 100, text: 'L'),
        ]);

        final report = await engineOn(backend, diaries: store).sync();

        expect(report.pushed.diaries, 1);
        expect(report.pulled.diaries, 1);
        expect(report.diaryCount, 2);
        expect(report.changedNothing, isFalse);
        expect(report.failed, 0);
        expect(store.diaries.keys, containsAll(['local', 'remote']));
        expect(
          backend.manifest()!.entries.keys,
          containsAll(['d:local', 'd:remote']),
        );

        final again = await engineOn(backend, diaries: store).sync();
        expect(again.changedNothing, isTrue);
        expect(again.pushed.isEmpty, isTrue);
        expect(again.pulled.isEmpty, isTrue);
      },
    );

    test('trigger lands in syncStart / syncEnd payloads', () async {
      final backend = FakeRemoteBackend();
      final events = <SyncEvent>[];
      final sub = logger.events.listen(events.add);
      addTearDown(sub.cancel);

      await IncrementalSyncEngine(
        backend,
        logger: logger,
        cancellation: SyncCancellationToken(),
        openDiaries: env.container.read(openDiaryRegistryProvider),
        dirty: env.container.read(syncDirtyDiaryIdsProvider.notifier),
        pending: env.container.read(syncPendingStateProvider.notifier),
        configuredBackends: () async => (await env.configuredBackends())
            .map((id) => id.split(':').first)
            .toSet(),
        diaryStore: FakeDiaryStore(const []),
        categoryStore: FakeCategoryStore(const []),
        tagStore: FakeTagStore(),
        placeStore: FakePlaceStore(),
        tombstoneStore: FakeTombstoneStore(),
        mediaFiles: FakeMediaFiles(),
        cipherProvider: () async => SyncCipher.plaintext,
        concurrency: 2,
        trigger: .close,
      ).push();

      final starts = events.where((e) => e.kind == .syncStart);
      expect(starts, isNotEmpty);
      expect(starts.every((e) => e.payload?['trigger'] == 'close'), isTrue);
      final ends = events.where((e) => e.kind == .syncEnd);
      expect(ends.every((e) => e.payload?['trigger'] == 'close'), isTrue);
    });
  });

  group('push — dirty badge', () {
    test('clears 待同步 for an uploaded diary after commit', () async {
      final backend = FakeRemoteBackend();
      final store = FakeDiaryStore([buildDiary(id: 'a', modifiedMs: 100)]);
      env.container.read(syncDirtyDiaryIdsProvider.notifier).markDirty('a');
      addTearDown(
        () => env.container
            .read(syncDirtyDiaryIdsProvider.notifier)
            .clearDirty('a'),
      );

      await engineOn(backend, diaries: store).push();

      expect(
        env.container.read(syncDirtyDiaryIdsProvider).contains('a'),
        isFalse,
      );
    });

    test('keeps 待同步 for a diary skipped because it is open', () async {
      final backend = FakeRemoteBackend();
      final store = FakeDiaryStore([buildDiary(id: 'a', modifiedMs: 100)]);
      env.container.read(syncDirtyDiaryIdsProvider.notifier).markDirty('a');
      env.container
          .read(openDiaryRegistryProvider)
          .setEditing('a', editing: true);
      addTearDown(() {
        env.container.read(syncDirtyDiaryIdsProvider.notifier).clearDirty('a');
        env.container
            .read(openDiaryRegistryProvider)
            .setEditing('a', editing: false);
      });

      await engineOn(backend, diaries: store).push();

      expect(
        env.container.read(syncDirtyDiaryIdsProvider).contains('a'),
        isTrue,
      );
    });
  });

  group('push — last-writer-wins (millisecond int)', () {
    test('skips re-upload when local is not newer than remote', () async {
      final backend = FakeRemoteBackend();
      final store = FakeDiaryStore([buildDiary(id: 'a', modifiedMs: 1000)]);
      await engineOn(backend, diaries: store).push();
      final firstWrites = backend.opCount(
        'write',
        SyncKeys.diaryObjectPath('a'),
      );

      final report = await engineOn(backend, diaries: store).push();
      expect(report.diaryCount, 0);
      expect(
        backend.opCount('write', SyncKeys.diaryObjectPath('a')),
        firstWrites,
      );
    });

    test('re-uploads when local is strictly newer', () async {
      final backend = FakeRemoteBackend();
      await engineOn(
        backend,
        diaries: FakeDiaryStore([buildDiary(id: 'a', modifiedMs: 1000)]),
      ).push();

      final report = await engineOn(
        backend,
        diaries: FakeDiaryStore([buildDiary(id: 'a', modifiedMs: 2000)]),
      ).push();
      expect(report.diaryCount, 1);
      expect(
        backend.manifest()!.entries['d:a']!.timeMs,
        atMs(2000).millisecondsSinceEpoch,
      );
    });

    test('skips when remote is newer than local', () async {
      final backend = FakeRemoteBackend();
      await engineOn(
        backend,
        diaries: FakeDiaryStore([buildDiary(id: 'a', modifiedMs: 2000)]),
      ).push();
      final writes = backend.opCount('write', SyncKeys.diaryObjectPath('a'));

      final report = await engineOn(
        backend,
        diaries: FakeDiaryStore([buildDiary(id: 'a', modifiedMs: 1000)]),
      ).push();
      expect(report.diaryCount, 0);
      expect(backend.opCount('write', SyncKeys.diaryObjectPath('a')), writes);
      expect(
        backend.manifest()!.entries['d:a']!.timeMs,
        atMs(2000).millisecondsSinceEpoch,
      );
    });
  });

  group('push — 0 字节 manifest', () {
    test('0 字节 manifest 中止 push，不当作空远端重建', () async {
      final backend = FakeRemoteBackend();
      backend.objects[SyncKeys.manifestPath] = Uint8List(0);
      final store = FakeDiaryStore([buildDiary(id: 'a', modifiedMs: 100)]);

      await expectLater(
        engineOn(backend, diaries: store).push(),
        throwsA(isA<SyncException>()),
      );
      expect(backend.objects[SyncKeys.manifestPath], isEmpty);
      expect(backend.hasObject(SyncKeys.diaryObjectPath('a')), isFalse);
    });

    test('0 字节 manifest 同样中止 pull', () async {
      final backend = FakeRemoteBackend();
      backend.objects[SyncKeys.manifestPath] = Uint8List(0);
      await expectLater(
        engineOn(backend).pull(),
        throwsA(isA<SyncException>()),
      );
    });
  });

  test('本机开着加密、云端被别处解成明文：同步暂停，不碰云端', () async {
    final backend = FakeRemoteBackend();
    await seedRemote(backend, diaries: [buildDiary(id: 'a', modifiedMs: 100)]);
    final before = Map.of(backend.objects);
    await SyncKeyManager.storeDek(SyncKeyManager.generateDek());
    final store = FakeDiaryStore([buildDiary(id: 'b', modifiedMs: 200)]);

    await expectLater(
      engineOn(
        backend,
        diaries: store,
        cipherProvider: SyncCipher.current,
      ).sync(),
      throwsA(isA<SyncKeyConflictException>()),
    );
    expect(backend.objects, before);
  });

  group('push — media', () {
    test(
      'uploads media BEFORE the diary JSON and records confirmed refs',
      () async {
        final backend = FakeRemoteBackend();
        final media = FakeMediaFiles()..put('image', 'img-1.jpg');
        final store = FakeDiaryStore([
          buildDiary(id: 'a', modifiedMs: 100, images: ['img-1.jpg']),
        ]);

        await engineOn(backend, diaries: store, media: media).push();

        final mediaWrite = backend.ops.indexOf('write media/image/img-1.jpg');
        final jsonWrite = backend.ops.indexOf(
          'write ${SyncKeys.diaryObjectPath('a')}',
        );
        expect(mediaWrite, greaterThanOrEqualTo(0));
        expect(
          jsonWrite,
          greaterThan(mediaWrite),
          reason: '媒体必须先于 diary JSON 上传',
        );
        expect(backend.manifest()!.entries['d:a']!.media, ['image/img-1.jpg']);
      },
    );

    test('丢弃远端后强制重传：同名旧密文媒体被覆盖，不再被 stat 兜底确认进 manifest', () async {
      final backend = FakeRemoteBackend();
      backend.objects['media/image/img-1.jpg'] = Uint8List.fromList(
        utf8.encode('OLD-DEK-CIPHERTEXT'),
      );
      final media = FakeMediaFiles()..put('image', 'img-1.jpg');
      final store = FakeDiaryStore([
        buildDiary(id: 'a', modifiedMs: 100, images: ['img-1.jpg']),
      ]);

      backend.objects[SyncKeys.manifestPath] = jsonBytes(
        SyncManifest.empty().toJson(),
      );
      SyncKeyManager.markForceMediaReupload('webdav');
      await engineOn(backend, diaries: store, media: media).push();

      expect(
        backend.objects['media/image/img-1.jpg'],
        isNot(equals(Uint8List.fromList(utf8.encode('OLD-DEK-CIPHERTEXT')))),
        reason: '必须用本机内容覆盖，而不是跳过上传',
      );
      expect(backend.manifest()!.entries['d:a']!.media, ['image/img-1.jpg']);
      expect(
        SyncKeyManager.hasForceMediaReupload('webdav'),
        isFalse,
        reason: '整轮无失败无中断 → 标记清除',
      );
    });

    test(
      'encrypted push replaces unreferenced media without trusting stat',
      () async {
        final dek = SyncKeyManager.generateDek();
        final file = await installTestKey(dek);
        final cipher = SyncCipher.withKey(dek);
        final backend = FakeRemoteBackend();
        final stale = Uint8List.fromList(utf8.encode('OLD-DEK-CIPHERTEXT'));
        backend.objects[SyncKeys.keysPath] = file.toBytes();
        backend.objects[SyncKeys.manifestPath] = await cipher.encode(
          SyncKeys.manifestPath,
          SyncManifest.empty().toJson(),
        );
        backend.objects['media/image/img-1.jpg'] = stale;
        final media = FakeMediaFiles()..put('image', 'img-1.jpg');
        final store = FakeDiaryStore([
          buildDiary(id: 'a', modifiedMs: 100, images: ['img-1.jpg']),
        ]);

        await engineOn(
          backend,
          diaries: store,
          media: media,
          cipherProvider: () async => cipher,
        ).push();
        expect(backend.opCount('stat', 'media/image/img-1.jpg'), 0);
        expect(
          SyncCipher.isV2(backend.objects['media/image/img-1.jpg']!),
          isTrue,
        );
      },
    );

    test(
      'locally-missing media is skipped, not claimed in manifest, no failure',
      () async {
        final backend = FakeRemoteBackend();
        final store = FakeDiaryStore([
          buildDiary(id: 'a', modifiedMs: 100, images: ['gone.jpg']),
        ]);

        final report = await engineOn(backend, diaries: store).push();
        expect(report.failed, 0);
        expect(backend.hasObject(SyncKeys.diaryObjectPath('a')), isTrue);
        expect(backend.manifest()!.entries['d:a']!.media, isEmpty);
        expect(backend.hasObject('media/image/gone.jpg'), isFalse);
      },
    );

    test(
      'a real media upload failure aborts the diary JSON write (no broken ref)',
      () async {
        final backend = FakeRemoteBackend();
        final media = FakeMediaFiles()..put('image', 'img-1.jpg');
        backend.beforeOp = (op, key) {
          if (op == 'write' && key == 'media/image/img-1.jpg') {
            throw const SyncException('boom');
          }
        };
        final store = FakeDiaryStore([
          buildDiary(id: 'a', modifiedMs: 100, images: ['img-1.jpg']),
        ]);

        final report = await engineOn(
          backend,
          diaries: store,
          media: media,
        ).push();
        expect(report.failed, 1);
        expect(backend.hasObject(SyncKeys.diaryObjectPath('a')), isFalse);
        expect(
          backend.manifest()?.entries.containsKey('d:a') ?? false,
          isFalse,
        );
        expect(MoodiaryKVs.lastSyncTime.get(), 0);
      },
    );

    test(
      'deferred stale-media delete spares media re-referenced by another diary',
      () async {
        final backend = FakeRemoteBackend();
        final media = FakeMediaFiles()..put('image', 'R.jpg');
        await seedRemote(
          backend,
          diaries: [
            buildDiary(id: 'a', modifiedMs: 100, images: ['R.jpg']),
          ],
          media: media,
        );
        expect(backend.hasObject('media/image/R.jpg'), isTrue);

        final local = FakeDiaryStore([
          buildDiary(id: 'a', modifiedMs: 200, images: []),
          buildDiary(id: 'b', modifiedMs: 150, images: ['R.jpg']),
        ]);
        await engineOn(
          backend,
          diaries: local,
          media: media,
          concurrency: 1,
        ).push();

        expect(
          backend.hasObject('media/image/R.jpg'),
          isTrue,
          reason: 'R 仍被 B 引用,推迟删除应跳过它',
        );
        expect(backend.manifest()!.entries['d:b']!.media, ['image/R.jpg']);
        expect(backend.manifest()!.entries['d:a']!.media, isEmpty);
      },
    );

    test('removes remote media no longer referenced after an edit', () async {
      final backend = FakeRemoteBackend();
      final media = FakeMediaFiles()
        ..put('image', 'old.jpg')
        ..put('image', 'new.jpg');
      await engineOn(
        backend,
        diaries: FakeDiaryStore([
          buildDiary(id: 'a', modifiedMs: 100, images: ['old.jpg']),
        ]),
        media: media,
      ).push();
      expect(backend.hasObject('media/image/old.jpg'), isTrue);

      await engineOn(
        backend,
        diaries: FakeDiaryStore([
          buildDiary(id: 'a', modifiedMs: 200, images: ['new.jpg']),
        ]),
        media: media,
      ).push();

      expect(backend.hasObject('media/image/new.jpg'), isTrue);
      expect(
        backend.hasObject('media/image/old.jpg'),
        isFalse,
        reason: '不再被引用的旧媒体应从远端删除',
      );
      expect(backend.manifest()!.entries['d:a']!.media, ['image/new.jpg']);
    });
  });

  group('push — partial failure', () {
    test(
      'one failed diary does not block others and does not advance sync time',
      () async {
        final backend = FakeRemoteBackend();
        backend.beforeOp = (op, key) {
          if (op == 'write' && key == SyncKeys.diaryObjectPath('bad')) {
            throw const SyncException('boom');
          }
        };
        final store = FakeDiaryStore([
          buildDiary(id: 'ok', modifiedMs: 100),
          buildDiary(id: 'bad', modifiedMs: 200),
        ]);

        final report = await engineOn(backend, diaries: store).push();
        expect(report.failed, 1);
        expect(report.diaryCount, 1);
        expect(backend.hasObject(SyncKeys.diaryObjectPath('ok')), isTrue);
        expect(backend.hasObject(SyncKeys.diaryObjectPath('bad')), isFalse);
        expect(backend.manifest()!.entries.containsKey('d:bad'), isFalse);
        expect(MoodiaryKVs.lastSyncTime.get(), 0);
      },
    );
  });

  group('pull — first sync', () {
    test(
      'downloads remote diaries, categories and media into empty local',
      () async {
        final backend = FakeRemoteBackend();
        final remoteMedia = FakeMediaFiles()..put('image', 'p.jpg');
        await seedRemote(
          backend,
          diaries: [
            buildDiary(id: 'a', modifiedMs: 100, images: ['p.jpg']),
          ],
          cats: [buildCategory(id: 'c1', modifiedMs: 50)],
          media: remoteMedia,
        );

        final localDiaries = FakeDiaryStore();
        final localCats = FakeCategoryStore();
        final localMedia = FakeMediaFiles();
        final report = await engineOn(
          backend,
          diaries: localDiaries,
          categories: localCats,
          media: localMedia,
        ).pull();

        expect(report.diaryCount, 1);
        expect(report.categoryCount, 1);
        expect(localDiaries.diaries.containsKey('a'), isTrue);
        expect(localCats.categories.containsKey('c1'), isTrue);
        expect(await localMedia.exists('image', 'p.jpg'), isTrue);
      },
    );

    test('empty remote initializes without changing local data', () async {
      final backend = FakeRemoteBackend();
      final local = FakeDiaryStore([buildDiary(id: 'x', modifiedMs: 1)]);
      final report = await engineOn(backend, diaries: local).pull();
      expect(report.diaryCount, 0);
      expect(report.warning, isNull);
      expect(backend.manifest()!.entries, isEmpty);
      expect(local.diaries.containsKey('x'), isTrue);
    });
  });

  group('pull — last-writer-wins', () {
    test(
      'does not overwrite a newer local edit with an older remote',
      () async {
        final backend = FakeRemoteBackend();
        await seedRemote(
          backend,
          diaries: [buildDiary(id: 'a', modifiedMs: 1000, text: 'remote')],
        );

        final local = FakeDiaryStore([
          buildDiary(id: 'a', modifiedMs: 2000, text: 'local-newer'),
        ]);
        final report = await engineOn(backend, diaries: local).pull();
        expect(report.diaryCount, 0);
        expect(local.diaries['a']!.contentText, 'local-newer');
      },
    );

    test('downloads when remote is newer than local', () async {
      final backend = FakeRemoteBackend();
      await seedRemote(
        backend,
        diaries: [buildDiary(id: 'a', modifiedMs: 2000, text: 'remote-newer')],
      );

      final local = FakeDiaryStore([
        buildDiary(id: 'a', modifiedMs: 1000, text: 'local'),
      ]);
      final report = await engineOn(backend, diaries: local).pull();
      expect(report.diaryCount, 1);
      expect(local.diaries['a']!.contentText, 'remote-newer');
    });

    test(
      'backfills missing media on an otherwise-skipped (equal) entry',
      () async {
        final backend = FakeRemoteBackend();
        final remoteMedia = FakeMediaFiles()..put('image', 'p.jpg');
        await seedRemote(
          backend,
          diaries: [
            buildDiary(id: 'a', modifiedMs: 1000, images: ['p.jpg']),
          ],
          media: remoteMedia,
        );

        final local = FakeDiaryStore([
          buildDiary(id: 'a', modifiedMs: 1000, images: ['p.jpg']),
        ]);
        final localMedia = FakeMediaFiles();
        final report = await engineOn(
          backend,
          diaries: local,
          media: localMedia,
        ).pull();
        expect(report.diaryCount, 0);
        expect(
          await localMedia.exists('image', 'p.jpg'),
          isTrue,
          reason: 'skip 分支也应补拉缺失媒体',
        );
      },
    );
  });

  group('pull — tombstone', () {
    test('soft-deletes a local diary and deletes its media', () async {
      final backend = FakeRemoteBackend();
      backend.objects[SyncKeys.manifestPath] = jsonBytes({
        'version': SyncManifest.currentVersion,
        'updatedAt': 1,
        'entries': {
          'd:a': {'t': atMs(2000).millisecondsSinceEpoch, 'd': true},
        },
      });
      final local = FakeDiaryStore([
        buildDiary(id: 'a', modifiedMs: 1000, images: ['p.jpg']),
      ]);
      final media = FakeMediaFiles()..put('image', 'p.jpg');

      final report = await engineOn(
        backend,
        diaries: local,
        media: media,
      ).pull();
      expect(report.diaryCount, 1);
      expect(
        local.diaries.containsKey('a'),
        isFalse,
        reason: '远端 tombstone → 本地行硬删',
      );
      expect(
        local.tombstones.rows.containsKey('d:a'),
        isTrue,
        reason: '删除事实落墓碑表',
      );
      expect(await media.exists('image', 'p.jpg'), isFalse);
    });

    test(
      'keeps a local edit that is newer than the remote tombstone (fix [2])',
      () async {
        final backend = FakeRemoteBackend();
        backend.objects[SyncKeys.manifestPath] = jsonBytes({
          'version': SyncManifest.currentVersion,
          'updatedAt': 1,
          'entries': {
            'd:a': {'t': atMs(1000).millisecondsSinceEpoch, 'd': true},
          },
        });
        final local = FakeDiaryStore([
          buildDiary(id: 'a', modifiedMs: 2000, text: 'edited-after-delete'),
        ]);

        final report = await engineOn(backend, diaries: local).pull();
        expect(report.diaryCount, 0);
        expect(
          local.diaries['a']!.contentText,
          'edited-after-delete',
          reason: '本地比 tombstone 新 → 保留本地活跃版本',
        );
        expect(local.tombstones.rows, isEmpty);
      },
    );

    test(
      'writes the tombstone record BEFORE deleting media (fix [2] ordering)',
      () async {
        final backend = FakeRemoteBackend();
        backend.objects[SyncKeys.manifestPath] = jsonBytes({
          'version': SyncManifest.currentVersion,
          'updatedAt': 1,
          'entries': {
            'd:a': {'t': atMs(2000).millisecondsSinceEpoch, 'd': true},
          },
        });
        final local = FakeDiaryStore([
          buildDiary(id: 'a', modifiedMs: 1000, images: ['p.jpg']),
        ]);
        final media = FakeMediaFiles()..put('image', 'p.jpg');
        bool? tombstonedAtMediaDelete;
        media.onDelete = (type, name) {
          tombstonedAtMediaDelete =
              !local.diaries.containsKey('a') &&
              local.tombstones.rows.containsKey('d:a');
        };

        await engineOn(backend, diaries: local, media: media).pull();
        expect(tombstonedAtMediaDelete, isTrue);
      },
    );

    test('skips a remote tombstone for a diary open in the editor', () async {
      final backend = FakeRemoteBackend();
      backend.objects[SyncKeys.manifestPath] = jsonBytes({
        'version': SyncManifest.currentVersion,
        'updatedAt': 1,
        'entries': {
          'd:a': {'t': atMs(2000).millisecondsSinceEpoch, 'd': true},
        },
      });
      final local = FakeDiaryStore([buildDiary(id: 'a', modifiedMs: 1000)]);
      env.container.read(openDiaryRegistryProvider).open('a');
      addTearDown(
        () => env.container.read(openDiaryRegistryProvider).close('a'),
      );

      final report = await engineOn(backend, diaries: local).pull();
      expect(report.deferredOpen, 1);
      expect(report.diaryCount, 0);
      expect(
        local.diaries.containsKey('a'),
        isTrue,
        reason: '打开中的日记不应用远端删除（否则编辑器脚下抽行丢稿）',
      );
      expect(local.tombstones.rows, isEmpty);

      env.container.read(openDiaryRegistryProvider).close('a');
      final second = await engineOn(backend, diaries: local).pull();
      expect(second.diaryCount, 1);
      expect(local.diaries.containsKey('a'), isFalse);
      expect(local.tombstones.rows.containsKey('d:a'), isTrue);
    });
  });

  test('an old acknowledgement cannot resurrect, acknowledge or remove a newer deletion', () async {
    final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = TombstoneRepository(db);
    const row = SyncTombstone(
      key: 'd:x',
      timeMs: 1,
      pushedBackends: ['webdav:123'],
    );
    await repo.acknowledge([row]);
    expect(await repo.getAll(), isEmpty);
    final recent = row.copyWith(timeMs: 2, pushedBackends: []);
    await repo.putAll([recent]);
    await repo.acknowledge([row]);
    await repo.acknowledge([row], remove: true);
    expect(await repo.getByKey(row.key), recent);
  });
  test(
    'entering edit while media is blocked defers only the final write',
    () async {
      final store = FakeRemoteBackend();
      final registry = env.container.read(openDiaryRegistryProvider);
      final remote = buildDiary(id: 'x', modifiedMs: 300, files: ['x.txt']);
      await seedRemote(
        store,
        diaries: [remote],
        media: FakeMediaFiles()..put('file', 'x.txt'),
      );
      final local = FakeDiaryStore([buildDiary(id: 'x', modifiedMs: 100)]);
      final waiting = Completer<void>(), release = Completer<void>();
      store.beforeRead = (key) async {
        if (key == 'media/file/x.txt') {
          waiting.complete();
          await release.future;
        }
      };
      final pending = engineOn(store, diaries: local).pull();
      await waiting.future;
      final waitForWrite = registry.beginEditing('x', 1);
      release.complete();
      expect(waitForWrite, isNull);
      expect((await pending).deferredEditing, 1);
      expect(local.diaries['x']!.lastModified, atMs(100));
      registry.setEditing('x', editing: false, token: 1);
    },
  );
  test('an older category copy cannot override the manifest version', () async {
    final store = FakeRemoteBackend();
    await seedRemote(store, cats: [buildCategory(id: 'c', modifiedMs: 300)]);
    store.objects[SyncKeys.categoryObjectPath('c')] = jsonBytes(
      buildCategory(id: 'c', modifiedMs: 100, name: 'old').toJson(),
    );
    final local = FakeCategoryStore([
      buildCategory(id: 'c', modifiedMs: 200, name: 'local'),
    ]);
    final report = await engineOn(store, categories: local).pull();
    expect(report.failed, 1);
    expect(local.categories['c']!.categoryName, 'local');
  });
  test(
    'an empty plaintext image stays missing so a later pull retries',
    () async {
      final store = FakeRemoteBackend();
      await seedRemote(
        store,
        diaries: [
          buildDiary(id: 'x', modifiedMs: 300, images: ['x.jpg']),
        ],
        media: FakeMediaFiles()..put('image', 'x.jpg', [1, 2]),
      );
      store.objects['media/image/x.jpg'] = Uint8List(0);
      final media = FakeMediaFiles();
      final report = await engineOn(store, media: media).pull();
      expect(report.failed, 1);
      expect(await media.exists('image', 'x.jpg'), isFalse);
    },
  );
  for (final scenario in ['optional', 'confirmed', 'empty ciphertext']) {
    test('encrypted media response: $scenario', () async {
      final store = FakeRemoteBackend();
      final dek = List.filled(32, 7);
      final cipher = SyncCipher.withKey(dek);
      final diary = buildDiary(id: 'x', modifiedMs: 300, files: ['x.txt']);
      store.objects[SyncKeys.keysPath] = (await installTestKey(dek)).toBytes();
      store.objects[SyncKeys.manifestPath] = await cipher.encode(
        SyncKeys.manifestPath,
        {
          'version': 5,
          'entries': {
            'd:x': {
              't': atMs(300).millisecondsSinceEpoch,
              if (scenario == 'confirmed') 'm': ['file/x.txt'],
            },
          },
        },
      );
      final path = SyncKeys.diaryObjectPath('x');
      store.objects[path] = await cipher.encode(path, diary.toJson());
      if (scenario == 'empty ciphertext') {
        store.objects['media/file/x.txt'] = Uint8List(0);
      }
      final report = await engineOn(
        store,
        cipherProvider: SyncCipher.current,
      ).pull();
      expect(report.failed, scenario == 'optional' ? 0 : 1);
      expect(store.opCount('read', 'media/file/x.txt'), 1);
    });
  }
  test('an encrypted empty image payload is not installed', () async {
    final store = FakeRemoteBackend();
    final dek = List.filled(32, 7);
    final cipher = SyncCipher.withKey(dek);
    final diary = buildDiary(id: 'x', modifiedMs: 300, images: ['x.jpg']);
    store.objects[SyncKeys.keysPath] = (await installTestKey(dek)).toBytes();
    store.objects[SyncKeys.manifestPath] = await cipher.encode(
      SyncKeys.manifestPath,
      {
        'version': 5,
        'entries': {
          'd:x': {
            't': atMs(300).millisecondsSinceEpoch,
            'm': ['image/x.jpg'],
          },
        },
      },
    );
    final path = SyncKeys.diaryObjectPath('x');
    store.objects[path] = await cipher.encode(path, diary.toJson());
    store.objects['media/image/x.jpg'] = await cipher.encryptBytes(
      'media/image/x.jpg',
      Uint8List(0),
    );
    final media = FakeMediaFiles();
    final report = await engineOn(
      store,
      media: media,
      cipherProvider: SyncCipher.current,
    ).pull();
    expect(report.failed, 1);
    expect(await media.exists('image', 'x.jpg'), isFalse);
  });
  test('lease renewal is not queued behind transfers that hold every slot', () {
    fakeAsync((async) {
      final store = FakeRemoteBackend();
      final release = Completer<void>();
      store.beforeRead = (key) async {
        if (key == SyncKeys.manifestPath) await release.future;
      };
      final start = DateTime.timestamp();
      RemoteLease.confirmationTime = () => start.add(async.elapsed);
      Object? error;
      engineOn(store, concurrency: 1).pull().then<void>(
        (_) {},
        onError: (Object e) {
          error = e;
        },
      );
      async.elapse(const Duration(seconds: 1));
      expect(store.opCount('read', SyncKeys.manifestPath), 1);
      final writes = store.opCount('write', SyncKeys.lockPath);
      final reads = store.opCount('read', SyncKeys.lockPath);
      async.elapse(RemoteLease.ttl);
      expect(store.opCount('read', SyncKeys.lockPath), greaterThan(reads));
      expect(store.opCount('write', SyncKeys.lockPath), greaterThan(writes));
      release.complete();
      async.elapse(const Duration(seconds: 1));
      expect(error, isNull);
    });
  });
  test(
    'editing defers a cloud update and allows a full retry on release',
    () async {
      final store = FakeRemoteBackend();
      final registry = env.container.read(openDiaryRegistryProvider);
      final token = Object();
      await seedRemote(store, diaries: [buildDiary(id: 'x', modifiedMs: 300)]);
      final local = FakeDiaryStore([buildDiary(id: 'x', modifiedMs: 100)]);
      await registry.beginEditing('x', token);
      final before = MoodiaryKVs.lastSyncTime.get();
      final report = await engineOn(store, diaries: local).sync();
      expect(report.deferredEditing, 1);
      expect(registry.deferredPull, isTrue);
      expect(local.diaries['x']!.lastModified, atMs(100));
      expect(MoodiaryKVs.lastSyncTime.get(), before);
      registry.setEditing('x', editing: false, token: token);
      expect((await engineOn(store, diaries: local).sync()).deferred, 0);
      expect(local.diaries['x']!.lastModified, atMs(300));
    },
  );
  test('editing an up-to-date diary permits missing media and ignores older deletions', () async {
    final store = FakeRemoteBackend();
    await installTestKey(List.filled(32, 3));
    final diary = buildDiary(id: 'x', modifiedMs: 300, files: ['empty.txt']);
    final local = FakeDiaryStore([diary]);
    final media = FakeMediaFiles()..put('file', 'empty.txt', []);
    final engine = engineOn(
      store,
      diaries: local,
      media: media,
      cipherProvider: SyncCipher.current,
    );
    await engine.push();
    media.files.clear();
    final registry = env.container.read(openDiaryRegistryProvider)..open('x');
    await registry.beginEditing('x', 1);
    final report = await engine.pull();
    expect(report.deferred, 0);
    expect(report.failed, 0);
    expect(await media.read('file', 'empty.txt'), isEmpty);
    final cipher = await SyncCipher.current();
    store.objects[SyncKeys.manifestPath] = await cipher.encode(
      SyncKeys.manifestPath,
      {
        'version': 5,
        'entries': {
          'd:x': {'t': atMs(100).millisecondsSinceEpoch, 'd': true},
        },
      },
    );
    expect((await engine.pull()).deferred, 0);
    expect(registry.deferredPull, isFalse);
    expect(local.diaries, contains('x'));
    registry.setEditing('x', editing: false, token: 1);
    registry.close('x');
  });
  for (final injection in ['plaintext', 'v1', 'path', 'key', 'rollback']) {
    test('encrypted pull rejects $injection before any media', () async {
      final store = FakeRemoteBackend();
      final dek = List.filled(32, 4);
      await installTestKey(dek);
      final cipher = SyncCipher.withKey(dek);
      final diary = buildDiary(id: 'x', modifiedMs: 300, images: ['x.jpg']);
      final source = FakeDiaryStore([diary]);
      final media = FakeMediaFiles()..put('image', 'x.jpg');
      final path = SyncKeys.diaryObjectPath('x');
      IncrementalSyncEngine engine(FakeDiaryStore diaries) => engineOn(
        store,
        diaries: diaries,
        media: media,
        cipherProvider: SyncCipher.current,
      );
      await engine(source).push();
      final keys = store.objects[SyncKeys.keysPath];
      store.objects[path] = switch (injection) {
        'plaintext' => jsonBytes(diary.toJson()),
        'v1' => Uint8List.fromList([
          ...SyncCipher.magic.codeUnits,
          ...List.filled(64, 1),
        ]),
        'path' => await cipher.encode('diary/y.json', diary.toJson()),
        'key' => await SyncCipher.withKey(
          List.filled(32, 5),
        ).encode(path, diary.toJson()),
        _ => await cipher.encode(
          path,
          diary.copyWith(lastModified: atMs(1)).toJson(),
        ),
      };
      store.ops.clear();
      MoodiaryKVs.lastSyncTime.set(7);
      final local = FakeDiaryStore();
      final report = await engine(local).pull();
      expect(report.rejected, {path});
      expect(report.failed, 1);
      expect(MoodiaryKVs.lastSyncTime.get(), 7);
      expect(local.diaries, isEmpty);
      expect(store.ops, isNot(contains('read media/image/x.jpg')));
      expect(store.objects[SyncKeys.keysPath], keys);
    });
  }
  for (final data in [
    null,
    Uint8List(0),
    Uint8List.fromList([1, 2, 3]),
  ]) {
    test(
      'encrypted media requires an authenticated response (length ${data?.length})',
      () async {
        final store = FakeRemoteBackend();
        await installTestKey(List.filled(32, 1));
        final source = FakeDiaryStore([
          buildDiary(id: 'x', images: ['x.jpg']),
        ]);
        final media = FakeMediaFiles()..put('image', 'x.jpg');
        await engineOn(
          store,
          diaries: source,
          media: media,
          cipherProvider: SyncCipher.current,
        ).push();
        const path = 'media/image/x.jpg';
        if (data == null) {
          store.objects.remove(path);
        } else {
          store.objects[path] = data;
        }
        final fresh = FakeMediaFiles();
        final report = await engineOn(
          store,
          media: fresh,
          cipherProvider: SyncCipher.current,
        ).pull();
        expect(report.failed, 1);
        expect(report.rejected, {path});
        expect(fresh.files, isEmpty);
      },
    );
  }
  group('cancellation', () {
    test(
      'a requested stop skips remaining items and does not advance sync time',
      () async {
        final backend = FakeRemoteBackend();
        final store = FakeDiaryStore([
          buildDiary(id: 'a', modifiedMs: 100),
          buildDiary(id: 'b', modifiedMs: 200),
        ]);
        final token = SyncCancellationToken()..requestStop();

        final report = await engineOn(
          backend,
          diaries: store,
          cancellation: token,
        ).push();
        expect(report.cancelled, isTrue);
        expect(report.diaryCount, 0);
        expect(backend.hasObject(SyncKeys.diaryObjectPath('a')), isFalse);
        expect(MoodiaryKVs.lastSyncTime.get(), 0);
        final next = await engineOn(backend, diaries: store).push();
        expect(next.cancelled, isFalse);
        expect(next.diaryCount, 2);
      },
    );
  });

  group('multi-backend tombstone (never lose a deletion before all backends)', () {
    test('a different WebDAV account needs a fresh ack and unreadable slots block GC', () async {
      final first = destinationId(.webdav, ['https://host', 'alice']);
      final second = destinationId(.webdav, ['https://host', 'bob']);
      final backend = FakeRemoteBackend(backendId: second);
      await seedRemote(
        backend,
        diaries: [buildDiary(id: 'a', modifiedMs: 100)],
      );
      final tombstones = FakeTombstoneStore([
        buildDiaryTombstone('a', modifiedMs: 200, pushed: [first, 'webdav']),
      ]);
      await engineOn(
        backend,
        tombstones: tombstones,
        configured: {second, '!'},
      ).push();
      final manifest = SyncManifest.fromJson(
        jsonDecode(utf8.decode(backend.objects[SyncKeys.manifestPath]!)),
      );
      expect(manifest.entries['d:a']?.deleted, isTrue);
      expect(tombstones.rows['d:a']!.pushedBackends, contains(second));
      await engineOn(
        backend,
        tombstones: tombstones,
        configured: {second},
      ).push();
      expect(tombstones.rows, isEmpty);
    });
    test(
      'hard-deletes only after EVERY configured backend received the tombstone',
      () async {
        await env.configureBackend(.webdav);
        await env.configureBackend(.s3);

        final webdav = FakeRemoteBackend(backendId: 'webdav');
        final s3 = FakeRemoteBackend(backendId: 's3');

        await seedRemote(
          webdav,
          diaries: [buildDiary(id: 'a', modifiedMs: 100)],
        );
        await seedRemote(s3, diaries: [buildDiary(id: 'a', modifiedMs: 100)]);

        final tombstones = FakeTombstoneStore([
          buildDiaryTombstone('a', modifiedMs: 200),
        ]);
        final local = FakeDiaryStore(const [], tombstones);

        await engineOn(webdav, diaries: local).push();
        expect(
          tombstones.rows.containsKey('d:a'),
          isTrue,
          reason: 'tombstone 未覆盖 s3 前不得清除墓碑行',
        );
        expect(tombstones.rows['d:a']!.pushedBackends, contains('webdav'));
        expect(webdav.manifest()!.entries['d:a']!.deleted, isTrue);

        await engineOn(s3, diaries: local).push();
        expect(
          tombstones.rows.containsKey('d:a'),
          isFalse,
          reason: '所有已配置后端都收到 tombstone 后才清除墓碑行',
        );
        expect(s3.manifest()!.entries['d:a']!.deleted, isTrue);
      },
    );
  });

  group(
    'regression — corrupt remote manifest must not rebuild from zero (fix [1])',
    () {
      test('a present-but-non-object manifest aborts push instead of dropping entries', () async {
        final backend = FakeRemoteBackend();
        backend.objects[SyncKeys.manifestPath] = jsonBytes(<dynamic>[]);
        final store = FakeDiaryStore([buildDiary(id: 'local', modifiedMs: 1)]);

        await expectLater(
          engineOn(backend, diaries: store).push(),
          throwsA(isA<SyncException>()),
        );
        expect(backend.opCount('write', SyncKeys.manifestPath), 0);
        expect(backend.objects[SyncKeys.manifestPath], jsonBytes(<dynamic>[]));
      });
    },
  );

  group(
    'regression — stale local deletion must not clobber newer remote (fix [5])',
    () {
      test('tombstone push skips when the remote entry is newer', () async {
        final backend = FakeRemoteBackend();
        await seedRemote(
          backend,
          diaries: [
            buildDiary(id: 'a', modifiedMs: 2000, text: 'newer-remote'),
          ],
        );
        expect(backend.hasObject(SyncKeys.diaryObjectPath('a')), isTrue);

        final tombstones = FakeTombstoneStore([
          buildDiaryTombstone('a', modifiedMs: 1000),
        ]);
        final report = await engineOn(backend, tombstones: tombstones).push();

        expect(report.diaryCount, 0);
        expect(backend.hasObject(SyncKeys.diaryObjectPath('a')), isTrue);
        expect(backend.manifest()!.entries['d:a']!.deleted, isFalse);
        expect(
          backend.manifest()!.entries['d:a']!.timeMs,
          atMs(2000).millisecondsSinceEpoch,
        );
        expect(tombstones.rows.containsKey('d:a'), isTrue);
        expect(tombstones.rows['d:a']!.pushedBackends, isEmpty);
      });
    },
  );

  group('regression — concurrent manifest clobber aborts cleanly (lease CAS)', () {
    Uint8List foreignManifest() => jsonBytes({
      'version': SyncManifest.currentVersion,
      'updatedAt': 1,
      'w': 'another-device',
      'entries': {
        'd:a': {'t': atMs(100).millisecondsSinceEpoch},
      },
    });

    test(
      'write-then-readback token mismatch → throw, no remote/local destruction',
      () async {
        final backend = FakeRemoteBackend();
        final media = FakeMediaFiles()..put('image', 'p.jpg');
        await seedRemote(
          backend,
          diaries: [
            buildDiary(id: 'a', modifiedMs: 100, images: ['p.jpg']),
          ],
          media: media,
        );

        final tombstones = FakeTombstoneStore([
          buildDiaryTombstone('a', modifiedMs: 200),
        ]);

        var wroteManifest = false;
        backend.beforeOp = (op, key) {
          if (op == 'write' && key == SyncKeys.manifestPath) {
            wroteManifest = true;
          } else if (op == 'read' &&
              key == SyncKeys.manifestPath &&
              wroteManifest) {
            backend.objects[SyncKeys.manifestPath] = foreignManifest();
          }
        };

        final syncTimeBefore = MoodiaryKVs.lastSyncTime.get();
        await expectLater(
          engineOn(backend, tombstones: tombstones, media: media).push(),
          throwsA(isA<SyncException>()),
        );

        expect(
          backend.hasObject(SyncKeys.diaryObjectPath('a')),
          isTrue,
          reason: '回读校验失败 → 推迟的远端删除不得执行',
        );
        expect(backend.hasObject('media/image/p.jpg'), isTrue);
        expect(
          tombstones.rows.containsKey('d:a'),
          isTrue,
          reason: '回读校验失败 → 不得清除墓碑行',
        );
        expect(
          tombstones.rows['d:a']!.pushedBackends,
          isEmpty,
          reason: '回读校验失败 → 推送记录不得落库',
        );
        expect(MoodiaryKVs.lastSyncTime.get(), syncTimeBefore);
      },
    );

    test('双方都是无 writeToken 的旧 manifest：按字节比对仍拦得住', () async {
      final backend = FakeRemoteBackend();
      Uint8List legacy(String id) => jsonBytes({
        'version': SyncManifest.currentVersion,
        'updatedAt': 1,
        'entries': {
          'd:$id': {'t': atMs(100).millisecondsSinceEpoch},
        },
      });
      backend.objects[SyncKeys.manifestPath] = legacy('a');

      backend.beforeOp = (op, key) {
        if (op == 'write' && key == SyncKeys.diaryObjectPath('b')) {
          backend.objects[SyncKeys.manifestPath] = legacy('c');
        }
      };

      await expectLater(
        engineOn(
          backend,
          diaries: FakeDiaryStore([
            buildDiary(id: 'a', modifiedMs: 100),
            buildDiary(id: 'b', modifiedMs: 300),
          ]),
        ).push(),
        throwsA(
          isA<SyncException>().having(
            (e) => e.kind,
            'kind',
            SyncErrorKind.manifestRace,
          ),
        ),
      );
      expect(backend.manifest()!.entries.keys, [
        'd:c',
      ], reason: '两边 writeToken 都是空串，只有按字节比对才能发现基线已变');
    });

    test('别人先写 → 提交前校验拦住整份覆盖，对方的 manifest 原样保留', () async {
      final backend = FakeRemoteBackend();
      await seedRemote(
        backend,
        diaries: [buildDiary(id: 'a', modifiedMs: 100)],
      );

      backend.beforeOp = (op, key) {
        if (op == 'write' && key == SyncKeys.diaryObjectPath('b')) {
          backend.objects[SyncKeys.manifestPath] = foreignManifest();
        }
      };

      await expectLater(
        engineOn(
          backend,
          diaries: FakeDiaryStore([
            buildDiary(id: 'a', modifiedMs: 100),
            buildDiary(id: 'b', modifiedMs: 300),
          ]),
        ).push(),
        throwsA(
          isA<SyncException>().having(
            (e) => e.kind,
            'kind',
            SyncErrorKind.manifestRace,
          ),
        ),
      );

      expect(
        backend.manifest()!.writeToken,
        'another-device',
        reason: '基线已变，不得用本机快照整份覆盖对方的索引',
      );
      expect(
        backend.manifest()!.entries.containsKey('d:b'),
        isFalse,
        reason: '对方的 manifest 不含本机新条目，说明没有被覆盖',
      );
    });

    test(
      'normal push succeeds when readback token matches (deferred deletes run)',
      () async {
        final backend = FakeRemoteBackend();
        final media = FakeMediaFiles()
          ..put('image', 'old.jpg')
          ..put('image', 'new.jpg');
        await seedRemote(
          backend,
          diaries: [
            buildDiary(id: 'a', modifiedMs: 100, images: ['old.jpg']),
          ],
          media: media,
        );

        final report = await engineOn(
          backend,
          diaries: FakeDiaryStore([
            buildDiary(id: 'a', modifiedMs: 200, images: ['new.jpg']),
          ]),
          media: media,
        ).push();

        expect(report.failed, 0);
        expect(backend.hasObject('media/image/new.jpg'), isTrue);
        expect(
          backend.hasObject('media/image/old.jpg'),
          isFalse,
          reason: '提交校验通过后，推迟的旧媒体删除应执行',
        );
      },
    );
  });

  group('re-audit fixes', () {
    test(
      'category tombstone push skips when the remote category is newer (A)',
      () async {
        final backend = FakeRemoteBackend();
        await seedRemote(
          backend,
          cats: [
            buildCategory(id: 'c1', modifiedMs: 2000, name: 'newer-remote'),
          ],
        );
        expect(backend.hasObject(SyncKeys.categoryObjectPath('c1')), isTrue);

        final tombstones = FakeTombstoneStore([
          buildCategoryTombstone('c1', modifiedMs: 1000),
        ]);
        final report = await engineOn(backend, tombstones: tombstones).push();

        expect(report.categoryCount, 0);
        expect(
          backend.hasObject(SyncKeys.categoryObjectPath('c1')),
          isTrue,
          reason: '远端较新的分类不得被旧删除覆盖/删除',
        );
        expect(backend.manifest()!.entries['c:c1']!.deleted, isFalse);
      },
    );

    test(
      'pull reports a missing newer category and keeps the local row',
      () async {
        final backend = FakeRemoteBackend();
        final local = buildCategory(id: 'c1', modifiedMs: 100, name: 'local');
        final categories = FakeCategoryStore([local]);
        await seedRemote(
          backend,
          cats: [buildCategory(id: local.id, modifiedMs: 200)],
        );
        await backend.deleteObject(SyncKeys.categoryObjectPath(local.id));

        final report = await engineOn(backend, categories: categories).pull();

        expect(report.failed, greaterThan(0));
        expect(categories.categories[local.id], local);
      },
    );

    test(
      'pull counts a category local-write failure (no false success) (B)',
      () async {
        final backend = FakeRemoteBackend();
        await seedRemote(
          backend,
          cats: [buildCategory(id: 'c1', modifiedMs: 1000)],
        );
        MoodiaryKVs.lastSyncTime.set(0);

        final localCats = FakeCategoryStore()..insertSucceeds = false;
        final report = await engineOn(backend, categories: localCats).pull();

        expect(report.failed, greaterThan(0), reason: '本地写失败必须计入 failed');
        expect(localCats.categories.containsKey('c1'), isFalse);
        expect(MoodiaryKVs.lastSyncTime.get(), 0);
      },
    );

    test(
      'corrupt entries field (non-Map) aborts push, no manifest rebuild (C)',
      () async {
        final backend = FakeRemoteBackend();
        backend.objects[SyncKeys.manifestPath] = jsonBytes({
          'version': SyncManifest.currentVersion,
          'updatedAt': 1,
          'entries': 'corrupt-not-a-map',
        });
        final store = FakeDiaryStore([buildDiary(id: 'local', modifiedMs: 1)]);

        await expectLater(
          engineOn(backend, diaries: store).push(),
          throwsA(isA<SyncException>()),
        );
        expect(backend.opCount('write', SyncKeys.manifestPath), 0);
      },
    );

    test(
      'emits a syncEnd even when push throws (auto-sync gate safety) (D)',
      () async {
        final backend = FakeRemoteBackend();
        backend.objects[SyncKeys.manifestPath] = jsonBytes(<dynamic>[]);
        final kinds = <SyncEventKind>[];
        final sub = logger.events.listen((e) => kinds.add(e.kind));

        await expectLater(
          engineOn(
            backend,
            diaries: FakeDiaryStore([buildDiary(id: 'a', modifiedMs: 1)]),
          ).push(),
          throwsA(isA<SyncException>()),
        );
        await Future<void>.delayed(.zero);
        await sub.cancel();

        expect(kinds, contains(SyncEventKind.syncStart));
        expect(
          kinds,
          contains(SyncEventKind.syncEnd),
          reason: '抛错也必须补发 syncEnd，否则 AutoSyncWatcher 卡死',
        );
      },
    );
  });

  group('idle-sync 网络成本', () {
    test('空转 sync 只读一次 manifest（pull 快照复用给 push）', () async {
      final backend = FakeRemoteBackend();
      final store = FakeDiaryStore([buildDiary(id: 'a', modifiedMs: 100)]);
      await engineOn(backend, diaries: store).push();
      backend.ops.clear();

      final report = await engineOn(backend, diaries: store).sync();
      expect(report.failed, 0);
      expect(report.diaryCount, 0);
      expect(
        backend.opCount('read', SyncKeys.manifestPath),
        1,
        reason: '空转 sync 的 push 应复用 pull 的 manifest 快照',
      );
    });

    test('pull 有实际落库时 push 仍重读 manifest（保守基线）', () async {
      final backend = FakeRemoteBackend();
      await seedRemote(
        backend,
        diaries: [buildDiary(id: 'a', modifiedMs: 100)],
      );
      backend.ops.clear();

      final local = FakeDiaryStore();
      await engineOn(backend, diaries: local).sync();
      expect(local.diaries.containsKey('a'), isTrue);
      expect(
        backend.opCount('read', SyncKeys.manifestPath),
        2,
        reason: '有变更的 pull 不复用快照，push 重读',
      );
    });
  });

  group('pull — 对象身份校验', () {
    test('远端 JSON 的 id 与 manifest 键不符 → 计入 failed 且不落库', () async {
      final backend = FakeRemoteBackend();
      backend.objects[SyncKeys.manifestPath] = jsonBytes({
        'version': SyncManifest.currentVersion,
        'updatedAt': 1,
        'entries': {
          'd:a': {'t': atMs(1000).millisecondsSinceEpoch},
        },
      });
      backend.objects[SyncKeys.diaryObjectPath('a')] = jsonBytes(
        buildDiary(id: 'b', modifiedMs: 1000).toJson(),
      );

      final local = FakeDiaryStore();
      final report = await engineOn(backend, diaries: local).pull();
      expect(report.failed, 1, reason: '身份不符按失败计，不推进 lastSyncTime');
      expect(local.diaries, isEmpty, reason: '错位对象不得落库');
    });
  });

  group('事件来源标记（回声推送抑制）', () {
    test('云后端 pull 下载落库带 fromSync=true', () async {
      final backend = FakeRemoteBackend();
      await seedRemote(
        backend,
        diaries: [buildDiary(id: 'a', modifiedMs: 100)],
      );

      final local = FakeDiaryStore();
      await engineOn(backend, diaries: local).pull();
      expect(
        local.writeOrigins['a'],
        isTrue,
        reason: '云 pull 的写入远端已持有，事件应带 fromSync',
      );
    });

    test('云 pull 应用远端墓碑带 fromSync=true', () async {
      final backend = FakeRemoteBackend();
      backend.objects[SyncKeys.manifestPath] = jsonBytes({
        'version': SyncManifest.currentVersion,
        'updatedAt': 1,
        'entries': {
          'd:a': {'t': atMs(2000).millisecondsSinceEpoch, 'd': true},
        },
      });
      final local = FakeDiaryStore([buildDiary(id: 'a', modifiedMs: 1000)]);
      await engineOn(backend, diaries: local).pull();
      expect(local.writeOrigins['a'], isTrue);
    });
  });

  group('legacy m: objects from release 2.8.1', () {
    const audio = 'audio-x.m4a';

    String docOf({required bool v2}) => jsonEncode({
      'type': 'doc',
      if (v2) 'attrs': {'v': 2},
      'content': [
        {
          'type': 'audio',
          'attrs': v2 ? {'src': audio} : {'filename': audio},
        },
      ],
    });

    void seedLegacyRemote(FakeRemoteBackend backend, String content) {
      backend.objects[SyncKeys.manifestPath] = jsonBytes({
        'version': SyncManifest.currentVersion,
        'updatedAt': 1,
        'entries': {
          'd:a': {'t': atMs(1000).millisecondsSinceEpoch},
          SyncKeys.mediaInfo(audio): {'t': atMs(900).millisecondsSinceEpoch},
        },
      });
      backend.objects[SyncKeys.diaryObjectPath('a')] = jsonBytes(
        buildDiary(id: 'a', modifiedMs: 1000, content: content).toJson(),
      );
      backend.objects[SyncKeys.mediaInfoObjectPath(audio)] = jsonBytes({
        'fileName': audio,
        'name': ' Voice memo ',
        'durationMs': 1000,
      });
    }

    test(
      'pulling a 2.8.1 diary adopts the audio name from the m: object',
      () async {
        final backend = FakeRemoteBackend();
        seedLegacyRemote(backend, docOf(v2: false));

        final local = FakeDiaryStore();
        final report = await engineOn(backend, diaries: local).pull();

        expect(report.failed, 0);
        final content = local.diaries['a']!.content;
        expect(TiptapContent.parse(content).mediaNames, {audio: 'Voice memo'});
        expect(TiptapContent.parse(content).plainText, contains('Voice memo'));
        expect(local.diaries['a']!.lastModified, atMs(1000));
      },
    );

    test(
      'a v2 diary keeps its unnamed audio even if an m: object exists',
      () async {
        final backend = FakeRemoteBackend();
        final content = docOf(v2: true);
        seedLegacyRemote(backend, content);

        final local = FakeDiaryStore();
        await engineOn(backend, diaries: local).pull();

        expect(local.diaries['a']!.content, TiptapContent.normalize(content));
        expect(
          TiptapContent.parse(local.diaries['a']!.content).mediaNames,
          isEmpty,
        );
      },
    );

    for (final failure in ['read', 'decode', 'decrypt']) {
      for (final hasLocal in [false, true]) {
        test('$failure failure preserves the local diary and can retry '
            '(hasLocal=$hasLocal)', () async {
          final backend = FakeRemoteBackend();
          seedLegacyRemote(backend, docOf(v2: false));
          final path = SyncKeys.mediaInfoObjectPath(audio);
          final metadata = backend.objects[path]!;
          switch (failure) {
            case 'read':
              backend.beforeOp = (op, key) {
                if (op == 'read' && key == path) {
                  throw const SyncException('temporary metadata read failure');
                }
              };
            case 'decode':
              backend.objects[path] = Uint8List.fromList(utf8.encode('{'));
            case 'decrypt':
              backend.objects[path] = Uint8List.fromList(
                utf8.encode('${SyncCipher.magic}encrypted'),
              );
          }
          final previous = buildDiary(id: 'a', modifiedMs: 500);
          final local = FakeDiaryStore([if (hasLocal) previous]);
          final engine = engineOn(backend, diaries: local);

          final failed = await engine.pull();

          expect(failed.failed, 1);
          expect(failed.diaryCount, 0);
          expect(local.diaries['a'], hasLocal ? previous : isNull);
          expect(local.writeOrigins, isEmpty);
          expect(MoodiaryKVs.lastSyncTime.get(), anyOf(isNull, 0));

          backend.beforeOp = null;
          backend.objects[path] = metadata;
          final retried = await engine.pull();

          expect(retried.failed, 0);
          expect(retried.diaryCount, 1);
          final saved = local.diaries['a']!;
          expect(TiptapContent.parse(saved.content).mediaNames, {
            audio: 'Voice memo',
          });
          expect(saved.lastModified, atMs(1000));
          expect(local.writeOrigins['a'], isTrue);
          expect(MoodiaryKVs.lastSyncTime.get(), greaterThan(0));
        });
      }
    }

    test('a missing m: object does not block an encrypted pull', () async {
      final backend = FakeRemoteBackend();
      final dek = List.filled(32, 7);
      final cipher = SyncCipher.withKey(dek);
      seedLegacyRemote(backend, docOf(v2: false));
      backend.objects.remove(SyncKeys.mediaInfoObjectPath(audio));
      for (final path in [
        SyncKeys.manifestPath,
        SyncKeys.diaryObjectPath('a'),
      ]) {
        final decoded = jsonDecode(
          utf8.decode(backend.objects[path]!),
        ) as Map<String, dynamic>;
        backend.objects[path] = await cipher.encode(path, {
          ...decoded,
          if (path == SyncKeys.manifestPath) 'version': 5,
        });
      }
      backend.objects[SyncKeys.keysPath] = (await installTestKey(dek))
          .toBytes();
      final local = FakeDiaryStore();

      final report = await engineOn(
        backend,
        diaries: local,
        cipherProvider: SyncCipher.current,
      ).pull();

      expect(report.failed, 0);
      expect(local.diaries, contains('a'));
    });

    for (final missing in ['object', 'name', 'blank name']) {
      test(
        'missing legacy $missing still allows the diary to be pulled',
        () async {
          final backend = FakeRemoteBackend();
          seedLegacyRemote(backend, docOf(v2: false));
          final path = SyncKeys.mediaInfoObjectPath(audio);
          if (missing == 'object') {
            backend.objects.remove(path);
          } else {
            backend.objects[path] = jsonBytes({
              'fileName': audio,
              if (missing == 'blank name') 'name': '  ',
            });
          }
          final local = FakeDiaryStore();

          final report = await engineOn(backend, diaries: local).pull();

          expect(report.failed, 0);
          expect(report.diaryCount, 1);
          final saved = local.diaries['a']!;
          expect(TiptapContent.parse(saved.content).mediaNames, isEmpty);
          expect(saved.lastModified, atMs(1000));
        },
      );
    }

    test(
      'push keeps existing m: manifest entries and objects untouched',
      () async {
        final backend = FakeRemoteBackend();
        seedLegacyRemote(backend, docOf(v2: true));
        final objectBefore =
            backend.objects[SyncKeys.mediaInfoObjectPath(audio)];

        final local = FakeDiaryStore([buildDiary(id: 'b', modifiedMs: 2000)]);
        final report = await engineOn(backend, diaries: local).push();

        expect(report.diaryCount, 1);
        final entry = backend.manifest()!.entries[SyncKeys.mediaInfo(audio)];
        expect(entry, isNotNull);
        expect(entry!.deleted, isFalse);
        expect(entry.timeMs, atMs(900).millisecondsSinceEpoch);
        expect(
          backend.objects[SyncKeys.mediaInfoObjectPath(audio)],
          objectBefore,
        );
      },
    );
  });
}
