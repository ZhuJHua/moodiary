import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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
    PlatformService.get().applicationCachePath = cacheRoot.path;
  });

  tearDownAll(() => cacheRoot.deleteSync(recursive: true));

  setUp(() async {
    env = await setUpSyncEnv();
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
