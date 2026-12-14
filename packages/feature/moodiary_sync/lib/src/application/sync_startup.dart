import 'dart:async';

import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_startup/moodiary_startup.dart';

import '../data/incremental_engine.dart';
import '../data/sync_data_providers.dart';
import 'auto_sync_watcher.dart';
import 'tombstone_gc.dart';

final syncStartupContribution = StartupContribution(
  onStorageReady: (ref) => ref.read(syncLoggerAsyncProvider.future),
  onStartWatchers: (ref) => ref.read(autoSyncWatcherProvider).start(),
  onMaintenance: (ref) {
    unawaited(purgeExpiredTombstones(ref.read(tombstoneRepositoryProvider)));
    unawaited(ref.read(syncOperationGuardProvider).tryRun(purgeSyncMediaTemp));
  },
  onDatabaseClosing: (
    name: 'autoSyncWatcher.dispose',
    run: (ref) async {
      if (ref.read(autoSyncWatcherProvider.exists)) {
        await ref.read(autoSyncWatcherProvider).dispose();
      }
    },
  ),
);
