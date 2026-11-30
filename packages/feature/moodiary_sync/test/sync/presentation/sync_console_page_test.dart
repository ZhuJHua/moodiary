import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:moodiary_sync/src/application/sync_stats_controller.dart';
import 'package:mui/mui.dart';

import '../sync_test_harness.dart';

void main() {
  setUp(() async {
    KVStore.installForTesting(MemoryKVStorage());
    SecureKVStore.installForTesting(MemorySecureKVStorage());
    addTearDown(() {
      SecureKVStore.resetForTesting();
      KVStore.resetForTesting();
    });
    await LocaleSettings.setLocale(AppLocale.en);
  });

  testWidgets('renders loaded logs and dismisses the spinner', (tester) async {
    final logger = _ControlledSyncLogger();
    addTearDown(logger.dispose);
    await _pumpConsole(tester, logger);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    logger.day.complete([SyncEvent.now(level: .info, kind: .manifestRead)]);
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text(l10n.sync.kindManifestRead), findsOneWidget);
  });

  testWidgets('read failure dismisses the spinner and renders pending events', (
    tester,
  ) async {
    final logger = _ControlledSyncLogger();
    addTearDown(logger.dispose);
    await _pumpConsole(tester, logger);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    logger.log(SyncEvent.now(level: .warn, kind: .manifestWrite));
    await tester.pump();

    logger.day.completeError(StateError('read failed'));
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text(l10n.sync.kindManifestWrite), findsOneWidget);
  });

  testWidgets(
    'clear preserves live events during cleanup and settles on error',
    (tester) async {
      final logger = _ControlledSyncLogger();
      addTearDown(logger.dispose);
      await _pumpConsole(tester, logger);

      await tester.tap(find.byTooltip(l10n.sync.logClear));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text(l10n.diary.recycleClearConfirm));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      logger.log(SyncEvent.now(level: .info, kind: .manifestRead));
      await tester.pump();
      logger.clear.completeError(StateError('clear failed'));
      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text(l10n.sync.kindManifestRead), findsOneWidget);
    },
  );

  testWidgets('countdown ticks only while enabled and visible', (tester) async {
    final timers = <Timer>[];
    await runZoned(
      () async {
        final logger = SyncLogger.memory();
        addTearDown(logger.dispose);
        final router = await _pumpConsole(
          tester,
          logger,
          nextPollAt: DateTime.now().add(const Duration(minutes: 5)),
        );
        final countdown = find.textContaining(RegExp(r'^in \d+ min \d+ s$'));
        await tester.pumpAndSettle();
        expect(countdown, findsNothing);
        expect(timers, isEmpty);

        MoodiaryKVs.autoSync.set(true);
        await tester.pumpAndSettle();
        expect(countdown, findsOneWidget);
        final visibleTimer = timers.single;
        expect(visibleTimer.isActive, isTrue);
        final beforeTick = tester.widget<Text>(countdown);
        await tester.pump(const Duration(seconds: 1));
        expect(tester.widget<Text>(countdown), isNot(same(beforeTick)));

        await tester.tap(find.byTooltip(l10n.sync.pageTitle));
        await tester.pumpAndSettle();
        expect(find.text('Settings route'), findsOneWidget);
        expect(visibleTimer.isActive, isFalse);
        await tester.pump(const Duration(seconds: 2));
        expect(timers, [visibleTimer]);

        router.pop();
        await tester.pumpAndSettle();
        expect(countdown, findsOneWidget);
        final resumedTimer = timers.last;
        expect(timers, hasLength(2));
        expect(resumedTimer.isActive, isTrue);

        await tester.pumpWidget(const SizedBox.shrink());
        expect(resumedTimer.isActive, isFalse);
      },
      zoneSpecification: ZoneSpecification(
        createPeriodicTimer: (self, parent, zone, duration, callback) {
          final timer = parent.createPeriodicTimer(zone, duration, callback);
          if (duration == const Duration(seconds: 1)) timers.add(timer);
          return timer;
        },
      ),
    );
  });
}

Future<GoRouter> _pumpConsole(
  WidgetTester tester,
  SyncLogger logger, {
  DateTime? nextPollAt,
}) async {
  final theme = buildMuiTheme(brightness: .light);
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const SyncConsolePage()),
      GoRoute(
        path: BackupSyncRoute.path,
        builder: (_, _) => const Scaffold(body: Text('Settings route')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        activeSyncBackendProvider.overrideWithValue(FakeRemoteBackend()),
        autoSyncNextPollAtProvider.overrideWithValue(nextPollAt),
        syncLoggerProvider.overrideWithValue(logger),
        syncStatsProvider.overrideWith(
          (_) async => const SyncStats(
            localDiaries: 0,
            localCategories: 0,
            localTags: 0,
            localMedia: 0,
          ),
        ),
      ],
      child: TranslationProvider(
        child: MuiTheme(
          data: theme,
          child: MaterialApp.router(
            theme: theme,
            routerConfig: router,
            localizationsDelegates: const [
              ...GlobalMaterialLocalizations.delegates,
              GlobalMuiLocalizations.delegate,
            ],
          ),
        ),
      ),
    ),
  );
  return router;
}

class _ControlledSyncLogger extends Fake implements SyncLogger {
  final _logger = SyncLogger.memory();
  final day = Completer<List<SyncEvent>>();
  final clear = Completer<void>();

  @override
  Stream<SyncEvent> get events => _logger.events;

  @override
  void log(SyncEvent event) => _logger.log(event);

  @override
  Future<List<SyncEvent>> readDay([DateTime? day]) => this.day.future;

  @override
  Future<void> clearAll() => clear.future;

  @override
  Future<void> dispose() => _logger.dispose();
}
