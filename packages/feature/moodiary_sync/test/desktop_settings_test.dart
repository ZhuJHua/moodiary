import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:moodiary_sync/src/application/sync_stats_controller.dart';
import 'package:moodiary_sync/src/data/sync_keyfile.dart';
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

class _LocalAssistant extends Fake implements AssistantBackend {}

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
    CloudState? cloudState,
    bool? hasDek,
    bool? ready,
    _Log? log,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(640, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        retry: (_, _) => null,
        overrides: [
          syncControllerProvider.overrideWithBuild((ref, notifier) => status),
          syncBackendReadyProvider.overrideWith(
            (_) async => ready ?? status.isRunning,
          ),
          syncOperationBusyProvider.overrideWith((_) => status.isRunning),
          if (cloudState != null)
            cloudStatusProvider.overrideWithBuild((_, _) => cloudState),
          if (hasDek != null)
            hasLocalDekProvider.overrideWith((_) async => hasDek),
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
      expect(find.text(l10n.sync.testConnection), findsNothing);
      await tester.tap(
        find.text(l10n.sync.methodConfig(name: SyncProviderType.webdav.label)),
      );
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
          direction: .sync,
          startedAt: DateTime.now(),
          backendName: 'WebDAV',
        ),
      ),
    );
    expect(find.text(l10n.sync.statusSyncing), findsOneWidget);
    expect(
      tester
          .widget<MButton>(find.widgetWithText(MButton, l10n.sync.stop))
          .onPressed,
      isNotNull,
    );
    expect(
      tester
          .widget<MButton>(find.widgetWithText(MButton, l10n.sync.test))
          .onPressed,
      isNull,
    );
  });

  testWidgets(
    'desktop encryption section exposes switch, change password and reset for encrypted cloud',
    (tester) async {
      const envelope = SyncKeyfile(
        version: 2,
        keyId: 'k1',
        kdfMemoryKiB: 8,
        kdfIterations: 1,
        kdfParallelism: 1,
        saltB64: '',
        wrappedDekB64: '',
      );
      await mount(
        tester,
        const DesktopBackupSyncPage(),
        ready: true,
        hasDek: true,
        cloudState: const CloudState(.encrypted, null, null, envelope),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.sync.encrypted), findsOneWidget);
      expect(find.text(l10n.sync.keyChangeAction), findsWidgets);
      expect(find.text(l10n.sync.keyResetAction), findsWidgets);
      expect(find.byType(MCallout), findsNothing);
    },
  );

  testWidgets(
    'desktop sync page surfaces top callout and disables switch for locked or missing-key cloud',
    (tester) async {
      for (final (kind, expectedTitle) in [
        (CloudKind.locked, l10n.sync.keyGuardTitle),
        (CloudKind.missingKey, l10n.sync.keyMissingTitle),
      ]) {
        await mount(
          tester,
          const DesktopBackupSyncPage(),
          ready: true,
          hasDek: false,
          cloudState: CloudState(kind, null, null, null),
        );
        await tester.pumpAndSettle();
        expect(find.byType(MCallout), findsOneWidget);
        expect(find.text(expectedTitle), findsOneWidget);
        expect(find.text(l10n.sync.keyResetAction), findsWidgets);
      }
    },
  );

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

  testWidgets('desktop storage page shows local models separately from other', (
    tester,
  ) async {
    final report = StorageReport(
      bytes: {
        for (final area in StorageArea.values) area: 0,
        StorageArea.model: 2 * 1024 * 1024 * 1024,
        StorageArea.other: 5 * 1024 * 1024,
      },
      done: StorageArea.values.toSet(),
      area: StorageArea.cache,
      files: 2,
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 720);
    addTearDown(tester.view.reset);
    for (final supported in [false, true]) {
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey(supported),
          retry: (_, _) => null,
          overrides: [
            syncOperationBusyProvider.overrideWith((_) => false),
            storageReportProvider.overrideWith((_) => Stream.value(report)),
            localAssistantProvider.overrideWithValue(
              supported ? _LocalAssistant() : null,
            ),
          ],
          child: TranslationProvider(
            child: const MuiTestApp(
              density: MuiDensity.pointer(),
              home: DesktopStoragePage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.storage.model), findsOneWidget);
      expect(find.text(l10n.storage.other), findsOneWidget);
      expect(
        find.ancestor(
          of: find.text(l10n.storage.model),
          matching: find.byType(MInkWell),
        ),
        supported ? findsOneWidget : findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(GridView),
          matching: find.byIcon(LucideIcons.chevronRight),
        ),
        findsNWidgets(supported ? 2 : 1),
      );
    }
  });
}
