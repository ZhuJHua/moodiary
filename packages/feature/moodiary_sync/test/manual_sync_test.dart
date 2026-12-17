import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:moodiary_sync/src/data/codec.dart';
import 'package:moodiary_sync/src/data/model/manifest.dart';
import 'package:moodiary_sync/src/data/sync_key_manager.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

import 'sync/data/sync_key_manager_test.dart'
    show fakeDecrypt, fakeDerive, fakeEncrypt;
import 'sync/sync_test_harness.dart';

class _Backend extends Fake implements IRemoteSyncBackend {
  @override
  String? get persistentBackendId => null;
  final keyfile = Completer<Uint8List?>();
  var queriedKeyfile = false;
  Object? readinessError;

  @override
  Future<bool> isReady() async {
    if (readinessError case final error?) throw error;
    return true;
  }

  @override
  Future<Uint8List?> readObject(String key) async {
    if (key == SyncKeys.manifestPath) {
      return Uint8List.fromList([
        ...SyncCipher.magic.codeUnits,
        ...List.filled(28, 0),
      ]);
    }
    queriedKeyfile = key == SyncKeys.keysPath;
    return keyfile.future;
  }
}

class _ManualBackend extends Fake implements IRemoteSyncBackend {
  @override
  Future<List<String>> listObjects() async => [];
  Completer<Uint8List?>? manifestGate;
  final calls = <String>[];
  SyncException? manifestError;
  SyncException? keyfileError;
  Uint8List? manifestBytes;

  @override
  Future<bool> isReady() async {
    calls.add('ready');
    return true;
  }

  @override
  Future<Uint8List?> readObject(String key) async {
    calls.add('read $key');
    if (key == SyncKeys.manifestPath) {
      if (manifestGate case final gate?) return gate.future;
      if (manifestError case final error?) throw error;
      return manifestBytes;
    }
    if (key == SyncKeys.keysPath) {
      if (keyfileError case final error?) throw error;
      return null;
    }
    return null;
  }

  @override
  String? get persistentBackendId => null;
}

class _ManualController extends SyncController {
  int runs = 0;
  SyncHealth? healthAtRun;

  @override
  Future<SyncOutcome> run(
    SyncOperation operation,
    IRemoteSyncBackend backend,
    SyncDirection direction,
    SyncTrigger trigger,
  ) async {
    operation.checkActive();
    runs++;
    healthAtRun = state.health;
    return SyncOutcome(
      at: DateTime.now(),
      trigger: trigger,
      direction: direction,
      kind: .upToDate,
      elapsed: Duration.zero,
    );
  }
}

void main() {
  testWidgets(
    'manual sync respects visibility, reports a blocked cloud and skips sync',
    (tester) async {
      SecureKVStore.installForTesting(MemorySecureKVStorage());
      SyncKeyManager.resetForTest();
      addTearDown(SecureKVStore.resetForTesting);
      addTearDown(SyncKeyManager.resetForTest);
      late WidgetRef ref;
      late BuildContext context;
      final backend = _Backend();
      final controller = _ManualController();
      final navigatorKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            activeSyncBackendProvider.overrideWithValue(backend),
            syncControllerProvider.overrideWith(() => controller),
            configuredCloudBackendIdsProvider.overrideWith((_) async => {}),
          ],
          child: MuiTestApp(
            navigatorKey: navigatorKey,
            builder: (_, child) =>
                MToastHost(navigatorKey: navigatorKey, child: child!),
            home: Consumer(
              builder: (ctx, widgetRef, _) {
                context = ctx;
                ref = widgetRef;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      );
      var visible = true;
      Future<ManualSyncResult> trigger() => triggerManualSync(
        context: context,
        ref: ref,
        canPrompt: () => visible,
        isOnline: () async => true,
      );
      final guard = ref.read(syncOperationGuardProvider);
      final lock = guard.tryAcquire()!;
      expect(await trigger(), isA<ManualSyncBusy>());
      lock.release();
      visible = false;
      expect(await trigger(), isA<ManualSyncCancelled>());
      visible = true;
      final hidden = trigger();
      await tester.pump();
      expect(backend.queriedKeyfile, isTrue);
      visible = false;
      backend.keyfile.complete(null);
      await tester.pumpAndSettle();
      expect(find.text(l10n.sync.keyMissingTitle), findsNothing);
      expect(await hidden, isA<ManualSyncCancelled>());

      visible = true;
      final blocked = trigger();
      await tester.pumpAndSettle();
      expect(find.text(l10n.sync.keyMissingTitle), findsOneWidget);
      expect(await blocked, isA<ManualSyncCancelled>());
      expect(controller.runs, 0);
      expect(find.byType(EditableText), findsNothing);
      final error = StateError('offline');
      backend.readinessError = error;
      expect(
        await trigger(),
        isA<ManualSyncFailed>().having(
          (result) => result.error,
          'error',
          same(error),
        ),
      );
      expect(guard.isBusy, isFalse);
    },
  );

  testWidgets('publishes the missing wrapper before starting manual sync', (
    tester,
  ) async {
    final backend = FakeRemoteBackend();
    await setUpSyncEnv();
    addTearDown(tearDownSyncEnv);
    SyncKeyManager.deriveKey = fakeDerive;
    SyncKeyManager.aeadEncrypt = fakeEncrypt;
    SyncKeyManager.aeadDecrypt = fakeDecrypt;
    final dek = List.filled(32, 1);
    await SyncKeyManager.storeDek(dek);
    final controller = _ManualController();
    final logger = SyncLogger.memory();
    addTearDown(logger.dispose);
    late BuildContext context;
    late WidgetRef ref;
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          activeSyncBackendProvider.overrideWithValue(backend),
          syncLoggerProvider.overrideWithValue(logger),
          syncControllerProvider.overrideWith(() => controller),
        ],
        child: TranslationProvider(
          child: MuiTestApp(
            home: Consumer(
              builder: (ctx, widgetRef, _) {
                context = ctx;
                ref = widgetRef;
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );
    final result = triggerManualSync(
      context: context,
      ref: ref,
      isOnline: () async => true,
    );
    await tester.pumpAndSettle();
    expect(find.text(l10n.sync.keySetTitle), findsOneWidget);
    expect(controller.runs, 0);
    expect(ref.read(syncOperationGuardProvider).isBusy, isTrue);
    await tester.enterText(find.byType(EditableText).first, 'new password');
    await tester.enterText(find.byType(EditableText).last, 'new password');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(await result, isA<ManualSyncCompleted>());
    expect(controller.runs, 1);
    expect(ref.read(syncOperationGuardProvider).isBusy, isFalse);
    expect(
      await SyncKeyManager.unwrapDek(
        keyfile: (await readRemoteKeyfile(backend))!,
        passphrase: 'new password',
      ),
      dek,
    );
  });

  group('manual sync reachability', () {
    late WidgetRef ref;
    late BuildContext context;
    late _ManualBackend backend;
    late _ManualController controller;
    late SyncOperationGuard guard;

    Future<void> mount(WidgetTester tester) async {
      backend = _ManualBackend();
      controller = _ManualController();
      final logger = SyncLogger.memory();
      addTearDown(logger.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            activeSyncBackendProvider.overrideWithValue(backend),
            configuredCloudBackendIdsProvider.overrideWith((_) async => {}),
            syncControllerProvider.overrideWith(() => controller),
            syncLoggerProvider.overrideWithValue(logger),
            syncOnlineCheckProvider.overrideWithValue(() async => true),
          ],
          child: Consumer(
            builder: (ctx, widgetRef, _) {
              context = ctx;
              ref = widgetRef;
              return const SizedBox();
            },
          ),
        ),
      );
      guard = ref.read(syncOperationGuardProvider);
      ref.read(syncControllerProvider.notifier);
    }

    Future<ManualSyncResult> trigger({
      Future<bool> Function()? isOnline,
      Duration timeout = const Duration(seconds: 3),
    }) => triggerManualSync(
      context: context,
      ref: ref,
      isOnline: isOnline,
      unreachableProbeTimeout: timeout,
    );

    testWidgets('offline completes without a lock or backend calls', (
      tester,
    ) async {
      await mount(tester);
      final busyEvents = <bool>[];
      final subscription = guard.changes.listen(busyEvents.add);
      addTearDown(subscription.cancel);
      final start = tester.binding.clock.now();
      expect(
        await trigger(isOnline: () async => false),
        isA<ManualSyncUnreachable>(),
      );
      expect(tester.binding.clock.now(), start);
      expect(busyEvents, isEmpty);
      expect(backend.calls, isEmpty);
      expect(controller.runs, 0);
      expect(ref.read(syncControllerProvider).health, SyncHealth.unreachable);
    });

    testWidgets('unreachable retry times out on manifest GET without HEAD', (
      tester,
    ) async {
      await mount(tester);
      controller.markUnreachable();
      final gate = backend.manifestGate = Completer<Uint8List?>();
      const timeout = Duration(milliseconds: 30);
      ManualSyncResult? result;
      final pending = trigger(timeout: timeout).then((value) => result = value);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 29));
      expect(result, isNull);
      expect(guard.isBusy, isTrue);
      await tester.pump(const Duration(milliseconds: 1));
      expect(await pending, isA<ManualSyncUnreachable>());
      expect(guard.isBusy, isFalse);
      gate.complete(null);
      await tester.pump();
      expect(backend.calls, ['ready', 'read ${SyncKeys.manifestPath}']);
      expect(controller.runs, 0);
      expect(ref.read(syncControllerProvider).health, SyncHealth.unreachable);
    });

    testWidgets(
      'unreachable retry recovers through manifest GET without HEAD',
      (tester) async {
        SecureKVStore.installForTesting(MemorySecureKVStorage());
        addTearDown(SecureKVStore.resetForTesting);
        await mount(tester);
        controller.markUnreachable();
        expect(await trigger(), isA<ManualSyncCompleted>());
        expect(backend.calls, [
          'ready',
          'read ${SyncKeys.manifestPath}',
          'read ${SyncKeys.keysPath}',
        ]);
        expect(controller.runs, 1);
      },
    );

    testWidgets('a manifest network error stops after one read', (
      tester,
    ) async {
      await mount(tester);
      backend.manifestError = const SyncException('offline', kind: .network);
      expect(await trigger(), isA<ManualSyncUnreachable>());
      expect(backend.calls, ['ready', 'read ${SyncKeys.manifestPath}']);
      expect(controller.runs, 0);
      expect(guard.isBusy, isFalse);
      expect(ref.read(syncControllerProvider).health, SyncHealth.unreachable);
    });

    testWidgets(
      'a keyfile network error reports unreachable and updates health',
      (tester) async {
        SecureKVStore.installForTesting(MemorySecureKVStorage());
        SyncKeyManager.resetForTest();
        addTearDown(SecureKVStore.resetForTesting);
        addTearDown(SyncKeyManager.resetForTest);
        await mount(tester);
        backend.manifestBytes = Uint8List.fromList([
          ...SyncCipher.magic.codeUnits,
          0,
        ]);
        backend.keyfileError = const SyncException('offline', kind: .network);
        expect(await trigger(), isA<ManualSyncUnreachable>());
        expect(controller.runs, 0);
        expect(ref.read(syncControllerProvider).health, SyncHealth.unreachable);
      },
    );
  });
}
