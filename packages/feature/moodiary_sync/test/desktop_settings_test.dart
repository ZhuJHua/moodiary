import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:moodiary_sync/src/application/sync_stats_controller.dart';
import 'package:moodiary_sync/src/presentation/widget/user_key_tile.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _Log extends Fake implements SyncLogger {
  bool cleared = false;
  @override
  Stream<SyncEvent> get events => const Stream.empty();
  @override
  Future<List<SyncEvent>> readDay([DateTime? day]) async => [
    SyncEvent.now(level: .info, kind: .manifestRead),
    SyncEvent.now(level: .error, kind: .error),
  ];
  @override
  Future<void> clearAll() async {
    cleared = true;
  }
}

void main() {
  setUpAll(setupPluralResolvers);
  setUp(() {
    KVStore.installForTesting(MemoryKVStorage());
    SecureKVStore.installForTesting(MemorySecureKVStorage());
    addTearDown(KVStore.resetForTesting);
    addTearDown(SecureKVStore.resetForTesting);
  });
  Future<void> mount(
    WidgetTester tester,
    Widget child, {
    SyncStatus status = const SyncStatus(),
    _Log? log,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(480, 480);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          syncControllerProvider.overrideWithBuild((ref, notifier) => status),
          syncBackendReadyProvider.overrideWith((_) async => status.isRunning),
          syncOperationBusyProvider.overrideWith((_) => status.isRunning),
          if (log != null) syncLoggerProvider.overrideWithValue(log),
          syncStatsProvider.overrideWith(
            (_) async => const SyncStats(
              localDiaries: 1,
              localCategories: 0,
              localTags: 0,
              localMedia: 0,
              remoteDiaries: 42,
            ),
          ),
        ],
        child: TranslationProvider(
          child: MuiTestApp(density: const MuiDensity.pointer(), home: child),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets(
    'unconfigured destination disables sync and opens guarded configuration',
    (tester) async {
      await mount(tester, const DesktopBackupSyncPage());
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<MButton>(find.widgetWithText(MButton, l10n.sync.syncNow))
            .onPressed,
        isNull,
      );
      await tester.tap(find.text(l10n.desktop.syncConfigureNow));
      await tester.pumpAndSettle();
      expect(find.byType(MField), findsWidgets);
    },
  );
  testWidgets('running state exposes stop and disables connection testing', (
    tester,
  ) async {
    await mount(
      tester,
      const DesktopBackupSyncPage(),
      status: SyncStatus(
        running: SyncActivity(
          trigger: .manual,
          direction: .sync,
          startedAt: DateTime.now(),
          backendName: 'WebDAV',
        ),
      ),
    );
    expect(find.byType(MProgressBar), findsOneWidget);
    expect(
      tester
          .widget<MButton>(find.widgetWithText(MButton, l10n.sync.stop))
          .onPressed,
      isNotNull,
    );
    expect(
      tester
          .widget<MButton>(
            find.widgetWithText(MButton, l10n.sync.testConnection),
          )
          .onPressed,
      isNull,
    );
  });
  for (final mode in UserKeySheetMode.values) {
    testWidgets(
      'desktop encryption sheet exposes the actions for ${mode.name}',
      (tester) async {
        await mount(
          tester,
          Consumer(
            builder: (context, ref, _) => MButton(
              label: 'Open',
              onPressed: () => showUserKeySheet(
                context,
                ref,
                mode,
                ref.read(activeSyncBackendProvider),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        final t = l10n.sync;
        final locked =
            mode == UserKeySheetMode.locked ||
            mode == UserKeySheetMode.keyfileMissing;
        expect(find.byType(MField), findsNWidgets(locked ? 0 : 2));
        expect(
          find.text(t.keyUnlockAction),
          mode == UserKeySheetMode.locked ? findsOneWidget : findsNothing,
        );
        expect(
          find.text(t.keyForgotReset),
          locked ? findsOneWidget : findsNothing,
        );
        expect(
          find.text(t.keyTurnOff),
          mode == UserKeySheetMode.on ? findsOneWidget : findsNothing,
        );
        if (mode == UserKeySheetMode.off) {
          await tester.tap(find.text(t.keyEnableAction));
          await tester.pumpAndSettle();
          expect(find.text(t.keyNeedPassword), findsOneWidget);
        }
      },
    );
  }
  testWidgets('remote counts, problem filtering and confirmed log clear', (
    tester,
  ) async {
    final log = _Log();
    await mount(tester, const DesktopSyncLogPage(), log: log);
    await tester.pumpAndSettle();
    expect(find.text('42'), findsOneWidget);
    expect(find.textContaining(l10n.sync.encrypted), findsNothing);
    expect(find.text(l10n.sync.kindManifestRead), findsOneWidget);
    await tester.tap(find.text(l10n.sync.logFilterProblems));
    await tester.pumpAndSettle();
    expect(find.text(l10n.sync.kindManifestRead), findsNothing);
    expect(find.text(l10n.sync.kindError), findsOneWidget);
    await tester.tap(find.text(l10n.sync.logClear));
    await tester.pumpAndSettle();
    expect(log.cleared, isFalse);
    await tester.tap(find.text(l10n.diary.recycleClearConfirm));
    await tester.pumpAndSettle();
    expect(log.cleared, isTrue);
    expect(find.text(l10n.sync.logEmpty), findsOneWidget);
  });
}
