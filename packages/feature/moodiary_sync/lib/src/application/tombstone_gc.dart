import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_sync/src/data/incremental_engine.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';

Future<int> purgeExpiredTombstones(Ref ref) async {
  final ids = await ref.read(configuredCloudBackendIdsProvider.future);
  if (!ref.mounted || ids.contains('!')) return 0;
  final repository = ref.read(tombstoneRepositoryProvider);
  return IncrementalSyncEngine.runExclusive(() => repository.purgeExpired());
}
