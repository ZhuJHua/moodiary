import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/cloud_state.dart';
import '../data/sync_data_providers.dart';
import '../data/sync_key_manager.dart';

part 'user_key_controller.g.dart';

@riverpod
class CloudStatus extends _$CloudStatus {
  @override
  FutureOr<CloudState?> build() {
    final backend = ref.watch(activeSyncBackendProvider);
    if (ref.watch(syncOperationBusyProvider)) return state.value;
    return backend.isReady().then((ready) {
      if (!ref.mounted || !ready) return null;
      if (ref.read(syncOperationGuardProvider).isBusy) {
        // A short operation can start and finish before the busy provider rebuilds.
        final previous = state.value;
        ref.invalidateSelf();
        return previous;
      }
      return CloudStateClassifier.read(backend);
    });
  }
}

@riverpod
Future<bool> hasLocalDek(Ref ref) async {
  ref.watch(cloudStatusProvider);
  return await SyncKeyManager.loadDek() != null;
}
