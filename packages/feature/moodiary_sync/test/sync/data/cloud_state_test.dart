import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/src/application/re_cipher.dart';
import 'package:moodiary_sync/src/data/cloud_state.dart';
import 'package:moodiary_sync/src/data/codec.dart';
import 'package:moodiary_sync/src/data/model/manifest.dart';
import 'package:moodiary_sync/src/data/recovery_key.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';
import 'package:moodiary_sync/src/data/sync_key_manager.dart';
import 'package:moodiary_sync/src/data/sync_keyfile.dart';

import '../legacy.dart' as legacy;
import '../sync_test_harness.dart';

void main() {
  late SyncTestEnv env;
  late FakeRemoteBackend store;
  final dek = List.filled(32, 7);
  final cipher = SyncCipher.withKey(dek);
  const mf = SyncKeys.manifestPath, keys = SyncKeys.keysPath;
  Uint8List json(Object value) => utf8.encode(jsonEncode(value));
  late SyncKeyfile envelope;
  final plain = json(SyncManifest.empty().toJson());
  final old = json(legacy.SyncManifest.empty().toJson());
  const v1 = legacy.frame;
  legacy.Client client() => legacy.Client(store);
  setUp(() async {
    env = await setUpSyncEnv();
    store = FakeRemoteBackend();
    await installTestKey(dek);
    legacy.installPrimitives();
    envelope = SyncKeyfile.fromBytes(legacy.keyBytes)
        .upgrade(await SyncKeyManager.keyId(dek));
    SyncKeyManager.cacheKeyfile(envelope);
  });
  tearDown(tearDownSyncEnv);
  test('MDK1 fixed vector and transcription', () {
    final key = List.generate(32, (i) => i);
    const code =
        'MDK1-000G-40R4-0M30-E209-185G-R38E-1W81-24GK-2GAH-C5RR-34D1-P70X-3RFH-4V0';
    expect(RecoveryKey.encode(key), code);
    expect(
      RecoveryKey.decode(
        code
            .toLowerCase()
            .replaceAll('-', ' ')
            .replaceAll('0', 'O')
            .replaceAll('1w', 'Lw')
            .replaceAll('18', 'I8'),
      ),
      key,
    );
    for (final bad in [
      code.replaceFirst('MDK1', 'MDK2'),
      code.replaceFirst('000', '100'),
      code.replaceFirst('G', 'U'),
      code.replaceFirst('4V0', '4V1'),
    ]) {
      expect(() => RecoveryKey.decode(bad), throwsFormatException);
    }
  });
  test('entry and manifest extensions survive edits', () {
    final input = {
      'version': 5,
      'feature': true,
      'entries': {
        'd:id': {
          't': 4,
          'extra': [1, 2],
        },
      },
    };
    final out = SyncManifest.fromJson(input)
        .copyForUpdate()
        .withWriteToken('write')
        .toJson();
    expect(out['feature'], true);
    expect(out['entries'], input['entries']);
  });
  test('destination identity excludes secrets and distinguishes accounts', () {
    expect(
      destinationId(.webdav, ['HTTPS://EXAMPLE.COM:443/a/', 'user', 'pass']),
      destinationId(.webdav, ['https://example.com/a', 'user', 'changed']),
    );
    expect(
      destinationId(.webdav, ['https://example.com', 'A']),
      isNot(destinationId(.webdav, ['https://example.com', 'B'])),
    );
  });
  test(
    'editing tokens block changes independently and wait for a remote write',
    () async {
      final registry = OpenDiaryRegistry();
      addTearDown(registry.dispose);
      final order = <int>[];
      final remote = registry.runRemoteWrite('a', () async {
        await Future<void>.delayed(Duration.zero);
        order.add(1);
      }, deferIfOpen: true);
      final edit = registry.beginEditing('a', 1)!.then((_) {
        order.add(2);
      });
      expect(registry.editingSnapshot(), contains('a'));
      await remote;
      await edit;
      expect(order, [1, 2]);
      await registry.beginEditing('a', 2);
      registry.setEditing('a', editing: false, token: 1);
      expect(
        await registry.runRemoteWrite('a', () async {}),
        RemoteWriteResult.deferredEditing,
      );
      registry.setEditing('a', editing: false, token: 2);
      registry.open('a');
      expect(
        await registry.runRemoteWrite('a', () async {}, deferIfOpen: true),
        RemoteWriteResult.deferredOpen,
      );
      expect(
        await registry.runRemoteWrite('a', () async {}),
        RemoteWriteResult.applied,
      );
    },
  );
  test('classifier distinguishes states from both devices', () async {
    final encrypted = await cipher.encode(mf, SyncManifest.empty().toJson());
    final valid = envelope.toBytes();
    Future<void> row(
      Uint8List? m,
      Uint8List? k,
      CloudKind local,
      CloudKind other,
    ) async {
      store.objects.clear();
      if (m != null) store.objects[mf] = m;
      if (k != null) store.objects[keys] = k;
      expect((await CloudStateClassifier.read(store)).kind, local);
      expect(
        (await CloudStateClassifier.read(
          store,
          cipher: SyncCipher.plaintext,
        )).kind,
        other,
      );
    }

    for (final k in [null, SyncKeyfile.sentinel, Uint8List(0)]) {
      await row(null, k, .empty, .empty);
      await row(old, k, .downgrade, .plain);
      await row(plain, k, .downgrade, .plain);
      await row(encrypted, k, .encrypted, .missingKey);
      await row(v1(old), k, .legacy, .missingKey);
    }
    await row(null, valid, .empty, .locked);
    await row(old, valid, .ambiguous, .locked);
    await row(plain, valid, .ambiguous, .locked);
    await row(v1(old), valid, .legacy, .locked);
    await row(encrypted, valid, .encrypted, .locked);
    await row(
      encrypted,
      json({...envelope.toJson(), 'wrappers': []}),
      .encrypted,
      .recovery,
    );
    await row(
      encrypted,
      json({...envelope.toJson(), 'keyId': base64Encode(List.filled(16, 0))}),
      .conflict,
      .locked,
    );
    final opaque = json({
      ...envelope.toJson(),
      'wrappers': [
        {'type': 'future'},
      ],
    });
    await row(encrypted, opaque, .encrypted, .recovery);
    await row(json({'version': 6}), opaque, .update, .update);
    await row(json({'version': 6}), valid, .update, .update);
    await row(
      Uint8List(0),
      json({'version': 2, 'mode': 'future'}),
      .update,
      .update,
    );
    await row(Uint8List(0), valid, .corrupt, .corrupt);
    await row(
      json({
        'version': 5,
        'state': {'kind': 'future'},
      }),
      null,
      .update,
      .update,
    );
    final foreign = SyncCipher.withKey(List.filled(32, 9));
    await row(
      await foreign.encode(mf, SyncManifest.empty().toJson()),
      valid,
      .conflict,
      .locked,
    );
    store.objects
      ..clear()
      ..[mf] = v1(old)
      ..[keys] = legacy.keyBytes;
    expect(
      (await CloudStateClassifier.read(store, cipher: foreign)).kind,
      CloudKind.conflict,
    );
    for (final kind in [
      CloudKind.enable,
      CloudKind.disable,
      CloudKind.upgrade,
    ]) {
      final state = {'kind': kind.name, 'opId': 'run'};
      final sealed = await cipher.encode(CloudStateClassifier.statePath, {
        ...state,
        'inner': {},
      });
      final foreignState = await foreign.encode(
        CloudStateClassifier.statePath,
        {...state, 'inner': {}},
      );
      await row(
        json({
          'version': 5,
          'state': state,
          'sealed': base64Encode(foreignState),
        }),
        valid,
        .conflict,
        .locked,
      );
      await row(
        json({'version': 5, 'state': state, 'sealed': base64Encode(sealed)}),
        valid,
        kind,
        .locked,
      );
      await row(
        json({
          'version': 5,
          'state': {...state, 'opId': 'other'},
          'sealed': base64Encode(sealed),
        }),
        valid,
        .invalidState,
        .locked,
      );
    }
    await row(
      json({
        'version': 5,
        'state': {'kind': 'wipe', 'opId': 'run'},
      }),
      valid,
      .wipe,
      .wipe,
    );
    store.objects
      ..clear()
      ..['diary/a.json'] = plain;
    expect((await CloudStateClassifier.read(store)).kind, CloudKind.lostIndex);
  });
  test(
    'missing or null entries cannot start conversion or orphan deletion',
    () async {
      store.objects['diary/a.json'] = old;
      final operation = env.guard.tryAcquire()!;
      addTearDown(operation.release);
      for (final data in [
        {'version': 4},
        {'version': 4, 'entries': null},
      ]) {
        store.objects[mf] = json(data);
        expect(
          (await CloudStateClassifier.read(store)).kind,
          CloudKind.corrupt,
        );
        await expectLater(
          CloudConversion(
            store,
            env.logger,
          ).run(operation, from: SyncCipher.plaintext, to: cipher),
          throwsA(isA<SyncException>()),
        );
        expect(store.objects['diary/a.json'], old);
        expect(store.objects[mf], json(data));
        expect(store.objects, isNot(contains(keys)));
      }
    },
  );
  test('a tombstone-only index never authorizes orphan cleanup', () async {
    store.objects[mf] = json({
      'version': 4,
      'entries': {
        'd:x': {'t': 1, 'd': true},
      },
    });
    store.objects['diary/a.json'] = old;
    final operation = env.guard.tryAcquire()!;
    addTearDown(operation.release);
    final report = await CloudConversion(
      store,
      env.logger,
    ).run(operation, from: SyncCipher.plaintext, to: cipher);
    expect(report!.cleanupIncomplete, isTrue);
    expect(store.objects['diary/a.json'], old);
  });
  test(
    'failed exclusive claim leaves the candidate out of local storage',
    () async {
      await SyncKeyManager.clearDek();
      store.objects[mf] = old;
      store.beforeOp = (op, key) {
        if (op == 'create' && key == keys) store.objects[key] = legacy.keyBytes;
      };
      final operation = env.guard.tryAcquire()!;
      addTearDown(operation.release);
      await expectLater(
        CloudConversion(store, env.logger).run(
          operation,
          from: SyncCipher.plaintext,
          to: cipher,
          candidate: envelope,
        ),
        throwsA(isA<SyncKeyConflictException>()),
      );
      expect(await SyncKeyManager.loadDek(), isNull);
      expect(SyncKeyManager.cachedKeyfile(), isNull);
      expect(store.objects[mf], old);
      expect(store.objects[keys], legacy.keyBytes);
    },
  );
  test(
    'only a verified legacy wrapper can upgrade with the local DEK',
    () async {
      store.objects[mf] = v1(old);
      store.objects[keys] = legacy.keyBytes;
      final state = await CloudStateClassifier.read(store);
      final file = SyncKeyfile.fromBytes(legacy.keyBytes);
      SyncKeyManager.cacheKeyfile(
        SyncKeyfile.fromJson({
          ...file.toJson(),
          'salt': base64Encode(List.filled(16, 9)),
        }),
      );
      expect(
        SyncKeyManager.localEnvelope(envelope.keyId!, legacy: state),
        isNull,
      );
      SyncKeyManager.cacheKeyfile(file);
      expect(
        SyncKeyManager.localEnvelope(envelope.keyId!, legacy: state)!.toBytes(),
        envelope.toBytes(),
      );
    },
  );
  test('authenticated legacy manifest permits replacement of foreign keys and completes pending upload', () async {
    store.objects[mf] = v1(old);
    store.objects[keys] = json({
      ...envelope.toJson(),
      'keyId': base64Encode(List.filled(16, 1)),
    });
    MoodiaryKVs.syncKeyfilePendingBackends.set([store.backendId]);
    final op = env.guard.tryAcquire()!;
    addTearDown(op.release);
    await CloudConversion(
      store,
      env.logger,
    ).run(op, from: SyncCipher.plaintext, to: cipher);
    expect(store.objects[keys], envelope.toBytes());
    expect(SyncKeyManager.pendingUploadBackends(), isEmpty);
  });
  test(
    'legacy client accepts its own encrypted data and detects remote disable',
    () async {
      final file = legacy.SyncKeyfile.fromBytes(legacy.keyBytes);
      final reader = legacy.Client(store, cached: file);
      store.objects[mf] = v1(old);
      store.objects[keys] = legacy.keyBytes;
      expect(await reader.checkRemoteKeyfile(), legacy.Check.safe);
      await reader.push();
      expect(reader.read(store.objects[mf]!).writeToken, 'push');
      store.objects[mf] = old;
      store.objects.remove(keys);
      expect(await reader.checkRemoteKeyfile(), legacy.Check.unknown);
      await expectLater(
        reader.push(),
        throwsA(isA<SyncKeyConflictException>()),
      );
      store.objects[keys] = legacy.keyBytes;
      await expectLater(
        legacy.Client(store, cached: file, conflict: true).push(),
        throwsA(isA<SyncKeyConflictException>()),
      );
    },
  );
  test(
    'legacy password and manifest readers reject new cloud writes',
    () async {
      final file = legacy.SyncKeyfile.fromBytes(legacy.keyBytes);
      final oldClient = legacy.Client(store, cached: file);
      final plainClient = legacy.Client(store, hasDek: false);
      for (final data in [
        plain,
        json({
          'version': 5,
          'state': {'kind': 'wipe'},
        }),
        await cipher.encode(mf, SyncManifest.empty().toJson()),
      ]) {
        for (final bytes in [SyncKeyfile.sentinel, envelope.toBytes()]) {
          store.objects[mf] = data;
          store.objects[keys] = bytes;
          expect(await plainClient.enable(file), isFalse);
          expect(await oldClient.checkRemoteKeyfile(), legacy.Check.unknown);
          await oldClient.changePassword(file);
          for (final reader in [oldClient, plainClient]) {
            await expectLater(
              reader.push(),
              throwsA(anyOf(isA<SyncException>(), isA<FormatException>())),
            );
          }
          expect(store.objects[keys], bytes);
          expect(store.objects[mf], data);
          expect(store.ops.every((o) => o.startsWith('read ')), isTrue);
        }
      }
    },
  );
  test(
    'upgrade refreshes baseline after a legacy writer adds an entry',
    () async {
      final legacyKey = legacy.keyBytes;
      SyncKeyManager.cacheKeyfile(SyncKeyfile.fromBytes(legacyKey));
      store.objects[keys] = legacyKey;
      store.objects[mf] = v1(old);
      final path = SyncKeys.diaryObjectPath('late');
      store.beforeOp = (op, key) {
        if (op == 'read' &&
            key == mf &&
            store.objects[keys]!.length != legacyKey.length) {
          store.beforeOp = null;
          final updated = client().read(store.objects[mf]!).copyForUpdate();
          updated.entries['d:late'] = const legacy.ManifestEntry(timeMs: 1);
          store.objects[path] = client().encode({'id': 'late'});
          store.objects[mf] = client().encode(
            updated.withWriteToken('late').toJson(),
          );
        }
      };
      final operation = env.guard.tryAcquire()!;
      addTearDown(operation.release);
      final result = await CloudConversion(
        store,
        env.logger,
      ).run(operation, from: SyncCipher.plaintext, to: cipher);
      expect(result!.failed, 0);
      expect(
        (await CloudStateClassifier.read(store)).manifest!.entries,
        contains('d:late'),
      );
      expect(await cipher.decode(path, store.objects[path]!), {'id': 'late'});
    },
  );
  test(
    'a second device finishes disabling all formats before discarding the key',
    () async {
      final paths = {
        'a': json({'id': 'a'}),
        'b': v1(json({'id': 'b'})),
        'c': await cipher.encode('diary/c.json', {'id': 'c'}),
      };
      store.objects[mf] = json({
        'version': 4,
        'entries': {
          for (final id in paths.keys) 'd:$id': {'t': 1},
        },
      });
      store.objects[keys] = envelope.toBytes();
      for (final e in paths.entries) {
        store.objects[SyncKeys.diaryObjectPath(e.key)] = e.value;
      }
      await SyncKeyManager.clearDek();
      expect((await CloudStateClassifier.read(store)).kind, CloudKind.locked);
      await SyncKeyManager.installKey(
        dek: dek,
        keyfile: SyncKeyfile.fromBytes(store.objects[keys]!),
        backendId: 'second',
        configured: {'second'},
      );
      final operation = env.guard.tryAcquire()!;
      addTearDown(operation.release);
      final report = await CloudConversion(
        store,
        env.logger,
      ).run(operation, from: cipher, to: SyncCipher.plaintext);
      expect(report!.failed, 0);
      expect(await SyncKeyManager.loadDek(), isNull);
      expect(store.objects[keys], SyncKeyfile.sentinel);
      for (final id in paths.keys) {
        expect(store.objects[SyncKeys.diaryObjectPath(id)], json({'id': id}));
      }
    },
  );
  test(
    'incomplete listing retains unreferenced data and reports cleanup warning',
    () async {
      store.objects[mf] = plain;
      store.objects['media/image/orphan.jpg'] = Uint8List(1);
      store.beforeOp = (op, key) {
        if (op == 'list') throw const SyncException('listing unavailable');
      };
      final operation = env.guard.tryAcquire()!;
      addTearDown(operation.release);
      final report = await CloudConversion(
        store,
        env.logger,
      ).run(operation, from: SyncCipher.plaintext, to: cipher);
      expect(report!.cleanupIncomplete, isTrue);
      expect(store.objects, contains('media/image/orphan.jpg'));
    },
  );
  for (final direction in ['enable', 'upgrade', 'disable']) {
    for (var stop = 1; stop <= 4; stop++) {
      final at = stop;
      test('$direction resumes after durable write $at', () async {
        final disable = direction == 'disable';
        final raw = legacy.SyncManifest.empty()
          ..entries['d:x'] = const legacy.ManifestEntry(timeMs: 1);
        final path = SyncKeys.diaryObjectPath('x');
        store.objects[keys] = direction == 'enable'
            ? SyncKeyfile.sentinel
            : direction == 'upgrade'
            ? legacy.keyBytes
            : envelope.toBytes();
        store.objects[mf] = disable
            ? await cipher.encode(mf, {...raw.toJson(), 'version': 5})
            : direction == 'upgrade'
            ? v1(json(raw.toJson()))
            : json(raw.toJson());
        store.objects[path] = disable
            ? await cipher.encode(path, {'id': 'x'})
            : direction == 'upgrade'
            ? v1(json({'id': 'x'}))
            : json({'id': 'x'});
        Future<ReCipherReport?> run() =>
            env.guard.tryWithOperation<ReCipherReport?>((operation) async {
              final current = await SyncCipher.current();
              return CloudConversion(store, env.logger).run(
                operation,
                from: disable ? current : SyncCipher.plaintext,
                to: disable ? SyncCipher.plaintext : current,
              );
            });
        var writes = 0;
        store.beforeOp = (op, key) {
          if (key == SyncKeys.lockPath) return;
          if (writes >= at) throw const SyncException('interrupted');
          if (op == 'write') writes++;
        };
        try {
          await run();
        } on SyncException {
          /* Simulated process interruption. */
        }
        store.beforeOp = null;
        expect(writes, at);
        await tearDownSyncEnv();
        env = await setUpSyncEnv();
        legacy.installPrimitives();
        final locked = await CloudStateClassifier.read(store);
        if (locked.kind != CloudKind.plain) {
          expect(locked.kind, CloudKind.locked);
          await installTestKey(List.filled(32, 9));
          expect(
            (await CloudStateClassifier.read(store)).kind,
            CloudKind.conflict,
          );
          final file = SyncKeyfile.fromBytes(store.objects[keys]!);
          final unlocked = await SyncKeyManager.unwrapDek(
            keyfile: file,
            passphrase: 'old-password',
          );
          expect(unlocked, dek);
          await SyncKeyManager.installKey(
            dek: unlocked,
            keyfile: file,
            backendId: store.backendId,
            configured: {store.backendId},
          );
          if (!(await CloudStateClassifier.read(store)).ready) await run();
        }
        expect(
          (await CloudStateClassifier.read(store)).kind,
          disable ? CloudKind.plain : CloudKind.encrypted,
        );
        expect(
          await (disable ? SyncCipher.plaintext : cipher).decode(
            path,
            store.objects[path]!,
          ),
          {'id': 'x'},
        );
      });
    }
  }
}
