import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_sync/moodiary_sync.dart';

class _Watcher extends Fake implements AutoSyncWatcher {
  int starts = 0;
  int disposals = 0;

  @override
  void start() => starts++;

  @override
  Future<void> dispose() async => disposals++;
}

class _Tombstones extends Fake implements TombstoneRepository {
  final purged = Completer<void>();

  @override
  Future<int> purgeExpired({
    Duration retention = TombstoneRepository.defaultRetention,
    DateTime? now,
  }) async {
    purged.complete();
    return 0;
  }
}

void main() {
  final sync = syncStartupContribution;

  test('storage readiness waits for the sync logger', () async {
    final logger = Completer<SyncLogger>();
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [syncLoggerAsyncProvider.overrideWith((_) => logger.future)],
    );
    final ref = container.read(Provider<Ref>((ref) => ref));
    final ready = sync.onStorageReady!(ref);
    logger.completeError(StateError('logger unavailable'));
    await expectLater(ready, throwsStateError);
  });

  test('database fallback disposes only an existing sync watcher', () async {
    final watcher = _Watcher();
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [autoSyncWatcherProvider.overrideWith((_) => watcher)],
    );
    final ref = container.read(Provider<Ref>((ref) => ref));
    final closing = sync.onDatabaseClosing!;
    expect(closing.name, 'autoSyncWatcher.dispose');
    await closing.run(ref);
    expect(ref.read(autoSyncWatcherProvider.exists), isFalse);
    expect(watcher.disposals, 0);
    sync.onStartWatchers!(ref);
    expect(watcher.starts, 1);
    await closing.run(ref);
    expect(watcher.disposals, 1);
  });

  for (final busy in [false, true]) {
    test(
      'maintenance purges tombstones and protects active media (busy=$busy)',
      () async {
        final cache = Directory.systemTemp.createTempSync('sync-startup-');
        addTearDown(() => cache.delete(recursive: true));
        PlatformService.get().applicationCachePath = cache.path;
        addTearDown(PlatformService.resetForTesting);
        final file = File('${cache.path}/sync-media/staged.bin')
          ..createSync(recursive: true);
        final tombstones = _Tombstones();
        final container = ProviderContainer.test(
          retry: (_, _) => null,
          overrides: [
            tombstoneRepositoryProvider.overrideWithValue(tombstones),
            configuredCloudBackendIdsProvider.overrideWith(
              (_) async => const <String>{},
            ),
          ],
        );
        final ref = container.read(Provider<Ref>((ref) => ref));
        final guard = container.read(syncOperationGuardProvider);
        final operation = busy ? guard.tryAcquire()! : null;
        if (operation != null) addTearDown(operation.release);
        final idle = busy ? null : guard.changes.firstWhere((busy) => !busy);
        sync.onMaintenance!(ref);
        await tombstones.purged.future;
        await idle;
        expect(file.existsSync(), busy);
      },
    );
  }
}
