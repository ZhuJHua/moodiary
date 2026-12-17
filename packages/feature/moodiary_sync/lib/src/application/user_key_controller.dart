import 'package:moodiary_sync/src/data/sync_key_manager.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/cloud_state.dart';
import '../data/sync_data_providers.dart';
part 'user_key_controller.g.dart';

@riverpod
Future<CloudState?> cloudStatus(Ref ref) async {
  final backend = ref.watch(activeSyncBackendProvider);
  if (ref.watch(syncOperationBusyProvider) || !await backend.isReady()) {
    return null;
  }
  final state = await CloudStateClassifier.read(backend);
  final id = backend.persistentBackendId;
  if (ref.mounted && state.ready && id != null) {
    SyncKeyManager.clearKeyConflict(id);
    SyncKeyManager.setConversion(id, false);
  }
  return state;
}
