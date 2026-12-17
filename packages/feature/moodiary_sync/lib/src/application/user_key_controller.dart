import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/cloud_state.dart';
import '../data/sync_data_providers.dart';
import '../data/sync_key_manager.dart';

part 'user_key_controller.g.dart';

@riverpod
Future<CloudState?> cloudStatus(Ref ref) async {
  final backend = ref.watch(activeSyncBackendProvider);
  if (ref.watch(syncOperationBusyProvider) || !await backend.isReady()) {
    return null;
  }
  return CloudStateClassifier.read(backend);
}

@riverpod
Future<bool> hasLocalDek(Ref ref) async {
  ref.watch(cloudStatusProvider);
  return await SyncKeyManager.loadDek() != null;
}
