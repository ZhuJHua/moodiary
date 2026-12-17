import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:moodiary_sync/src/application/cloud_key_service.dart';
import 'package:moodiary_sync/src/application/user_key_controller.dart';
import 'package:moodiary_sync/src/data/cloud_state.dart';
import 'package:moodiary_sync/src/data/codec.dart';
import 'package:moodiary_sync/src/data/model/manifest.dart';
import 'package:moodiary_sync/src/data/sync_key_manager.dart';
import 'package:moodiary_sync/src/presentation/widget/cloud_action_runner.dart';
import 'package:moodiary_sync/src/presentation/widget/cloud_status_card.dart';
import 'package:moodiary_sync/src/presentation/widget/user_key_tile.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

import '../data/sync_key_manager_test.dart'
    show fakeDerive, fakeEncrypt, fakeDecrypt;
import '../sync_test_harness.dart';

void main() {
  late FakeRemoteBackend backend;
  late SyncTestEnv env;
  late BuildContext context;
  late WidgetRef ref;
  late GlobalKey<NavigatorState> navigator;
  final local = List.filled(32, 1);
  setUp(() async {
    await LocaleSettings.setLocale(AppLocale.zh);
    backend = FakeRemoteBackend();
    env = await setUpSyncEnv(activeBackend: backend);
    SyncKeyManager.deriveKey = fakeDerive;
    SyncKeyManager.aeadEncrypt = fakeEncrypt;
    SyncKeyManager.aeadDecrypt = fakeDecrypt;
  });
  tearDown(tearDownSyncEnv);

  Future<void> mount(
    WidgetTester tester, {
    Widget child = const SizedBox(),
    CloudState? status,
  }) async {
    navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeSyncBackendProvider.overrideWithValue(backend),
          syncLoggerProvider.overrideWithValue(env.logger),
          syncOperationGuardProvider.overrideWithValue(env.guard),
          if (status != null)
            cloudStatusProvider.overrideWith((_) async => status),
        ],
        child: TranslationProvider(
          child: MuiTestApp(
            navigatorKey: navigator,
            builder: (_, child) =>
                MToastHost(navigatorKey: navigator, child: child!),
            home: Consumer(
              builder: (ctx, r, _) {
                context = ctx;
                ref = r;
                return Center(child: child);
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.enterText(find.byType(EditableText), 'password');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  for (final (kind, hasDek) in [
    (CloudKind.legacy, true),
    (CloudKind.conflict, true),
    (CloudKind.locked, false),
    (CloudKind.wipe, false),
    (CloudKind.downgrade, true),
    (CloudKind.recovery, false),
    (CloudKind.update, false),
  ]) {
    testWidgets('cloud card offers the actions for ${kind.name}', (
      tester,
    ) async {
      if (hasDek) await installTestKey(local);
      final manifest = SyncManifest.empty();
      manifest.entries['d:a'] = const ManifestEntry(
        timeMs: 1,
        media: ['a', 'b'],
      );
      manifest.entries['d:b'] = const ManifestEntry(timeMs: 2, deleted: true);
      final state = CloudState(
        kind,
        null,
        null,
        null,
        manifest: manifest,
        remaining: 7,
      );
      await mount(tester, child: const CloudStatusCard(), status: state);
      expect(find.text(state.message), findsOneWidget);
      final labels = <CloudAction, String>{
        .unlock: hasDek ? l10n.sync.cloudAdopt : l10n.sync.keyUnlockAction,
        .upgrade: l10n.sync.cloudStart,
        .reset: kind == .wipe ? l10n.sync.cloudRetry : l10n.sync.keyResetAction,
        .enable: l10n.sync.keyRemoteDecryptedEncrypt,
        .turnOffLocal: l10n.sync.keyRemoteDecryptedTurnOff,
      };
      final buttons = tester.widgetList<MButton>(find.byType(MButton));
      expect(
        buttons.map((b) => b.label),
        unorderedEquals(
          actionsFor(state, hasDek: hasDek).map((a) => labels[a]),
        ),
      );
      if (kind == .legacy) {
        await tap(tester, l10n.sync.cloudStart);
        expect(
          find.textContaining(l10n.sync.cloudGuide(count: 3)),
          findsOneWidget,
        );
        await tap(tester, l10n.sync.cloudLater);
        expect(backend.ops, isEmpty);
      }
    });
  }

  for (final action in [CloudAction.disable, CloudAction.reset]) {
    testWidgets(
      '${action.name} requires destructive confirmation and app authentication',
      (tester) async {
        final hasher = AppLockPin.hasher;
        AppLockPin.hasher = (pin) async => 'hash';
        addTearDown(() async {
          AppLockPin.hasher = hasher;
          await AppLockPin.clear();
        });
        await AppLockPin.set('123456');
        await installTestKey(local);
        final state = await CloudStateClassifier.read(backend);
        backend.ops.clear();
        await mount(tester);
        for (final confirm in [false, true]) {
          final result = runCloudAction(context, ref, state, action);
          await tester.pumpAndSettle();
          expect(env.guard.isBusy, isTrue);
          if (action == .reset) {
            expect(find.text(l10n.sync.cloudRotate), findsOneWidget);
            expect(find.text(l10n.sync.cloudResetPlain), findsOneWidget);
            await tap(tester, l10n.sync.cloudLocal);
          }
          expect(
            find.text(
              action == .reset
                  ? l10n.sync.keyResetMessage
                  : l10n.sync.keyDecryptMessage,
            ),
            findsOneWidget,
          );
          if (confirm) {
            await tap(
              tester,
              action == .reset
                  ? l10n.sync.keyResetConfirm
                  : l10n.sync.keyContinue,
            );
            expect(find.text(l10n.lock.authSubtitle), findsOneWidget);
          }
          navigator.currentState!.pop();
          await tester.pumpAndSettle();
          expect(await result, isFalse);
          expect(env.guard.isBusy, isFalse);
          expect(backend.ops, isEmpty);
          expect(await SyncKeyManager.loadDek(), local);
        }
      },
    );
  }

  testWidgets('a spliced key routes unlock to the refreshed conflict actions', (
    tester,
  ) async {
    final cached = await installTestKey(local);
    final other = List.filled(32, 2);
    final file = await SyncKeyManager.wrapDek(
      dek: other,
      passphrase: 'password',
    );
    backend.objects[SyncKeys.keysPath] = utf8.encode(
      jsonEncode({...file.toJson(), 'keyId': cached.keyId}),
    );
    backend.objects[SyncKeys.manifestPath] = await SyncCipher.withKey(other)
        .encode(SyncKeys.manifestPath, SyncManifest.empty().toJson());
    await mount(tester, child: const CloudStatusCard());
    await tap(tester, l10n.sync.cloudAdopt);
    final reads = backend.opCount('read');
    await submit(tester);
    expect(backend.opCount('read'), greaterThan(reads));
    expect(find.text(l10n.sync.errKeyConflict), findsOneWidget);
    expect(find.text(l10n.sync.cloudAdopt), findsOneWidget);
    expect(find.text(l10n.sync.keyResetAction), findsOneWidget);
    expect(find.text(l10n.sync.errWrongKeyPassword), findsNothing);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(await SyncKeyManager.loadDek(), local);
    expect(env.guard.isBusy, isFalse);
  });

  testWidgets('enable through key management leaves no key on lease failure', (
    tester,
  ) async {
    await mount(tester, child: const UserKeyTile());
    await tester.tap(find.byType(MIconButton));
    await tester.pumpAndSettle();
    expect(find.text(l10n.sync.cloudRotate), findsNothing);
    expect(find.text(l10n.sync.keyTurnOff), findsNothing);
    await tap(tester, l10n.sync.keyEnableAction);
    await tap(tester, l10n.sync.keyContinue);
    backend.beforeOp = (op, key) {
      if (key == SyncKeys.lockPath) throw const SyncException('offline');
    };
    await submit(tester);
    expect(find.text('offline'), findsOneWidget);
    expect(await SyncKeyManager.loadDek(), isNull);
    expect(SyncKeyManager.cachedKeyfile(), isNull);
    expect(env.guard.isBusy, isFalse);
  });
  testWidgets('a partial conversion offers retry or a confirmed reset', (
    tester,
  ) async {
    await installTestKey(local);
    backend.objects[SyncKeys.manifestPath] = await SyncCipher.plaintext.encode(
      SyncKeys.manifestPath,
      {
        'version': 4,
        'entries': {
          'd:missing': {'t': 1},
        },
      },
    );
    await mount(tester, child: const CloudStatusCard());
    await tap(tester, l10n.sync.keyRemoteDecryptedEncrypt);
    await tap(tester, l10n.sync.keyContinue);
    expect(find.text(l10n.sync.keyEncryptPartial(failed: 1)), findsOneWidget);
    expect(find.text(l10n.common.retry), findsOneWidget);
    await tap(tester, l10n.sync.keyResetAction);
    await tap(tester, l10n.sync.cloudLocal);
    expect(find.text(l10n.sync.keyResetMessage), findsOneWidget);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect((await CloudStateClassifier.read(backend)).kind, CloudKind.enable);
    expect(await SyncKeyManager.loadDek(), local);
  });
}
