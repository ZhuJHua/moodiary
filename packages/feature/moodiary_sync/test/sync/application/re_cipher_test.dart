import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fast_crypto/fast_crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_sync/src/application/re_cipher.dart';
import 'package:moodiary_sync/src/application/sync_operation_guard.dart';
import 'package:moodiary_sync/src/data/cloud_state.dart';
import 'package:moodiary_sync/src/data/codec.dart';
import 'package:moodiary_sync/src/data/model/manifest.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_key_manager.dart';
import 'package:moodiary_sync/src/data/sync_logger.dart';
import 'package:moodiary_sync/src/data/sync_stores.dart';

import '../sync_test_harness.dart';

void main() {
  final dek = List.filled(32, 1);
  final encrypted = SyncCipher.withKey(dek);
  late SyncTestEnv env;
  late SyncOperation operation;
  late SyncLogger logger;
  late Directory cacheRoot;

  setUpAll(() {
    cacheRoot = Directory.systemTemp.createTempSync('re-cipher-cache');
    PlatformService.get()
      ..applicationCachePath = cacheRoot.path
      ..applicationSupportPath = cacheRoot.path;
  });

  tearDownAll(() => cacheRoot.deleteSync(recursive: true));

  setUp(() async {
    env = await setUpSyncEnv(activeBackend: FakeRemoteBackend());
    await installTestKey(dek);
    logger = env.logger;
    operation = env.guard.tryAcquire()!;
    addTearDown(operation.release);
  });
  tearDown(tearDownSyncEnv);

  Uint8List jsonBytes(Object v) => .fromList(utf8.encode(jsonEncode(v)));

  Uint8List manifestBytes(String writeToken) => jsonBytes({
    'version': SyncManifest.currentVersion,
    'updatedAt': 1,
    'w': writeToken,
    'entries': {
      'd:a': {'t': 100},
    },
  });

  group('resuming a sealed conversion', () {
    const diaryPath = 'diary/a.json';
    const mediaPath = 'media/image/photo.jpg';
    final photo = Uint8List.fromList([1, 2, 3, 4]);
    final diary = buildDiary(id: 'a', text: 'entry', images: ['photo.jpg']);
    late FakeRemoteBackend backend;
    late DiskSyncMediaFiles files;

    setUp(() {
      final root = cacheRoot.createTempSync('media-');
      addTearDown(() => root.deleteSync(recursive: true));
      files = DiskSyncMediaFiles(baseDir: root.path);
      backend = FakeRemoteBackend();
    });

    Future<void> seed({
      bool disable = false,
      bool confirmed = true,
      Map<String, Object?> extra = const {},
    }) async {
      final state = {'kind': disable ? 'disable' : 'upgrade', 'opId': 'op'};
      final sealed = await encrypted.encode(CloudStateClassifier.statePath, {
        ...state,
        'inner': {
          'd:a': {
            't': diary.lastModified.millisecondsSinceEpoch,
            if (confirmed) 'm': ['image/photo.jpg'],
          },
          ...extra,
        },
      });
      backend.objects[SyncKeys.keysPath] = SyncKeyManager.cachedKeyfile()!
          .toBytes();
      backend.objects[SyncKeys.manifestPath] = jsonBytes({
        'version': 5,
        'state': state,
        'sealed': base64Encode(sealed),
      });
      backend.objects[diaryPath] =
          await (disable ? SyncCipher.plaintext : encrypted).encode(
            diaryPath,
            diary.toJson(),
          );
    }

    Future<ReCipherReport> resume({bool disable = false}) async {
      final report = await CloudConversion(backend, logger, mediaFiles: files)
          .run(
            operation,
            from: disable ? encrypted : SyncCipher.plaintext,
            to: disable ? SyncCipher.plaintext : encrypted,
          );
      return report!;
    }

    void expectRecovery(String path) {
      expect(
        logger.recent
            .where(
              (event) =>
                  event.kind == .reCipher &&
                  event.level == .warn &&
                  event.payload?['recovered'] == true,
            )
            .map((event) => event.payload?['path']),
        [path],
      );
    }

    for (final byFile in [true, false]) {
      test(
        'repairs truncated V2 media and commits the manifest (file=$byFile)',
        () async {
          backend = FakeRemoteBackend(supportsFileObjects: byFile);
          await seed();
          await files.write('image', 'photo.jpg', photo);
          final full = await encrypted.encryptBytes(mediaPath, photo);
          backend.objects[mediaPath] = full.sublist(
            0,
            byFile ? 60 : full.length - 1,
          );
          final report = await resume();
          expect(report.failed, 0);
          expect(report.mediaCount, 1);
          expect(
            await encrypted.decryptBytes(
              mediaPath,
              backend.objects[mediaPath]!,
            ),
            photo,
          );
          expectRecovery(mediaPath);
          final cloud = await CloudStateClassifier.read(backend);
          expect(cloud.kind, CloudKind.encrypted);
          expect(cloud.manifest!.writeToken, startsWith('recipher:'));
          expect(await files.read('image', 'photo.jpg'), photo);
        },
      );

      test('disable repairs shorter plaintext media (file=$byFile)', () async {
        backend = FakeRemoteBackend(supportsFileObjects: byFile);
        await seed(disable: true);
        await files.write('image', 'photo.jpg', photo);
        backend.objects[mediaPath] = photo.sublist(0, 1);
        final report = await resume(disable: true);
        expect(report.failed, 0);
        expect(report.mediaCount, 1);
        expect(backend.objects[mediaPath], photo);
        expectRecovery(mediaPath);
        expect(
          (await CloudStateClassifier.read(backend)).kind,
          CloudKind.plain,
        );
      });
    }

    for (final byFile in [true, false]) {
      test(
        'rebuilds interrupted, truncated and missing media from the local copy (file=$byFile)',
        () async {
          for (final remote in <Uint8List?>[
            Uint8List(0),
            utf8.encode('MD-EN'),
            photo.sublist(0, 2),
            null,
          ]) {
            backend = FakeRemoteBackend(supportsFileObjects: byFile);
            await seed();
            await files.write('image', 'photo.jpg', photo);
            if (remote != null) backend.objects[mediaPath] = remote;
            final report = await resume();
            expect(report.failed, 0, reason: '$remote');
            expect(
              await encrypted.decryptBytes(
                mediaPath,
                backend.objects[mediaPath]!,
              ),
              photo,
            );
          }
        },
      );
    }

    test('an empty media object without a local file stays pending', () async {
      await seed();
      backend.objects[mediaPath] = Uint8List(0);
      expect((await resume()).failed, 1);
      expect(backend.objects[mediaPath], isEmpty);
    });

    test(
      'a missing legacy media-info sidecar does not block the upgrade',
      () async {
        await seed(
          extra: {
            'm:voice.m4a': {'t': 0},
          },
        );
        await files.write('image', 'photo.jpg', photo);
        backend.objects[mediaPath] = await encrypted.encryptBytes(
          mediaPath,
          photo,
        );
        final report = await resume();
        expect(report.failed, 0);
        expect(
          (await CloudStateClassifier.read(backend)).kind,
          CloudKind.encrypted,
        );
      },
    );

    test(
      'a damaged V2 frame without a local file keeps the conversion pending',
      () async {
        await seed();
        backend.objects[mediaPath] = utf8.encode(SyncCipher.magicV2);
        expect((await resume()).failed, 1);
        expect(backend.opCount('write', mediaPath), 0);
        expect(
          (await CloudStateClassifier.read(backend)).kind,
          CloudKind.upgrade,
        );
      },
    );

    test('a foreign key prevents recovery of both diary and media', () async {
      await seed();
      await files.write('image', 'photo.jpg', photo);
      final foreign = SyncCipher.withKey(List.filled(32, 2));
      backend.objects[diaryPath] = await foreign.encode(
        diaryPath,
        diary.toJson(),
      );
      backend.objects[mediaPath] = await foreign.encryptBytes(mediaPath, photo);
      expect((await resume()).failed, 2);
      expect(backend.opCount('write', diaryPath), 0);
      expect(backend.opCount('write', mediaPath), 0);
      expect(
        (await CloudStateClassifier.read(backend)).kind,
        CloudKind.upgrade,
      );
    });

    test('read and decoder I/O failures never trigger uploads', () async {
      await seed();
      await files.write('image', 'photo.jpg', photo);
      backend.objects[mediaPath] = await encrypted.encryptBytes(
        mediaPath,
        photo,
      );
      backend.beforeOp = (op, key) {
        if (op == 'read' && key == diaryPath) {
          throw const SyncException('offline');
        }
      };
      SyncCipher.openFile = (_, _, _, _) async =>
          throw const CryptoError(kind: .io, message: 'disk');
      expect((await resume()).failed, 2);
      expect(backend.opCount('write', diaryPath), 0);
      expect(backend.opCount('write', mediaPath), 0);
    });
  });

  test('empty enable needs no cleanup warning', () async {
    final backend = FakeRemoteBackend();
    final report = await CloudConversion(
      backend,
      logger,
    ).run(operation, from: SyncCipher.plaintext, to: encrypted);
    expect(report!.cleanupIncomplete, isFalse);
    expect(report.failed, 0);
  });

  test('listing after a missing optional download cannot turn a reference into an orphan', () async {
    final backend = FakeRemoteBackend();
    const path = 'media/image/photo.jpg';
    backend.objects[SyncKeys.manifestPath] = manifestBytes('a');
    backend.objects[SyncKeys.diaryObjectPath('a')] = jsonBytes({
      'id': 'a',
      'imageName': ['photo.jpg'],
    });
    backend.beforeOp = (op, key) {
      if (op == 'list') backend.objects[path] = Uint8List.fromList([7]);
    };
    final report = await CloudConversion(
      backend,
      logger,
    ).run(operation, from: SyncCipher.plaintext, to: encrypted);
    expect(report!.failed, 0);
    expect(report.cleanupIncomplete, isTrue);
    expect(backend.opCount('read', path), 1);
    expect(backend.opCount('delete', path), 0);
    expect(backend.objects[path], [7]);
  });

  test('conversion skips ambiguous references even when confirmed', () async {
    final backend = FakeRemoteBackend();
    const names = ['a#old', 'a?old', 'a%20b', r'a\b'];
    backend.objects[SyncKeys.manifestPath] = jsonBytes({
      'version': 4,
      'entries': {
        'd:a': {
          't': 1,
          'm': [for (final name in names) 'image/$name'],
        },
      },
    });
    backend.objects[SyncKeys.diaryObjectPath('a')] = jsonBytes({
      'id': 'a',
      'imageName': names,
    });
    for (final name in names) {
      backend.objects['media/image/$name'] = Uint8List(1);
    }
    final report = await CloudConversion(
      backend,
      logger,
    ).run(operation, from: SyncCipher.plaintext, to: encrypted);
    expect(report!.cleanupIncomplete, isTrue);
    expect(report.failed, 0);
    for (final name in names) {
      expect(
        backend.ops.where((op) => op.endsWith('media/image/$name')),
        isEmpty,
      );
    }
  });

  for (final confirmed in [true, false]) {
    test(
      'missing media only fails when listed in the manifest (confirmed=$confirmed)',
      () async {
        final backend = FakeRemoteBackend();
        backend.objects[SyncKeys.manifestPath] = jsonBytes({
          'version': 4,
          'entries': {
            'd:a': {
              't': 1,
              if (confirmed) 'm': ['image/photo.jpg'],
            },
          },
        });
        backend.objects[SyncKeys.diaryObjectPath('a')] = jsonBytes({
          'id': 'a',
          'imageName': ['photo.jpg'],
          'videoName': ['video-clip.mp4'],
        });
        for (final name in ['a%20b', 'a?b', 'a#b', 'orphan']) {
          backend.objects['media/image/$name'] = Uint8List(1);
        }
        final report = await CloudConversion(
          backend,
          logger,
        ).run(operation, from: SyncCipher.plaintext, to: encrypted);
        expect(report!.failed, confirmed ? 1 : 0);
        expect(backend.opCount('read', 'media/video/'), 2);
        expect(backend.objects.containsKey('media/image/orphan'), confirmed);
        for (final name in ['a%20b', 'a?b', 'a#b']) {
          expect(backend.objects, contains('media/image/$name'));
        }
      },
    );
  }
  test(
    're-cipher converts tag objects both ways and reports missing objects',
    () async {
      final backend = FakeRemoteBackend();
      backend.objects[SyncKeys.keysPath] = SyncKeyManager.cachedKeyfile()!
          .toBytes();
      backend.objects[SyncKeys.manifestPath] = jsonBytes({
        'version': 4,
        'entries': {
          't:a': {'t': 1},
          't:missing': {'t': 2},
        },
      });
      final path = SyncKeys.tagObjectPath('a');
      final data = {'id': 'a', 'deleted': true};
      backend.objects[path] = jsonBytes(data);

      final converter = CloudConversion(backend, logger);
      final forward = await converter.run(
        operation,
        from: SyncCipher.plaintext,
        to: encrypted,
      );
      expect(forward!.tagCount, 1);
      expect(forward.failed, 1);
      expect(SyncCipher.isCipherText(backend.objects[path]!), isTrue);
      expect((await CloudStateClassifier.read(backend)).kind, CloudKind.enable);
      backend.objects[SyncKeys.tagObjectPath('missing')] = jsonBytes({
        'id': 'missing',
      });
      final resumed = await converter.run(
        operation,
        from: SyncCipher.plaintext,
        to: encrypted,
      );
      expect(resumed!.failed, 0);
      final reverse = await converter.run(
        operation,
        from: encrypted,
        to: SyncCipher.plaintext,
      );
      expect(reverse!.tagCount, 2);
      expect(reverse.failed, 0);
      expect(
        await SyncCipher.plaintext.decode(path, backend.objects[path]!),
        data,
      );
    },
  );

  test('别人先写 → 翻转 manifest 前中止，对方的索引原样保留', () async {
    final backend = FakeRemoteBackend();
    backend.objects[SyncKeys.keysPath] = SyncKeyManager.cachedKeyfile()!
        .toBytes();
    backend.objects[SyncKeys.manifestPath] = manifestBytes('mine');
    backend.objects[SyncKeys.diaryObjectPath('a')] = jsonBytes({'id': 'a'});

    backend.beforeOp = (op, key) {
      if (op == 'read' && key == SyncKeys.diaryObjectPath('a')) {
        backend.objects[SyncKeys.manifestPath] = manifestBytes(
          'another-device',
        );
      }
    };

    await expectLater(
      CloudConversion(backend, logger).run(
        operation,
        from: SyncCipher.withKey(List.filled(32, 1)),
        to: SyncCipher.plaintext,
      ),
      throwsA(
        isA<SyncException>().having(
          (e) => e.kind,
          'kind',
          SyncErrorKind.manifestRace,
        ),
      ),
    );
    expect(backend.manifest()!.writeToken, 'another-device');
  });

  test('已转换的日记仍要贡献媒体引用（v1 旧清单没有 per-entry 列表）', () async {
    final backend = FakeRemoteBackend();
    backend.objects[SyncKeys.keysPath] = SyncKeyManager.cachedKeyfile()!
        .toBytes();
    backend.objects[SyncKeys.manifestPath] = manifestBytes('mine');
    backend.objects[SyncKeys.diaryObjectPath('a')] = jsonBytes({
      'id': 'a',
      'imageName': ['p.jpg'],
    });
    backend.objects['media/image/p.jpg'] = Uint8List.fromList([1, 2, 3]);

    await CloudConversion(backend, logger).run(
      operation,
      from: SyncCipher.withKey(List.filled(32, 1)),
      to: SyncCipher.plaintext,
    );

    expect(
      backend.opCount('read', 'media/image/p.jpg'),
      greaterThan(0),
      reason: '跳过重传不等于跳过收集媒体引用',
    );
  });

  test('附件（fileName）与其它媒体一样被收集并转换', () async {
    final backend = FakeRemoteBackend();
    backend.objects[SyncKeys.keysPath] = SyncKeyManager.cachedKeyfile()!
        .toBytes();
    backend.objects[SyncKeys.manifestPath] = manifestBytes('mine');
    backend.objects[SyncKeys.diaryObjectPath('a')] = jsonBytes({
      'id': 'a',
      'fileName': ['file-a.pdf'],
    });
    backend.objects['media/file/file-a.pdf'] = Uint8List.fromList([1, 2, 3]);

    await CloudConversion(backend, logger).run(
      operation,
      from: SyncCipher.withKey(List.filled(32, 1)),
      to: SyncCipher.plaintext,
    );

    expect(backend.opCount('read', 'media/file/file-a.pdf'), greaterThan(0));
  });

  test('已是目标形态的对象不再重传', () async {
    final backend = FakeRemoteBackend();
    backend.objects[SyncKeys.keysPath] = SyncKeyManager.cachedKeyfile()!
        .toBytes();
    backend.objects[SyncKeys.manifestPath] = manifestBytes('mine');
    backend.objects[SyncKeys.diaryObjectPath('a')] = jsonBytes({'id': 'a'});

    await CloudConversion(backend, logger).run(
      operation,
      from: SyncCipher.withKey(List.filled(32, 1)),
      to: SyncCipher.plaintext,
    );

    expect(
      backend.opCount('write', SyncKeys.diaryObjectPath('a')),
      0,
      reason: '远端已是明文，重跑不得再写一遍',
    );
  });
}
