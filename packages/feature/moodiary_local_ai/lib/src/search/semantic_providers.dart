import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../models/model_store.dart';
import 'embed_index_service.dart';
import 'embed_queue_watcher.dart';
import 'hybrid_search.dart';

part 'semantic_providers.g.dart';

@Riverpod(keepAlive: true)
EmbedIndexService? embedIndexService(Ref ref) {
  final engine = ref.watch(mlPortProvider.select((port) => port.embedder));
  if (engine == null) return null;
  final index = EmbedIndexService(
    ref.watch(moodiaryDatabaseProvider),
    engine,
    ref.watch(openDiaryRegistryProvider),
  );
  ref.onDispose(() => unawaited(index.dispose()));
  return index;
}

/// Backfill percentage, or null while idle.
@riverpod
int? indexingPercent(Ref ref) {
  final progress = ref.watch(embedIndexServiceProvider)?.progress;
  return progress == null ? null : watchListenable(ref, progress);
}

@Riverpod(keepAlive: true)
EmbedQueueWatcher? embedQueueWatcher(Ref ref) {
  final index = ref.watch(embedIndexServiceProvider);
  if (index == null) return null;
  final watcher = EmbedQueueWatcher(
    ref.watch(diaryRepositoryProvider),
    index,
    ref.watch(openDiaryRegistryProvider),
    categories: ref.watch(categoryRepositoryProvider),
    tags: ref.watch(tagRepositoryProvider),
  );
  ref.onDispose(() => unawaited(watcher.dispose()));
  return watcher;
}

@Riverpod(keepAlive: true)
HybridSearch? hybridSearch(Ref ref) {
  final index = ref.watch(embedIndexServiceProvider);
  return index == null
      ? null
      : HybridSearch(
          index,
          reranker: ref.watch(mlPortProvider.select((port) => port.reranker)),
        );
}
