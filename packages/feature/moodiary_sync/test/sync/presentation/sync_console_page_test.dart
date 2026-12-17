import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:moodiary_sync/src/application/sync_stats_controller.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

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
    expect(find.byType(MSpinner), findsOneWidget);

    logger.day.complete([SyncEvent.now(level: .info, kind: .manifestRead)]);
    await tester.pumpAndSettle();

    expect(find.byType(MSpinner), findsNothing);
    expect(find.text(l10n.sync.kindManifestRead), findsOneWidget);
  });

  testWidgets('a run without an end is marked interrupted when idle', (
    tester,
  ) async {
    final logger = _ControlledSyncLogger();
    addTearDown(logger.dispose);
    await _pumpConsole(tester, logger);
    logger.day.complete([
      SyncEvent.now(
        level: .info,
        kind: .lockAcquire,
        payload: {'owner': 'device:1'},
      ),
      SyncEvent.now(
        level: .info,
        kind: .syncStart,
        payload: {'direction': 'push'},
      ),
    ]);
    await tester.pumpAndSettle();
    expect(find.text(l10n.sync.logRunInterrupted), findsOneWidget);
  });

  testWidgets('read failure dismisses the spinner and renders pending events', (
    tester,
  ) async {
    final logger = _ControlledSyncLogger();
    addTearDown(logger.dispose);
    await _pumpConsole(tester, logger);
    expect(find.byType(MSpinner), findsOneWidget);
    logger.log(SyncEvent.now(level: .warn, kind: .manifestWrite));
    await tester.pump();

    logger.day.completeError(StateError('read failed'));
    await tester.pumpAndSettle();

    expect(find.byType(MSpinner), findsNothing);
    expect(find.text(l10n.sync.kindManifestWrite), findsOneWidget);
  });
}

Future<void> _pumpConsole(WidgetTester tester, SyncLogger logger) async {
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        activeSyncBackendProvider.overrideWithValue(FakeRemoteBackend()),
        autoSyncNextPollAtProvider.overrideWithValue(null),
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
        child: const MuiTestApp(home: SyncConsolePage()),
      ),
    ),
  );
}

class _ControlledSyncLogger extends Fake implements SyncLogger {
  final _logger = SyncLogger.memory();
  final day = Completer<List<SyncEvent>>();

  @override
  Stream<SyncEvent> get events => _logger.events;

  @override
  void log(SyncEvent event) => _logger.log(event);

  @override
  Future<List<SyncEvent>> readDay([DateTime? day]) => this.day.future;

  @override
  Future<void> dispose() => _logger.dispose();
}
