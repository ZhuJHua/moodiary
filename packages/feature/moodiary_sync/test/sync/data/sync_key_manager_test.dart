import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_sync/src/application/remote_wipe.dart';
import 'package:moodiary_sync/src/application/sync_operation_guard.dart';
import 'package:moodiary_sync/src/data/cloud_state.dart';
import 'package:moodiary_sync/src/data/codec.dart';
import 'package:moodiary_sync/src/data/model/manifest.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_key_manager.dart';
import 'package:moodiary_sync/src/data/sync_keyfile.dart';

import '../sync_test_harness.dart';

Future<List<int>> fakeDerive({
  required String salt,
  required String passphrase,
  required int mCostKib,
  required int tCost,
  required int pCost,
}) async {
  final seed = utf8.encode('$salt|$passphrase|$mCostKib|$tCost|$pCost');
  final out = List<int>.filled(32, 7);
  for (var i = 0; i < seed.length; i++) {
    out[i % 32] = (out[i % 32] * 31 + seed[i]) & 0xff;
  }
  return out;
}

int _checksum(List<int> key) => key.fold(0, (a, b) => (a + b) & 0xff);

Future<List<int>> fakeEncrypt({
  required List<int> key,
  required List<int> data,
}) async => [
  _checksum(key),
  ...List.filled(27, 0),
  for (var i = 0; i < data.length; i++) data[i] ^ key[i % key.length],
];

Future<List<int>> fakeDecrypt({
  required List<int> key,
  required List<int> data,
}) async {
  if (data.isEmpty || data.first != _checksum(key)) {
    throw Exception('auth tag mismatch');
  }
  final body = data.sublist(28);
  return [for (var i = 0; i < body.length; i++) body[i] ^ key[i % key.length]];
}

void main() {
  late SyncTestEnv env;
  SyncOperation acquire() {
    final operation = env.guard.tryAcquire()!;
    addTearDown(operation.release);
    return operation;
  }

  setUp(() async {
    env = await setUpSyncEnv();
    SyncKeyManager.deriveKey = fakeDerive;
    SyncKeyManager.aeadEncrypt = fakeEncrypt;
    SyncKeyManager.aeadDecrypt = fakeDecrypt;
  });

  tearDown(tearDownSyncEnv);

  group('claimRemoteKeyfile', () {
    const mine = SyncKeyfile(
      kdfMemoryKiB: 65536,
      kdfIterations: 3,
      kdfParallelism: 4,
      saltB64: 'YmJiYmJiYmJiYmJiYmJiYg==',
      wrappedDekB64: 'YmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJi',
    );
    const theirs = SyncKeyfile(
      kdfMemoryKiB: 65536,
      kdfIterations: 3,
      kdfParallelism: 4,
      saltB64: 'ZGRkZGRkZGRkZGRkZGRkZA==',
      wrappedDekB64: 'ZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRk',
    );

    test('虚拟远端 → 占位成功', () async {
      final backend = FakeRemoteBackend();
      expect(await SyncKeyManager.claimRemoteKeyfile(backend, mine), isTrue);
      expect(
        SyncKeyfile.fromBytes(backend.objects[SyncKeys.keysPath]!).saltB64,
        mine.saltB64,
      );
    });

    test('被别的设备抢先 → 占位失败且不覆盖对方的信封', () async {
      final backend = FakeRemoteBackend();
      backend.beforeOp = (op, key) {
        if (op == 'create' && key == SyncKeys.keysPath) {
          backend.objects[key] = theirs.toBytes();
        }
      };
      expect(await SyncKeyManager.claimRemoteKeyfile(backend, mine), isFalse);
      expect(
        SyncKeyfile.fromBytes(backend.objects[SyncKeys.keysPath]!).saltB64,
        theirs.saltB64,
      );
    });

    test(
      'ignoring conditional PUT cannot replace an existing envelope',
      () async {
        final backend = FakeRemoteBackend()..conditionalPutHonored = false;
        backend.objects[SyncKeys.keysPath] = theirs.toBytes();
        expect(await SyncKeyManager.claimRemoteKeyfile(backend, mine), isFalse);
        expect(backend.objects[SyncKeys.keysPath], theirs.toBytes());
      },
    );
    test('服务端不支持条件写 → 仍不覆盖已有信封', () async {
      final backend = FakeRemoteBackend()..conditionalPutSupported = false;
      backend.objects[SyncKeys.keysPath] = theirs.toBytes();
      expect(await SyncKeyManager.claimRemoteKeyfile(backend, mine), isFalse);
      expect(
        SyncKeyfile.fromBytes(backend.objects[SyncKeys.keysPath]!).saltB64,
        theirs.saltB64,
      );
    });
  });

  group('SyncKeyfile JSON', () {
    const keyfile = SyncKeyfile(
      kdfMemoryKiB: 65536,
      kdfIterations: 3,
      kdfParallelism: 4,
      saltB64: 'Y2NjY2NjY2NjY2NjY2NjYw==',
      wrappedDekB64: 'ZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRk',
    );

    test('toJson → fromJson 往返', () {
      final restored = SyncKeyfile.fromJson(keyfile.toJson());
      expect(restored.saltB64, keyfile.saltB64);
      expect(restored.wrappedDekB64, keyfile.wrappedDekB64);
      expect(restored.kdfMemoryKiB, 65536);
      expect(restored.kdfIterations, 3);
      expect(restored.kdfParallelism, 4);
    });

    test('更高版本拒绝（防静默丢字段）', () {
      final json = keyfile.toJson()..['version'] = 99;
      expect(() => SyncKeyfile.fromJson(json), throwsA(isA<SyncException>()));
    });

    test('KDF 参数超限拒绝（keys.json 是不可信输入，防内存炸弹 DoS）', () {
      final json = keyfile.toJson();
      (json['kdf'] as Map)['mKiB'] = 4 * 1024 * 1024;
      expect(() => SyncKeyfile.fromJson(json), throwsA(isA<SyncException>()));
      (json['kdf'] as Map)['mKiB'] = 65536;
      (json['kdf'] as Map)['t'] = 0;
      expect(() => SyncKeyfile.fromJson(json), throwsA(isA<SyncException>()));
    });

    test('损坏内容拒绝', () {
      expect(
        () => SyncKeyfile.fromBytes(.fromList(utf8.encode('[]'))),
        throwsA(isA<SyncException>()),
      );
      expect(
        () => SyncKeyfile.fromBytes(.fromList(utf8.encode('{"version":1}'))),
        throwsA(isA<SyncException>()),
      );
    });
  });

  group('wrap / unwrap', () {
    test('正确密码往返出同一 DEK；盐随机不重复', () async {
      final dek = SyncKeyManager.generateDek();
      final kf1 = await SyncKeyManager.wrapDek(dek: dek, passphrase: 'p1');
      final kf2 = await SyncKeyManager.wrapDek(dek: dek, passphrase: 'p1');
      expect(kf1.saltB64, isNot(kf2.saltB64), reason: '每次包装都用新随机盐');

      final out = await SyncKeyManager.unwrapDek(
        keyfile: kf1,
        passphrase: 'p1',
      );
      expect(out, dek);
    });

    test('密码错误抛 SyncException（模拟 GCM tag 失败）', () async {
      final dek = SyncKeyManager.generateDek();
      final kf = await SyncKeyManager.wrapDek(dek: dek, passphrase: 'right');
      expect(
        () => SyncKeyManager.unwrapDek(keyfile: kf, passphrase: 'wrong'),
        throwsA(isA<SyncException>()),
      );
    });

    test('解包按 keyfile 所记 KDF 参数派生（参数不同 → KEK 不同）', () async {
      final dek = SyncKeyManager.generateDek();
      final kf = await SyncKeyManager.wrapDek(dek: dek, passphrase: 'p');
      final tampered = SyncKeyfile(
        kdfMemoryKiB: kf.kdfMemoryKiB * 2,
        kdfIterations: kf.kdfIterations,
        kdfParallelism: kf.kdfParallelism,
        saltB64: kf.saltB64,
        wrappedDekB64: kf.wrappedDekB64,
      );
      expect(
        () => SyncKeyManager.unwrapDek(keyfile: tampered, passphrase: 'p'),
        throwsA(isA<SyncException>()),
      );
    });

    test('generateDek 每次不同且 32 字节', () {
      final a = SyncKeyManager.generateDek();
      final b = SyncKeyManager.generateDek();
      expect(a.length, 32);
      expect(a, isNot(b));
    });
  });

  group('本机 DEK 与 keyfile 缓存', () {
    test('storeDek → loadDek → clearDek 生命周期', () async {
      expect(await SyncKeyManager.loadDek(), isNull);
      final dek = SyncKeyManager.generateDek();
      await SyncKeyManager.storeDek(dek);
      expect(await SyncKeyManager.loadDek(), dek);
      expect((await SyncKeyManager.currentCipher()).encrypted, isTrue);

      await SyncKeyManager.clearDek();
      expect(await SyncKeyManager.loadDek(), isNull);
      expect(SyncKeyManager.cachedKeyfile(), isNull);
      expect(SyncKeyManager.pendingUploadBackends(), isEmpty);
    });

    test('installKey 只在换了 DEK 时标记媒体强制重传', () async {
      const keyfile = SyncKeyfile(
        kdfMemoryKiB: 65536,
        kdfIterations: 3,
        kdfParallelism: 4,
        saltB64: 'Y2NjY2NjY2NjY2NjY2NjYw==',
        wrappedDekB64: 'ZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRkZGRk',
      );
      Future<void> install(List<int> dek) => SyncKeyManager.installKey(
        dek: dek,
        keyfile: keyfile,
        backendId: 'b1',
        configured: {'b1', 'b2'},
      );
      final dek = SyncKeyManager.generateDek();
      SyncKeyManager.markKeyConflict('b1');
      await install(dek);
      expect(SyncKeyManager.hasForceMediaReupload('b1'), isFalse);
      expect(SyncKeyManager.hasKeyConflict('b1'), isFalse);
      expect(SyncKeyManager.pendingUploadBackends(), isEmpty);
      await install([...dek]);
      expect(SyncKeyManager.hasForceMediaReupload('b1'), isFalse);
      await install(SyncKeyManager.generateDek());
      expect(SyncKeyManager.hasForceMediaReupload('b1'), isTrue);
    });

    test('cacheKeyfile 往返；损坏缓存按不存在处理', () async {
      final dek = SyncKeyManager.generateDek();
      final kf = await SyncKeyManager.wrapDek(dek: dek, passphrase: 'p');
      SyncKeyManager.cacheKeyfile(kf);
      expect(SyncKeyManager.cachedKeyfile()?.wrappedDekB64, kf.wrappedDekB64);

      MoodiaryKVs.syncKeyfileCache.set('not-json');
      expect(SyncKeyManager.cachedKeyfile(), isNull);
    });
  });

  test('password replacement preserves opaque wrappers and detects a competing password', () async {
    final dek = SyncKeyManager.generateDek();
    final file = await SyncKeyManager.wrapDek(dek: dek, passphrase: 'old');
    final raw = file.toJson()..['extension'] = 123;
    final password = (raw['wrappers'] as List).first as JsonMap;
    password['label'] = 'mobile';
    (password['kdf'] as JsonMap)['extra'] = 42;
    (raw['wrappers'] as List).addAll([
      {'type': 'other'},
      {
        'type': 'password',
        'kdf': {'alg': 'future'},
      },
      {'type': 'password'},
    ]);
    final backend = FakeRemoteBackend(),
        other = FakeRemoteBackend(backendId: 's3');
    await SyncKeyManager.storeDek(dek);
    for (final b in [backend, other]) {
      b.objects[SyncKeys.keysPath] = file.toBytes();
      b.objects[SyncKeys.manifestPath] = await SyncCipher.withKey(dek)
          .encode(SyncKeys.manifestPath, SyncManifest.empty().toJson());
    }
    SyncKeyManager.remember('s3', other.objects[SyncKeys.keysPath]);
    await SyncKeyManager.changePassword(backend, 'new', {'webdav', 's3'});
    final remote = (await SyncKeyManager.readRemoteKeyfile(backend))!;
    expect(remote.toJson()['extension'], 123);
    final current = remote.passwords.first.toJson();
    expect(current['label'], 'mobile');
    expect(current['kdf']['extra'], 42);
    expect(
      (remote.toJson()['wrappers'] as List).skip(1),
      (raw['wrappers'] as List).skip(1),
    );
    expect(
      await SyncKeyManager.unwrapDek(keyfile: remote, passphrase: 'new'),
      dek,
    );
    other.objects[SyncKeys.keysPath] = (await SyncKeyManager.wrapDek(
      dek: dek,
      passphrase: 'third',
    )).toBytes();
    await SyncKeyManager.uploadPendingKeyfile(other);
    expect(MoodiaryKVs.syncPasswordConflicts.get(), contains('s3'));
    SyncKeyManager.cacheKeyfile(file);
    final competing = other.objects[SyncKeys.keysPath]!;
    var wrote = false;
    other.beforeOp = (op, key) {
      if (key != SyncKeys.keysPath) return;
      if (op == 'write') wrote = true;
      if (op == 'read' && wrote) other.objects[key] = competing;
    };
    await expectLater(
      SyncKeyManager.uploadPendingKeyfile(other, overwrite: true),
      throwsA(isA<SyncException>()),
    );
    expect(SyncKeyManager.pendingUploadBackends(), contains('s3'));
    other.beforeOp = null;
    await SyncKeyManager.uploadPendingKeyfile(other, overwrite: true);
    expect(
      await SyncKeyManager.unwrapDek(
        keyfile: (await SyncKeyManager.readRemoteKeyfile(other))!,
        passphrase: 'new',
      ),
      dek,
    );
    expect(MoodiaryKVs.syncPasswordConflicts.get(), isNot(contains('s3')));
    expect(SyncKeyManager.pendingUploadBackends(), isEmpty);
  });
  test('wrapper splice causes conflict', () async {
    final file = await SyncKeyManager.wrapDek(
      dek: SyncKeyManager.generateDek(),
      passphrase: 'old',
    );
    final spliced = SyncKeyfile.fromJson({
      ...file.toJson(),
      'keyId': base64Encode(List.filled(16, 0)),
    });
    await expectLater(
      SyncKeyManager.unwrapDek(keyfile: spliced, passphrase: 'old'),
      throwsA(isA<SyncKeyConflictException>()),
    );
  });
  test('two destinations reset with the same local key converge', () async {
    final operation = acquire();
    final dek = SyncKeyManager.generateDek();
    final file = await installTestKey(dek);
    for (final id in ['webdav:first', 's3:second']) {
      final backend = FakeRemoteBackend(backendId: id);
      backend.objects['media/image/%?#.jpg'] = Uint8List(1);
      backend.objects['other/object'] = Uint8List(0);
      final report = await RemoteWipe.run(
        backend,
        target: await CloudStateClassifier.read(backend),
        operation: operation,
        logger: env.logger,
        passphrase: null,
        useLocal: true,
      );
      expect(report.deleted, 0);
      expect(backend.objects, contains('media/image/%?#.jpg'));
      expect(backend.objects, contains('other/object'));
      expect(
        (await CloudStateClassifier.read(backend)).kind,
        CloudKind.encrypted,
      );
      expect(
        (await SyncKeyManager.readRemoteKeyfile(backend))!.keyId,
        file.keyId,
      );
      expect(await SyncKeyManager.loadDek(), dek);
    }
  });
  test(
    'password KDF limits isolate invalid wrappers and retain their bytes',
    () async {
      final file = await installTestKey(List.filled(32, 3));
      final raw = file.toJson();
      final password = (raw['wrappers'] as List).first as JsonMap;
      for (final bad in [
        {'v': 18},
        {'mKiB': 131073},
        {'mKiB': 31},
        {'p': 5},
        {'t': 9},
      ]) {
        final wrapper = {
          ...password,
          'kdf': {...password['kdf'] as JsonMap, ...bad},
        };
        final parsed = SyncKeyfile.fromJson({
          ...raw,
          'wrappers': [wrapper],
        });
        expect(parsed.passwords, isEmpty);
        expect(
          (parsed.replacePassword(file).toJson()['wrappers'] as List).last,
          wrapper,
        );
      }
      expect(
        () => SyncKeyfile.fromBytes(Uint8List(65537)),
        throwsA(isA<SyncException>()),
      );
    },
  );
  test('a failed secure write leaves no stale wrapper and preserves pending destinations', () async {
    final secure = MemorySecureKVStorage();
    SecureKVStore.installForTesting(secure);
    final before = SyncKeyManager.generateDek();
    await installTestKey(before);
    MoodiaryKVs.syncKeyfilePendingBackends.set(['other']);
    SyncKeyManager.markKeyConflict('test');
    secure.failingKeys.add(MoodiarySecureKVs.syncDek.name);
    final next = SyncKeyManager.generateDek();
    final wrapper = await SyncKeyManager.wrapDek(dek: next, passphrase: 'pass');
    await expectLater(
      SyncKeyManager.installKey(
        dek: next,
        keyfile: wrapper,
        backendId: 'test',
        configured: {'other'},
      ),
      throwsStateError,
    );
    expect(await SyncKeyManager.loadDek(), before);
    expect(SyncKeyManager.cachedKeyfile(), isNull);
    expect(SyncKeyManager.pendingUploadBackends(), ['other']);
    expect(SyncKeyManager.hasKeyConflict('test'), isTrue);
  });
  test(
    'matching DEK can reset a recovery-only cloud and recreate its wrapper',
    () async {
      final dek = SyncKeyManager.generateDek();
      final file = await SyncKeyManager.wrapDek(
        dek: dek,
        passphrase: 'original',
      );
      final backend = FakeRemoteBackend();
      await SyncKeyManager.storeDek(dek);
      backend.objects[SyncKeys.keysPath] = SyncKeyfile.fromJson({
        ...file.toJson(),
        'wrappers': [],
      }).toBytes();
      backend.objects[SyncKeys.manifestPath] = await SyncCipher.withKey(dek)
          .encode(SyncKeys.manifestPath, SyncManifest.empty().toJson());
      expect(
        (await CloudStateClassifier.read(backend)).kind,
        CloudKind.encrypted,
      );
      expect(SyncKeyManager.cachedKeyfile(), isNull);
      await RemoteWipe.run(
        backend,
        target: await CloudStateClassifier.read(backend),
        operation: acquire(),
        logger: env.logger,
        passphrase: 'new',
        useLocal: true,
      );
      expect(
        await SyncKeyManager.unwrapDek(
          keyfile: (await SyncKeyManager.readRemoteKeyfile(backend))!,
          passphrase: 'new',
        ),
        dek,
      );
      expect(await SyncKeyManager.loadDek(), dek);
    },
  );
  test('wipe preflight failure leaves all objects intact', () async {
    final backend = FakeRemoteBackend();
    backend.objects['diary/a'] = Uint8List(1);
    backend.beforeOp = (op, key) {
      if (op == 'list') throw const SyncException('offline');
    };
    await expectLater(
      RemoteWipe.run(
        backend,
        target: await CloudStateClassifier.read(backend),
        operation: acquire(),
        logger: env.logger,
        passphrase: null,
      ),
      throwsA(isA<SyncException>()),
    );
    expect(backend.objects.keys, ['diary/a']);
    expect(SyncKeyManager.hasKeyConflict(backend.backendId), isFalse);
  });
  test('retry refuses to wipe an independently reseeded destination', () async {
    final backend = FakeRemoteBackend();
    backend.objects[SyncKeys.manifestPath] = utf8.encode(
      '{"version":5,"state":{"kind":"wipe","opId":"retry"}}',
    );
    final target = await CloudStateClassifier.read(backend);
    expect(target.kind, CloudKind.wipe);
    final fresh = utf8.encode('{"version":5,"entries":{"d:a":{"t":1}}}');
    backend.objects[SyncKeys.manifestPath] = fresh;
    backend.objects['diary/a.json'] = Uint8List(1);
    await expectLater(
      RemoteWipe.run(
        backend,
        operation: acquire(),
        logger: env.logger,
        target: target,
        passphrase: null,
      ),
      throwsA(
        isA<SyncException>().having(
          (e) => e.kind,
          'kind',
          SyncErrorKind.manifestRace,
        ),
      ),
    );
    expect(backend.objects[SyncKeys.manifestPath], fresh);
    expect(backend.opCount('write', SyncKeys.manifestPath), 0);
    expect(backend.opCount('delete', 'diary/'), 0);
  });
  test('partial wipe is visible until cleanup succeeds', () async {
    final backend = FakeRemoteBackend();
    for (final k in [
      'diary/a',
      'media/%?#',
      r'media/a\b',
      'other/file',
      'media/../escape',
    ]) {
      backend.objects[k] = Uint8List(1);
    }
    backend.beforeOp = (op, key) {
      if (op == 'delete' && key == 'diary/a') {
        throw const SyncException('blocked');
      }
    };
    final operation = acquire();
    Future<RemoteWipeReport> wipe() async => RemoteWipe.run(
      backend,
      target: await CloudStateClassifier.read(backend),
      operation: operation,
      logger: env.logger,
      passphrase: null,
    );
    expect((await wipe()).failed, 1);
    expect(backend.opCount('delete', 'diary/a'), 3);
    final state = await CloudStateClassifier.read(backend);
    expect(state.kind, CloudKind.wipe);
    expect(state.remaining, 1);
    backend.beforeOp = null;
    expect((await wipe()).failed, 0);
    expect(
      backend.objects.keys,
      unorderedEquals([
        'other/file',
        'media/../escape',
        'media/%?#',
        r'media/a\b',
        SyncKeys.manifestPath,
        SyncKeys.keysPath,
      ]),
    );
    expect(backend.objects[SyncKeys.keysPath], SyncKeyfile.sentinel);
    expect(backend.manifest()!.entries, isEmpty);
  });
}
