import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:moodiary_sync/src/application/cloud_key_service.dart';
import 'package:moodiary_sync/src/application/sync_stats_controller.dart';
import 'package:moodiary_sync/src/data/cloud_state.dart';
import 'package:moodiary_sync/src/data/codec.dart';
import 'package:moodiary_sync/src/data/model/manifest.dart';
import 'package:moodiary_sync/src/data/sync_key_manager.dart';
import 'package:moodiary_sync/src/data/sync_keyfile.dart';
import 'package:moodiary_sync/src/presentation/backup/cloud_action_runner.dart';
import 'package:moodiary_sync/src/presentation/backup/cloud_status_card.dart';
import 'package:moodiary_sync/src/presentation/backup/encryption_section.dart';
import 'package:moodiary_sync/src/presentation/backup/user_key_change_flow.dart';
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
    Widget child = const SliverToBoxAdapter(),
    CloudState? status,
    FutureOr<SyncStats> Function(Ref)? stats,
  }) async {
    navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          activeSyncBackendProvider.overrideWithValue(backend),
          syncLoggerProvider.overrideWithValue(env.logger),
          syncArchiveStoresProvider.overrideWithValue(
            env.container.read(syncArchiveStoresProvider),
          ),
          syncOperationGuardProvider.overrideWithValue(env.guard),
          if (status != null)
            cloudStatusProvider.overrideWithBuild((_, _) => status),
          if (stats != null) syncStatsProvider.overrideWith(stats),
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
                return CustomScrollView(slivers: [child]);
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

  for (final (kind, hasDek, level, expected)
      in <(CloudKind, bool, MCalloutLevel, CloudAction?)>[
        (.conflict, true, .error, .unlock),
        (.locked, false, .warning, .unlock),
        (.missingKey, false, .error, .reset),
        (.downgrade, true, .warning, .enable),
        (.ambiguous, true, .warning, .enable),
        (.ambiguous, false, .warning, .unlock),
        (.enable, true, .warning, .enable),
        (.enable, false, .warning, .unlock),
        (.disable, true, .warning, .disable),
        (.disable, false, .warning, .unlock),
        (.legacy, true, .info, .upgrade),
        (.legacy, false, .info, .unlock),
        (.legacy, false, .error, .reset),
        (.upgrade, true, .warning, .upgrade),
        (.upgrade, false, .error, .reset),
        (.wipe, false, .warning, .reset),
        (.lostIndex, false, .error, .reset),
        (.invalidState, false, .error, .reset),
        (.corrupt, false, .error, .reset),
        (.update, false, .warning, null),
        (.recovery, false, .warning, null),
        (.empty, true, .info, .publishWrapper),
      ]) {
    testWidgets(
      'callout for ${kind.name}, local key $hasDek, action $expected',
      (tester) async {
        if (hasDek) await installTestKey(local);
        final state = CloudState(
          kind,
          null,
          null,
          kind == .legacy && expected == .unlock
              ? const SyncKeyfile(
                  kdfMemoryKiB: 8,
                  kdfIterations: 1,
                  kdfParallelism: 1,
                  saltB64: '',
                  wrappedDekB64: '',
                )
              : null,
          remaining: 7,
          needsLocalPassword: kind == .empty,
        );
        await mount(tester, child: const CloudStatusCard(), status: state);
        final callout = tester.widget<MCallout>(find.byType(MCallout));
        expect(callout.level, level);
        final actions = actionsFor(state, hasDek: hasDek);
        expect(actions, expected == null ? isEmpty : contains(expected));
        final label = switch (expected) {
          null => null,
          .unlock => l10n.sync.keyGuardConfirm,
          .upgrade when kind == .legacy => l10n.sync.cloudUpgradeAction,
          .enable when kind == .downgrade || kind == .ambiguous =>
            l10n.sync.cloudResolve,
          .reset => kind == .wipe ? l10n.common.retry : l10n.sync.cloudReset,
          .publishWrapper => l10n.sync.cloudSet,
          _ => l10n.sync.keyContinue,
        };
        expect(callout.actionLabel, label);
        expect(find.byType(MButton), findsNWidgets(label == null ? 0 : 1));
        if (kind == .wipe) {
          expect(callout.message, l10n.sync.cloudWipeRemaining(count: 7));
          await tap(tester, l10n.common.retry);
          expect(find.text(l10n.sync.keyResetTitle), findsOneWidget);
          await tap(tester, l10n.common.cancel);
        }
        if (label == l10n.sync.cloudResolve) {
          await tap(tester, label!);
          final downgrade = kind == .downgrade;
          expect(
            actions,
            unorderedEquals([
              CloudAction.enable,
              downgrade ? CloudAction.turnOffLocal : CloudAction.disable,
            ]),
          );
          expect(
            find.text(
              downgrade
                  ? l10n.sync.keyRemoteDecryptedTurnOff
                  : l10n.sync.cloudFinishDisable,
            ),
            findsOneWidget,
          );
          expect(
            find.text(
              downgrade
                  ? l10n.sync.keyRemoteDecryptedEncrypt
                  : l10n.sync.cloudResumeEnable,
            ),
            findsOneWidget,
          );
          navigator.currentState!.pop();
          await tester.pumpAndSettle();
        }
      },
    );
  }

  testWidgets('legacy upgrade explains the file count before starting', (
    tester,
  ) async {
    await installTestKey(local);
    final manifest = SyncManifest.empty();
    manifest.entries['d:a'] = const ManifestEntry(timeMs: 1, media: ['a', 'b']);
    manifest.entries['d:b'] = const ManifestEntry(timeMs: 2, deleted: true);
    await mount(
      tester,
      child: const CloudStatusCard(),
      status: CloudState(.legacy, null, null, null, manifest: manifest),
    );
    await tap(tester, l10n.sync.cloudUpgradeAction);
    expect(find.text(l10n.sync.cloudUpgradeIntro), findsOneWidget);
    expect(
      find.text('${l10n.sync.cloudGuide(count: 3)}\n\n${l10n.sync.cloudOther}'),
      findsOneWidget,
    );
    await tap(tester, l10n.sync.cloudLater);
    expect(backend.ops, isEmpty);
  });

  testWidgets('resume upgrade starts progress without an intro', (
    tester,
  ) async {
    await installTestKey(local);
    await mount(
      tester,
      child: const CloudStatusCard(),
      status: const CloudState(.upgrade, null, null, null),
    );
    final blocked = Completer<void>();
    backend.beforeRead = (_) => blocked.future;
    await tester.tap(find.text(l10n.sync.keyContinue));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(l10n.sync.cloudUpgradeIntro), findsNothing);
    expect(find.byType(MProgressBar), findsOneWidget);
    blocked.complete();
    await tester.pumpAndSettle();
    expect(env.guard.isBusy, isFalse);
  });

  for (final kind in [CloudKind.encrypted, CloudKind.plain, CloudKind.locked]) {
    testWidgets('encryption rows for ${kind.name}', (tester) async {
      final encrypted = kind == .encrypted;
      final file = encrypted ? await installTestKey(local) : null;
      await mount(
        tester,
        child: const EncryptionSection(),
        status: CloudState(kind, null, null, file),
      );
      final toggle = tester.widget<MSwitch>(find.byType(MSwitch));
      expect(toggle.value, encrypted);
      expect(toggle.onChanged, kind == .locked ? isNull : isNotNull);
      expect(
        find.text(l10n.sync.keyChangeAction),
        encrypted ? findsOneWidget : findsNothing,
      );
      expect(
        find.text(l10n.sync.keyResetAction),
        kind == .plain ? findsNothing : findsOneWidget,
      );
      expect(
        find.text(switch (kind) {
          .encrypted => l10n.sync.encrypted,
          .plain => l10n.sync.notEncrypted,
          _ => l10n.sync.cloudNeedsAction,
        }),
        findsOneWidget,
      );
    });
  }

  testWidgets(
    'busy keeps the callout and disables key operations without reading again',
    (tester) async {
      await SyncKeyManager.storeDek(local);
      await mount(
        tester,
        child: const SliverMainAxisGroup(
          slivers: [CloudStatusCard(), EncryptionSection()],
        ),
      );
      expect(find.text(l10n.sync.cloudWrap), findsOneWidget);
      final state = ref.read(cloudStatusProvider).value;
      backend.ops.clear();
      final operation = env.guard.tryAcquire()!;
      await tester.pump();
      await tester.pump();
      expect(ref.read(cloudStatusProvider).value, same(state));
      expect(find.text(l10n.sync.cloudWrap), findsOneWidget);
      expect(find.text(l10n.sync.cloudBusy), findsOneWidget);
      expect(tester.widget<MSwitch>(find.byType(MSwitch)).busy, isTrue);
      expect(
        tester
            .widget<MListTile>(
              find.widgetWithText(MListTile, l10n.sync.keyResetAction),
            )
            .onTap,
        isNull,
      );
      expect(backend.ops, isEmpty);
      operation.release();
      await tester.pumpAndSettle();
      expect(backend.ops, isNotEmpty);
      expect(find.text(l10n.sync.keyResetAction), findsOneWidget);
    },
  );

  Future<void> enterPasswords(
    WidgetTester tester,
    String password,
    String confirm,
  ) async {
    final inputs = find.byType(EditableText);
    await tester.enterText(inputs.first, password);
    await tester.enterText(inputs.last, confirm);
  }

  testWidgets('password sheet validates trimmed fields before saving', (
    tester,
  ) async {
    await mount(tester);
    final password = promptLocalPassword(context, change: true);
    await tester.pumpAndSettle();
    expect(find.text(l10n.sync.cloudPassword), findsOneWidget);
    await tap(tester, l10n.common.save);
    expect(find.text(l10n.sync.keyNeedPassword), findsOneWidget);
    await enterPasswords(tester, ' secret ', 'other');
    await tap(tester, l10n.common.save);
    expect(find.text(l10n.sync.keyMismatch), findsOneWidget);
    expect(find.text(l10n.sync.keyNeedPassword), findsNothing);
    await tester.enterText(find.byType(EditableText).last, 'secret');
    await tap(tester, l10n.common.save);
    expect(await password, 'secret');
  });

  for (final hasDek in [true, false]) {
    testWidgets('reset defaults and rotation, local key $hasDek', (
      tester,
    ) async {
      await mount(tester);
      final result = promptCloudReset(
        context,
        hasDek: hasDek,
        keepNeedsPassword: false,
        warnRotation: true,
      );
      await tester.pumpAndSettle();
      final group = tester.widget<RadioGroup<ResetKey>>(
        find.byType(RadioGroup<ResetKey>),
      );
      expect(group.groupValue, hasDek ? ResetKey.keep : ResetKey.rotate);
      if (hasDek) {
        expect(find.byType(MField), findsNothing);
        expect(find.text(l10n.sync.cloudRotateWarning), findsNothing);
        await tap(tester, l10n.sync.cloudRotate);
      } else {
        expect(find.text(l10n.sync.cloudLocal), findsNothing);
      }
      expect(find.byType(MField), findsNWidgets(2));
      expect(find.text(l10n.sync.cloudRotateWarning), findsOneWidget);
      final sheet = tester.widget<MSheetScaffold<CloudResetChoice>>(
        find.byType(MSheetScaffold<CloudResetChoice>),
      );
      expect(sheet.isDestructive, isTrue);
      expect(sheet.actions.last.isDestructive, isTrue);
      await enterPasswords(tester, ' abc ', 'abc');
      await tap(tester, l10n.sync.keyResetConfirm);
      expect(await result, (key: ResetKey.rotate, password: 'abc'));
    });
  }

  testWidgets('keep without a wrapper asks for a password, plain discards it', (
    tester,
  ) async {
    await mount(tester);
    final result = promptCloudReset(
      context,
      hasDek: true,
      keepNeedsPassword: true,
      warnRotation: false,
    );
    await tester.pumpAndSettle();
    await enterPasswords(tester, 'a', 'b');
    await tap(tester, l10n.sync.keyResetConfirm);
    expect(find.text(l10n.sync.keyMismatch), findsOneWidget);
    await tap(tester, l10n.sync.cloudResetPlain);
    expect(find.byType(MField), findsNothing);
    await tap(tester, l10n.sync.keyResetConfirm);
    expect(await result, (key: ResetKey.plain, password: null));
  });

  testWidgets('wrong password stays inline and unlock can be retried', (
    tester,
  ) async {
    final file = await SyncKeyManager.wrapDek(
      dek: local,
      passphrase: 'password',
    );
    backend.objects[SyncKeys.keysPath] = file.toBytes();
    await mount(tester, child: const CloudStatusCard());
    await tap(tester, l10n.sync.keyGuardConfirm);
    await tester.enterText(find.byType(EditableText), 'passwore');
    await tap(tester, l10n.sync.keyGuardConfirm);
    expect(
      tester.widget<MField>(find.byType(MField)).errorText,
      l10n.sync.errWrongKeyPassword,
    );
    expect(env.guard.isBusy, isTrue);
    await submit(tester);
    expect(find.byType(MField), findsNothing);
    expect(await SyncKeyManager.loadDek(), local);
    expect(env.guard.isBusy, isFalse);
  });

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

  testWidgets('a finished cloud action refreshes the sync overview', (
    tester,
  ) async {
    final file = await SyncKeyManager.wrapDek(
      dek: local,
      passphrase: 'password',
    );
    backend.objects[SyncKeys.keysPath] = file.toBytes();
    var reads = 0;
    await mount(
      tester,
      child: const CloudStatusCard(),
      stats: (_) {
        reads++;
        return const SyncStats(
          localDiaries: 0,
          localCategories: 0,
          localTags: 0,
          localMedia: 0,
        );
      },
    );
    ref.listenManual(syncStatsProvider, (_, _) {});
    expect(reads, 1);
    await tap(tester, l10n.sync.keyGuardConfirm);
    await submit(tester);
    expect(await SyncKeyManager.loadDek(), local);
    expect(reads, 2);
  });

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
    await tap(tester, l10n.sync.keyGuardConfirm);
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

  testWidgets('enabling encryption leaves no key on lease failure', (
    tester,
  ) async {
    await mount(tester, child: const EncryptionSection());
    await tester.tap(find.text(l10n.sync.e2eTitle));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text(l10n.sync.keyContinue));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    backend.beforeOp = (op, key) {
      if (key == SyncKeys.lockPath) throw const SyncException('offline');
    };
    expect(find.text(l10n.sync.keySetTitle), findsOneWidget);
    await enterPasswords(tester, 'abc', 'abc');
    await tap(tester, l10n.common.save);
    expect(find.text('offline'), findsOneWidget);
    expect(await SyncKeyManager.loadDek(), isNull);
    expect(SyncKeyManager.cachedKeyfile(), isNull);
    expect(env.guard.isBusy, isFalse);
  });
  testWidgets('a partial conversion can be retried or deferred', (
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
    await tap(tester, l10n.sync.cloudResolve);
    await tap(tester, l10n.sync.keyRemoteDecryptedEncrypt);
    await tap(tester, l10n.sync.keyContinue);
    expect(find.text(l10n.sync.cloudPartial(failed: 1)), findsOneWidget);
    expect(find.text(l10n.common.retry), findsOneWidget);
    expect(find.text(l10n.sync.cloudEnableTitle), findsOneWidget);
    expect(find.text(l10n.sync.keyResetAction), findsNothing);
    await tap(tester, l10n.sync.cloudLater);
    expect((await CloudStateClassifier.read(backend)).kind, CloudKind.enable);
    expect(await SyncKeyManager.loadDek(), local);
  });
}
