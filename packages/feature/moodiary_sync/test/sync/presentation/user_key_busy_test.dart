import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:moodiary_sync/src/data/codec.dart';
import 'package:moodiary_sync/src/data/model/manifest.dart';
import 'package:moodiary_sync/src/data/sync_key_manager.dart';
import 'package:moodiary_sync/src/presentation/widget/sync_key_guard.dart';
import 'package:moodiary_sync/src/presentation/widget/user_key_tile.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

import '../data/sync_key_manager_test.dart'
    show fakeDerive, fakeEncrypt, fakeDecrypt;
import '../sync_test_harness.dart';

void main() {
  setUp(() async {
    KVStore.installForTesting(MemoryKVStorage());
    SecureKVStore.installForTesting(MemorySecureKVStorage());
    addTearDown(() {
      SecureKVStore.resetForTesting();
      KVStore.resetForTesting();
    });
    await LocaleSettings.setLocale(AppLocale.zh);
  });

  Future<({Future<bool?> ready, GlobalKey<NavigatorState> navigator})>
  openGuard(
    WidgetTester tester,
    SyncTestEnv env,
    FakeRemoteBackend backend,
  ) async {
    late BuildContext context;
    late WidgetRef ref;
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: env.container,
        child: TranslationProvider(
          child: MuiTestApp(
            navigatorKey: navigatorKey,
            builder: (_, child) =>
                MToastHost(navigatorKey: navigatorKey, child: child!),
            home: Consumer(
              builder: (ctx, r, _) {
                context = ctx;
                ref = r;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      ),
    );
    final ready = env.guard.tryWithOperation(
      (operation) => ensureSyncKeyReady(
        operation: operation,
        context: context,
        ref: ref,
        backend: backend,
      ),
    );
    return (ready: ready, navigator: navigatorKey);
  }

  testWidgets('corrupt cloud without a local key explains the reset', (
    tester,
  ) async {
    final backend = FakeRemoteBackend();
    final env = await setUpSyncEnv(activeBackend: backend);
    addTearDown(tearDownSyncEnv);
    backend.objects[SyncKeys.manifestPath] = await SyncCipher.plaintext.encode(
      SyncKeys.manifestPath,
      {'version': 4},
    );
    final guard = await openGuard(tester, env, backend);
    await tester.pumpAndSettle();
    expect(find.text(l10n.sync.errManifestCorrupt), findsOneWidget);
    guard.navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(await guard.ready, isFalse);
    expect(backend.opCount('write'), 0);
  });

  testWidgets('failed conversion offers to reset with the local key', (
    tester,
  ) async {
    final backend = FakeRemoteBackend();
    final env = await setUpSyncEnv(activeBackend: backend);
    addTearDown(tearDownSyncEnv);
    final key = List.filled(32, 1);
    await installTestKey(key);
    backend.objects[SyncKeys.manifestPath] = await SyncCipher.plaintext.encode(
      SyncKeys.manifestPath,
      {
        'version': 4,
        'entries': {
          'd:a': {'t': 1},
        },
      },
    );
    final guard = await openGuard(tester, env, backend);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.sync.keyRemoteDecryptedEncrypt));
    await tester.pumpAndSettle();
    expect(find.text(l10n.sync.keyEncryptPartial(failed: 1)), findsOneWidget);
    expect(find.text(l10n.sync.cloudLocal), findsOneWidget);
    expect(find.text(l10n.sync.cloudRotate), findsOneWidget);
    guard.navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(await guard.ready, isFalse);
    expect(await SyncKeyManager.loadDek(), key);
  });
  for (final scenario in ['empty', 'missing keyfile', 'changed manifest']) {
    testWidgets('publish a password wrapper for an existing DEK: $scenario', (
      tester,
    ) async {
      final backend = FakeRemoteBackend();
      final env = await setUpSyncEnv(activeBackend: backend);
      addTearDown(tearDownSyncEnv);
      SyncKeyManager.deriveKey = fakeDerive;
      SyncKeyManager.aeadEncrypt = fakeEncrypt;
      SyncKeyManager.aeadDecrypt = fakeDecrypt;
      final key = List.filled(32, 1);
      await SyncKeyManager.storeDek(key);
      final manifest = await SyncCipher.withKey(key)
          .encode(SyncKeys.manifestPath, SyncManifest.empty().toJson());
      if (scenario == 'missing keyfile') {
        backend.objects[SyncKeys.manifestPath] = manifest;
        final storage = SecureKVStore.instance as MemorySecureKVStorage;
        storage.failingReads.add(MoodiarySecureKVs.s3Option.name);
        expect(await env.configuredBackends(), contains('!'));
      }
      final guard = await openGuard(tester, env, backend);
      await tester.pumpAndSettle();
      expect(find.text(l10n.sync.cloudWrap), findsOneWidget);
      final changed = scenario == 'changed manifest';
      if (changed) backend.objects[SyncKeys.manifestPath] = manifest;
      final checked = expectLater(
        guard.ready,
        changed ? throwsA(isA<SyncException>()) : completion(isTrue),
      );
      await tester.enterText(find.byType(EditableText), 'new password');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await checked;
      expect(await SyncKeyManager.loadDek(), key);
      final published = await SyncKeyManager.readRemoteKeyfile(backend);
      if (changed) {
        expect(published, isNull);
        expect(SyncKeyManager.cachedKeyfile(), isNull);
      } else {
        expect(
          await SyncKeyManager.unwrapDek(
            keyfile: published!,
            passphrase: 'new password',
          ),
          key,
        );
        expect(SyncKeyManager.cachedKeyfile()!.toBytes(), published.toBytes());
      }
    });
  }
  for (final scenario in [
    'cancel',
    'adopt',
    'foreign manifest',
    'spliced key',
    'replaced envelope',
  ]) {
    testWidgets('cloud key conflict: $scenario', (tester) async {
      final backend = FakeRemoteBackend();
      final env = await setUpSyncEnv(activeBackend: backend);
      addTearDown(tearDownSyncEnv);
      SyncKeyManager.deriveKey = fakeDerive;
      SyncKeyManager.aeadEncrypt = fakeEncrypt;
      SyncKeyManager.aeadDecrypt = fakeDecrypt;
      final local = List.filled(32, 1), remote = List.filled(32, 2);
      await installTestKey(local);
      final file = await SyncKeyManager.wrapDek(
        dek: remote,
        passphrase: 'password',
      );
      if (scenario == 'spliced key') {
        file.toJson()['keyId'] = await SyncKeyManager.keyId(List.filled(32, 3));
      }
      backend.objects[SyncKeys.keysPath] = file.toBytes();
      backend.objects[SyncKeys.manifestPath] = await SyncCipher.withKey(
        scenario == 'foreign manifest' ? List.filled(32, 3) : remote,
      ).encode(SyncKeys.manifestPath, SyncManifest.empty().toJson());
      final (ready: ready, navigator: navigatorKey) = await openGuard(
        tester,
        env,
        backend,
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.sync.cloudAdopt), findsOneWidget);
      expect(find.text(l10n.sync.cloudLocal), findsOneWidget);
      if (scenario == 'cancel') {
        navigatorKey.currentState!.pop();
      } else {
        await tester.tap(find.text(l10n.sync.cloudAdopt));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(EditableText), 'password');
        if (scenario == 'replaced envelope') {
          backend.objects[SyncKeys.keysPath] = (await SyncKeyManager.wrapDek(
            dek: remote,
            passphrase: 'new password',
          )).toBytes();
        }
        await tester.tap(find.text(l10n.sync.keyGuardConfirm));
        await tester.pumpAndSettle();
        if (scenario == 'replaced envelope') {
          expect(find.text(l10n.sync.cloudAdopt), findsOneWidget);
          navigatorKey.currentState!.pop();
        } else if (scenario != 'adopt') {
          expect(find.byType(EditableText), findsNothing);
          expect(find.text(l10n.sync.cloudRotate), findsOneWidget);
          expect(find.text(l10n.sync.cloudLocal), findsOneWidget);
          navigatorKey.currentState!.pop();
        }
      }
      await tester.pumpAndSettle();
      expect(await ready, scenario == 'adopt');
      expect(
        await SyncKeyManager.loadDek(),
        scenario == 'adopt' ? remote : local,
      );
      expect(backend.opCount('write'), 0);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });
  }
  testWidgets(
    'submit and remove keep the key sheet open while a poll holds the guard',
    (tester) async {
      final backend = FakeRemoteBackend();
      final pollLock = Completer<void>();
      late WidgetRef capturedRef;
      late BuildContext capturedContext;

      final navigatorKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [activeSyncBackendProvider.overrideWithValue(backend)],
          child: TranslationProvider(
            child: MuiTestApp(
              locale: const Locale('zh'),
              navigatorKey: navigatorKey,
              builder: (_, child) =>
                  MToastHost(navigatorKey: navigatorKey, child: child!),
              home: MScaffold(
                body: Consumer(
                  builder: (context, ref, _) {
                    capturedContext = context;
                    capturedRef = ref;
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      unawaited(
        showUserKeySheet(
          capturedContext,
          capturedRef,
          UserKeySheetMode.on,
          backend,
        ),
      );
      await tester.pumpAndSettle();

      // Background poll acquires the guard while the user is typing.
      final holdPoll = capturedRef
          .read(syncOperationGuardProvider)
          .tryRun(() => pollLock.future);
      expect(capturedRef.read(syncOperationGuardProvider).isBusy, isTrue);

      final fields = find.byType(EditableText);
      expect(fields, findsNWidgets(2));
      await tester.enterText(fields.at(0), 'new-passphrase');
      await tester.enterText(fields.at(1), 'new-passphrase');
      await tester.tap(find.text(l10n.sync.keyChangeAction));
      await tester.pump();

      // Sheet stays open with user's typed text intact instead of silently discarding.
      expect(find.byType(EditableText), findsNWidgets(2));
      expect(
        tester.widget<EditableText>(fields.at(0)).controller.text,
        'new-passphrase',
      );

      // Remove also refuses to dismiss while busy.
      await tester.tap(find.text(l10n.sync.keyTurnOff));
      await tester.pump();
      expect(find.byType(EditableText), findsNWidgets(2));
      expect(find.text(l10n.sync.statusRunning), findsWidgets);

      pollLock.complete();
      await holdPoll;
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    },
  );
}
