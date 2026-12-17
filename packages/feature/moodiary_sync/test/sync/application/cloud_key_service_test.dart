import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_sync/src/application/cloud_key_service.dart';
import 'package:moodiary_sync/src/application/sync_controller.dart';
import 'package:moodiary_sync/src/application/sync_runner.dart';
import 'package:moodiary_sync/src/data/cloud_state.dart';
import 'package:moodiary_sync/src/data/codec.dart';
import 'package:moodiary_sync/src/data/model/manifest.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';
import 'package:moodiary_sync/src/data/sync_key_manager.dart';
import 'package:moodiary_sync/src/data/sync_keyfile.dart';

import '../data/sync_key_manager_test.dart'
    show fakeDecrypt, fakeDerive, fakeEncrypt;
import '../legacy.dart' as legacy;
import '../sync_test_harness.dart';

void main() {
  test('cloud actions and requirements with and without a local key', () {
    const rows = <CloudKind, (Set<CloudAction>, Set<CloudAction>)>{
      .empty: ({}, {}),
      .plain: ({}, {}),
      .encrypted: ({}, {}),
      .locked: ({}, {.unlock, .reset}),
      .missingKey: ({}, {.reset}),
      .conflict: ({.unlock, .reset}, {.unlock}),
      .downgrade: ({.enable, .turnOffLocal}, {}),
      .ambiguous: ({.enable, .disable}, {.unlock, .reset}),
      .enable: ({.enable}, {.unlock, .reset}),
      .disable: ({.disable}, {.unlock, .reset}),
      .legacy: ({.upgrade}, {.unlock, .reset}),
      .upgrade: ({.upgrade}, {.unlock, .reset}),
      .wipe: ({.reset}, {.reset}),
      .lostIndex: ({.reset}, {.reset}),
      .invalidState: ({.reset}, {.reset}),
      .corrupt: ({.reset}, {.reset}),
      .recovery: ({}, {}),
      .update: ({}, {}),
    };
    final wrapper = SyncKeyfile.fromBytes(legacy.keyBytes);
    for (final kind in CloudKind.values) {
      final state = CloudState(kind, null, legacy.keyBytes, wrapper);
      final (withKey, withoutKey) = rows[kind]!;
      expect(actionsFor(state, hasDek: true), withKey, reason: kind.name);
      expect(actionsFor(state, hasDek: false), withoutKey, reason: kind.name);
      if (kind == .legacy || kind == .upgrade) {
        expect(actionsFor(CloudState(kind, null, null, null), hasDek: false), {
          CloudAction.reset,
        });
      }
      if (state.ready) {
        final needs = CloudState(
          kind,
          null,
          null,
          null,
          needsLocalPassword: true,
        );
        expect(actionsFor(needs, hasDek: true), {CloudAction.publishWrapper});
        expect(actionsFor(needs, hasDek: false), isEmpty);
      }
    }
    const requirements =
        <CloudAction, (CloudPassword, CloudConfirmation, bool, bool)>{
          .unlock: (.cloud, .none, false, false),
          .upgrade: (.none, .intro, false, false),
          .enable: (.none, .confirm, false, false),
          .disable: (.none, .confirm, true, true),
          .turnOffLocal: (.none, .confirm, true, true),
          .reset: (.none, .confirm, true, true),
          .publishWrapper: (.newPassword, .none, false, false),
        };
    for (final action in CloudAction.values) {
      final r = requirementsFor(action, hasDek: true);
      expect(
        (r.password, r.confirm, r.appAuth, r.destructive),
        requirements[action],
        reason: action.name,
      );
    }
    expect(
      requirementsFor(.enable, hasDek: false).password,
      CloudPassword.newPassword,
    );
    expect(
      requirementsFor(.upgrade, hasDek: true, needsPassword: true).password,
      CloudPassword.newPassword,
    );
    expect(resetKeys(hasDek: true), [
      ResetKey.keep,
      ResetKey.rotate,
      ResetKey.plain,
    ]);
    expect(resetKeys(hasDek: false), [ResetKey.rotate, ResetKey.plain]);
    for (final key in ResetKey.values) {
      for (final needs in [true, false]) {
        expect(
          requirementsFor(
            .reset,
            hasDek: true,
            needsPassword: needs,
            resetKey: key,
          ).password,
          key == .rotate || key == .keep && needs
              ? CloudPassword.newPassword
              : CloudPassword.none,
        );
      }
    }
  });

  late FakeRemoteBackend backend;
  late SyncTestEnv env;
  late CloudKeyService service;
  const keys = SyncKeys.keysPath, mf = SyncKeys.manifestPath;
  final dek = List.filled(32, 7);
  final plain = utf8.encode(jsonEncode(SyncManifest.empty().toJson()));
  setUpAll(() {
    final root = Directory.systemTemp.createTempSync('cloud-key-service-');
    PlatformService.get()
      ..applicationSupportPath = root.path
      ..applicationCachePath = root.path;
    addTearDown(() => root.deleteSync(recursive: true));
  });
  setUp(() async {
    backend = FakeRemoteBackend();
    env = await setUpSyncEnv(activeBackend: backend);
    SyncKeyManager.deriveKey = fakeDerive;
    SyncKeyManager.aeadEncrypt = fakeEncrypt;
    SyncKeyManager.aeadDecrypt = fakeDecrypt;
    final operation = env.guard.tryAcquire()!;
    addTearDown(operation.release);
    service = CloudKeyService(
      backend,
      operation,
      env.logger,
      readStores: () => env.container.read(syncArchiveStoresProvider),
      configured: {backend.backendId, 's3'},
    );
  });
  tearDown(tearDownSyncEnv);

  Future<void> encrypted(FakeRemoteBackend store, List<int> key) async {
    store.objects[keys] = (await SyncKeyManager.wrapDek(
      dek: key,
      passphrase: 'old',
    )).toBytes();
    store.objects[mf] = await SyncCipher.withKey(key).encryptBytes(mf, plain);
  }

  Future<List<int>> unwrap(FakeRemoteBackend store, String password) async =>
      SyncKeyManager.unwrapDek(
        keyfile: (await readRemoteKeyfile(store))!,
        passphrase: password,
      );

  void seedLegacy() {
    legacy.installPrimitives();
    backend.objects[mf] = legacy.frame(
      utf8.encode(jsonEncode(legacy.SyncManifest.empty().toJson())),
    );
    backend.objects[keys] = legacy.keyBytes;
  }

  test('unlock verifies the password and caches the exact envelope', () async {
    await encrypted(backend, dek);
    backend.objects[keys] = Uint8List.fromList([...backend.objects[keys]!, 32]);
    final state = await service.read();
    expect(await service.unlock(state, 'bad'), UnlockResult.wrongPassword);
    expect(await SyncKeyManager.loadDek(), isNull);
    expect(await service.unlock(state, 'old'), UnlockResult.installed);
    expect(await SyncKeyManager.loadDek(), dek);
    expect(SyncKeyManager.cachedKeyfile()!.toBytes(), state.keys);
    expect(backend.opCount('create'), 0);
    expect((await service.read()).kind, CloudKind.encrypted);
  });

  test(
    'a spliced wrapper is a conflict and cannot replace the local key',
    () async {
      final local = List.filled(32, 2);
      final original = await installTestKey(local);
      await encrypted(backend, dek);
      final file = (await readRemoteKeyfile(backend))!;
      backend.objects[keys] = utf8.encode(
        jsonEncode({...file.toJson(), 'keyId': original.keyId}),
      );
      expect(
        await service.unlock(await service.read(), 'old'),
        UnlockResult.conflict,
      );
      expect(await SyncKeyManager.loadDek(), local);
      expect(SyncKeyManager.cachedKeyfile()!.toBytes(), original.toBytes());
    },
  );

  test(
    'unlock and upgrade carry the verified legacy wrapper into v2',
    () async {
      seedLegacy();
      expect(
        await service.unlock(await service.read(), 'old-password'),
        UnlockResult.installed,
      );
      final state = await service.read();
      expect(state.kind, CloudKind.legacy);
      expect(SyncKeyManager.cachedKeyfile()!.toBytes(), legacy.keyBytes);
      expect(await upgradeNeedsPassword(state), isFalse);
      expect((await service.upgrade(state)).failed, 0);
      expect((await service.read()).kind, CloudKind.encrypted);
      expect(SyncKeyManager.cachedKeyfile()!.toBytes(), backend.objects[keys]);
      expect(await unwrap(backend, 'old-password'), dek);
    },
  );

  test(
    'upgrade without a verified wrapper caches only after the write',
    () async {
      await SyncKeyManager.storeDek(dek);
      backend.objects[mf] = Uint8List.fromList([
        ...SyncCipher.magic.codeUnits,
        ...await fakeEncrypt(
          key: dek,
          data: utf8.encode('{"version":4,"entries":{}}'),
        ),
      ]);
      final state = await service.read();
      expect(await upgradeNeedsPassword(state), isTrue);
      backend.beforeOp = (op, key) {
        if (op == 'create' && key == keys) throw const SyncException('offline');
      };
      await expectLater(
        service.upgrade(state, password: 'new'),
        throwsA(isA<SyncException>()),
      );
      expect(SyncKeyManager.cachedKeyfile(), isNull);
      expect(await SyncKeyManager.loadDek(), dek);
      backend.beforeOp = null;
      expect((await service.upgrade(state, password: 'new')).failed, 0);
      expect(SyncKeyManager.cachedKeyfile()!.toBytes(), backend.objects[keys]);
      expect(await unwrap(backend, 'new'), dek);
    },
  );

  test('disable restores matching category, tag and place records from sync stores', () async {
    await installTestKey(dek);
    final category = buildCategory(id: 'c');
    final tag = Tag(id: 't', name: 'tag', lastModified: atMs(0));
    final place = Place(
      id: 'p',
      name: 'place',
      latitude: 1,
      longitude: 2,
      lastModified: atMs(0),
    );
    final stores = env.container.read(syncArchiveStoresProvider);
    await stores.categories.insertACategory(category);
    await stores.tags.insertATag(tag);
    await stores.places.insertAPlace(place);
    final manifest = SyncManifest.empty();
    for (final key in ['c:c', 't:t', 'p:p']) {
      manifest.entries[key] = ManifestEntry(
        timeMs: atMs(0).millisecondsSinceEpoch,
      );
    }
    backend.objects[keys] = SyncKeyManager.cachedKeyfile()!.toBytes();
    backend.objects[mf] = await SyncCipher.withKey(dek)
        .encode(mf, manifest.toJson());
    final records = {
      'category/c.json': category.toJson(),
      'tag/t.json': tag.toJson(),
      'place/p.json': place.toJson(),
    };
    for (final path in records.keys) {
      backend.objects[path] = utf8.encode('{');
    }
    final report = await service.disable(await service.read());
    expect(report.failed, 0);
    expect(
      [report.categoryCount, report.tagCount, report.placeCount],
      [1, 1, 1],
    );
    for (final entry in records.entries) {
      expect(
        await SyncCipher.plaintext.decode(
          entry.key,
          backend.objects[entry.key]!,
        ),
        entry.value,
      );
    }
  });

  test(
    'a failed sentinel write keeps the local key for disable retry',
    () async {
      final file = await installTestKey(dek);
      await encrypted(backend, dek);
      backend.beforeOp = (op, key) {
        if (op == 'write' && key == keys) throw const SyncException('offline');
      };
      await expectLater(
        service.disable(await service.read()),
        throwsA(isA<SyncException>()),
      );
      expect(await SyncKeyManager.loadDek(), dek);
      expect(SyncKeyManager.cachedKeyfile()!.toBytes(), file.toBytes());
      backend.beforeOp = null;
      final retry = await service.read();
      expect(retry.kind, CloudKind.ambiguous);
      expect((await service.disable(retry)).failed, 0);
      expect(await SyncKeyManager.loadDek(), isNull);
    },
  );

  test(
    'enable installs after claim, disable clears only after the sentinel',
    () async {
      backend.objects[mf] = plain;
      backend.objects[keys] = SyncKeyfile.sentinel;
      backend.beforeOp = (op, key) {
        if (op == 'write' && key == keys) {
          expect(SyncKeyManager.cachedKeyfile(), isNull);
        }
        if (op == 'write' && key == mf) {
          expect(
            SyncKeyManager.cachedKeyfile()!.toBytes(),
            backend.objects[keys],
          );
        }
      };
      expect(
        (await service.enable(await service.read(), password: 'new')).failed,
        0,
      );
      final state = await service.read();
      expect(state.kind, CloudKind.encrypted);
      expect(await unwrap(backend, 'new'), await SyncKeyManager.loadDek());
      backend.beforeOp = (op, key) {
        if (op == 'write' && key == keys) {
          expect(SyncKeyManager.cachedKeyfile(), isNotNull);
        }
      };
      expect((await service.disable(state)).failed, 0);
      expect(backend.objects[keys], SyncKeyfile.sentinel);
      expect((await service.read()).kind, CloudKind.plain);
      expect(await SyncKeyManager.loadDek(), isNull);
    },
  );

  test(
    'failed object conversion returns the report and keeps the key for resume',
    () async {
      backend.objects[mf] = utf8.encode(
        '{"version":5,"entries":{"d:a":{"t":1}}}',
      );
      final report = await service.enable(
        await service.read(),
        password: 'new',
      );
      expect(report.failed, 1);
      final state = await service.read();
      expect(state.kind, CloudKind.enable);
      expect(await SyncKeyManager.loadDek(), await unwrap(backend, 'new'));
      backend.objects['diary/a.json'] = utf8.encode('{"id":"a"}');
      expect((await service.enable(state)).failed, 0);
    },
  );

  test('turnOffLocal clears a downgrade without touching the remote', () async {
    await installTestKey(dek);
    backend.objects[mf] = plain;
    await service.turnOffLocal(await service.read());
    expect(await SyncKeyManager.loadDek(), isNull);
    expect(backend.objects, {mf: plain});
    expect(backend.opCount('create'), 0);
  });

  for (final key in ResetKey.values) {
    test('reset $key reseeds after deleting cloud objects', () async {
      await SyncKeyManager.storeDek(dek);
      backend.objects['diary/a.json'] = Uint8List(1);
      final state = await service.read();
      expect(await resetKeepNeedsPassword(state), isTrue);
      final report = await service.reset(
        state,
        key,
        password: key == .plain ? null : 'new',
      );
      expect(report.deleted, 1);
      expect(report.failed, 0);
      final local = await SyncKeyManager.loadDek();
      expect(SyncKeyManager.hasForceMediaReupload(backend.backendId), isTrue);
      if (key == .plain) {
        expect(local, isNull);
        expect((await service.read()).kind, CloudKind.plain);
      } else {
        expect(local, key == .keep ? equals(dek) : isNot(dek));
        expect(await unwrap(backend, 'new'), local);
        expect((await service.read()).kind, CloudKind.encrypted);
      }
    });
  }

  test(
    'publishWrapper verifies the write before caching the wrapper',
    () async {
      await SyncKeyManager.storeDek(dek);
      final state = await service.read();
      expect(state.needsLocalPassword, isTrue);
      backend.beforeOp = (op, key) {
        if (key == keys && op == 'read') {
          expect(SyncKeyManager.cachedKeyfile(), isNull);
        }
      };
      await service.publishWrapper(state, 'new');
      backend.beforeOp = null;
      expect(SyncKeyManager.cachedKeyfile()!.toBytes(), backend.objects[keys]);
      expect(await unwrap(backend, 'new'), dek);
    },
  );

  for (final op in [
    'unlock',
    'enable',
    'upgrade',
    'disable',
    'turnOffLocal',
    'reset',
    'publishWrapper',
    'changePassword',
  ]) {
    test(
      '$op refuses a stale observation before changing local material',
      () async {
        switch (op) {
          case 'unlock':
            await encrypted(backend, dek);
          case 'upgrade':
            seedLegacy();
            await installTestKey(dek);
          case 'disable' || 'changePassword':
            await encrypted(backend, dek);
            await installTestKey(dek);
          case 'turnOffLocal' || 'reset':
            backend.objects[mf] = plain;
            await installTestKey(dek);
          case 'publishWrapper':
            await SyncKeyManager.storeDek(dek);
        }
        final observed = await service.read();
        final before = await SyncKeyManager.loadDek();
        final wrapper = SyncKeyManager.cachedKeyfile()?.toBytes();
        backend.objects[keys] = SyncKeyfile.sentinel;
        final changed = Map.of(backend.objects);
        final work = switch (op) {
          'unlock' => service.unlock(observed, 'old'),
          'enable' => service.enable(observed, password: 'new'),
          'upgrade' => service.upgrade(observed),
          'disable' => service.disable(observed),
          'turnOffLocal' => service.turnOffLocal(observed),
          'reset' => service.reset(observed, .plain),
          'publishWrapper' => service.publishWrapper(observed, 'new'),
          'changePassword' => service.changePassword('new', observed: observed),
          _ => throw StateError(op),
        };
        await expectLater(work, throwsA(isA<CloudChangedException>()));
        expect(await SyncKeyManager.loadDek(), before);
        expect(SyncKeyManager.cachedKeyfile()?.toBytes(), wrapper);
        expect(backend.objects, changed);
      },
    );
  }

  test('the same bytes with a changed kind cannot authorize a reset', () async {
    final state = await service.read();
    backend.objects['diary/a.json'] = Uint8List(1);
    expect((await service.read()).sameSnapshot(state), isTrue);
    await expectLater(
      service.reset(state, .plain),
      throwsA(isA<CloudChangedException>()),
    );
    expect(backend.objects, contains('diary/a.json'));
  });

  for (final failLease in [true, false]) {
    test(
      'enable leaves candidate private on ${failLease ? "lease failure" : "competing claim"}',
      () async {
        final state = await service.read();
        backend.beforeOp = (op, key) {
          if (failLease && key == SyncKeys.lockPath) {
            throw const SyncException('offline');
          }
          if (op == 'create' && key == keys) {
            backend.objects[key] = legacy.keyBytes;
          }
        };
        await expectLater(
          service.enable(state, password: 'new'),
          throwsA(isA<SyncException>()),
        );
        expect(await SyncKeyManager.loadDek(), isNull);
        expect(SyncKeyManager.cachedKeyfile(), isNull);
        expect(backend.objects[keys], failLease ? null : legacy.keyBytes);
        expect(backend.objects[mf], isNull);
      },
    );
  }

  test('reset preflight failure leaves cloud and local key intact', () async {
    final original = await installTestKey(dek);
    await encrypted(backend, dek);
    final before = Map.of(backend.objects);
    backend.beforeOp = (op, key) {
      if (op == 'list') throw const SyncException('offline');
    };
    await expectLater(
      service.reset(await service.read(), .rotate, password: 'new'),
      throwsA(isA<SyncException>()),
    );
    expect(await SyncKeyManager.loadDek(), dek);
    expect(SyncKeyManager.cachedKeyfile()!.toBytes(), original.toBytes());
    expect(backend.objects, before);
  });

  test(
    'a competing password write prevents cache and pending changes',
    () async {
      final old = await installTestKey(dek);
      await encrypted(backend, dek);
      final observed = await service.read();
      final other = (await SyncKeyManager.wrapDek(
        dek: dek,
        passphrase: 'third',
      )).toBytes();
      var reads = 0;
      backend.beforeOp = (op, key) {
        if (key == keys && op == 'read' && ++reads == 2) {
          backend.objects[key] = other;
        }
      };
      await expectLater(
        service.changePassword('new', observed: observed),
        throwsA(isA<SyncKeyConflictException>()),
      );
      expect(backend.objects[keys], other);
      expect(SyncKeyManager.cachedKeyfile()!.toBytes(), old.toBytes());
      expect(SyncKeyManager.pendingUploadBackends(), isEmpty);
    },
  );

  test(
    'pending replacement verifies the bytes and retries after a race',
    () async {
      await installTestKey(dek);
      await encrypted(backend, dek);
      await service.changePassword('new');
      final other = FakeRemoteBackend(backendId: 's3');
      await encrypted(other, dek);
      final competing = (await SyncKeyManager.wrapDek(
        dek: dek,
        passphrase: 'third',
      )).toBytes();
      other.beforeOp = (op, key) {
        if (op == 'read' && key == keys && other.opCount('write', keys) > 0) {
          other.objects[keys] = competing;
        }
      };
      final controller = env.container.read(syncControllerProvider.notifier);
      final outcome = await controller.run(
        service.operation,
        other,
        .pull,
        .manual,
      );
      expect(outcome.error, isA<SyncKeyConflictException>());
      expect(SyncKeyManager.pendingUploadBackends(), ['s3']);
      other.beforeOp = null;
      expect(
        (await controller.run(service.operation, other, .pull, .manual)).ok,
        isTrue,
      );
      expect(await unwrap(other, 'new'), dek);
      expect(SyncKeyManager.pendingUploadBackends(), isEmpty);
    },
  );

  for (final sameKey in [true, false]) {
    test(
      'next sync propagates a password only for matching keyId (same key $sameKey)',
      () async {
        await installTestKey(dek);
        await encrypted(backend, dek);
        final other = FakeRemoteBackend(backendId: 's3');
        await encrypted(other, sameKey ? dek : List.filled(32, 5));
        final old = other.objects[keys];
        await service.changePassword('new');
        expect(await unwrap(backend, 'new'), dek);
        expect(
          SyncKeyManager.cachedKeyfile()!.toBytes(),
          backend.objects[keys],
        );
        expect(SyncKeyManager.pendingUploadBackends(), ['s3']);
        expect(other.objects[keys], old);
        if (sameKey) {
          other.objects[keys] = (await SyncKeyManager.wrapDek(
            dek: dek,
            passphrase: 'third',
          )).toBytes();
        }
        final outcome = await env.container
            .read(syncControllerProvider.notifier)
            .run(service.operation, other, .sync, .poll);
        if (sameKey) {
          expect(outcome.ok, isTrue, reason: outcome.message);
          expect(await unwrap(other, 'new'), dek);
          expect(SyncKeyManager.pendingUploadBackends(), isEmpty);
        } else {
          expect(outcome.kind, SyncOutcomeKind.paused);
          expect(other.objects[keys], old);
          expect(other.opCount('write', keys), 0);
        }
      },
    );
  }
}
