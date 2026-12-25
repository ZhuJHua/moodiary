import 'dart:async';

import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sqlite3_vec/sqlite3_vec.dart';

import 'models/model_store.dart';
import 'search/semantic_providers.dart';

part 'local_ai_startup.g.dart';

// Keep the subscription alive across a null port and detach it before reset.
@Riverpod(keepAlive: true)
void _watchModels(Ref ref) {
  final subscription = ref.container.listen(embedIndexServiceProvider, (
    _,
    index,
  ) {
    if (index == null) return;
    ref.read(embedQueueWatcherProvider)?.start();
    unawaited(index.drain());
  });
  ref.onDispose(subscription.close);
}

final localAiStartupContribution = StartupContribution(
  // Applies only to connections opened afterwards.
  onBoot: (_) => loadSqliteVec(),
  onStartWatchers: (ref) => ref.read(embedQueueWatcherProvider)?.start(),
  onMaintenance: (ref) {
    ref.read(_watchModelsProvider);
    unawaited(ref.read(embedIndexServiceProvider)?.drain());
  },
  onReset: (
    name: 'semantic.dispose',
    run: (ref) async {
      ref.invalidate(_watchModelsProvider);
      try {
        final watcher = ref.read(embedQueueWatcherProvider.exists)
            ? ref.read(embedQueueWatcherProvider)
            : null;
        final index = ref.read(embedIndexServiceProvider.exists)
            ? ref.read(embedIndexServiceProvider)
            : null;
        await Future.wait([
          if (watcher != null) watcher.dispose(),
          if (index != null) index.dispose(),
          if (ref.read(modelStoreProvider.exists))
            ref.read(modelStoreProvider).close(),
        ]).timeout(ModelStore.shutdownLimit);
      } finally {
        ref.invalidate(embedQueueWatcherProvider);
        ref.invalidate(embedIndexServiceProvider);
      }
    },
  ),
);
