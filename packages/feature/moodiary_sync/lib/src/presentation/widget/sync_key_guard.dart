import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';

import '../../application/sync_operation_guard.dart';
import '../../data/cloud_state.dart';
import '../../data/sync.dart';
import 'cloud_action_runner.dart';

Future<bool> ensureSyncKeyReady({
  required SyncOperation operation,
  required BuildContext context,
  required WidgetRef ref,
  required IRemoteSyncBackend backend,
  bool Function()? canPrompt,
  Duration? manifestTimeout,
}) async {
  operation.checkActive();
  if (!await backend.isReady()) return true;
  final CloudState state;
  try {
    state = await CloudStateClassifier.read(backend, timeout: manifestTimeout);
  } on TimeoutException catch (e) {
    throw SyncException(e.toString(), kind: .network);
  }
  if (!context.mounted || canPrompt?.call() == false) return false;
  if (!state.ready) {
    toast.info(message: state.message);
    return false;
  }
  if (!state.needsLocalPassword) return true;
  return runCloudAction(
    context,
    ref,
    state,
    .publishWrapper,
    operation: operation,
    canPrompt: canPrompt,
  );
}
