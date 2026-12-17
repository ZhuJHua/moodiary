import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../application/sync_controller.dart';
import '../application/sync_runner.dart';
import '../data/cloud_state.dart';
import '../data/sync.dart';
import '../data/sync_data_providers.dart';
import 'widget/sync_key_guard.dart';

part 'manual_sync.g.dart';

@Riverpod(keepAlive: true)
Future<bool> Function() syncOnlineCheck(Ref ref) =>
    NetworkStatus.isNetworkConnected;

sealed class ManualSyncResult {
  const ManualSyncResult();
}

final class ManualSyncCompleted extends ManualSyncResult {
  const ManualSyncCompleted(this.outcome, {this.cleanupIncomplete = false});
  final bool cleanupIncomplete;
  final SyncOutcome outcome;
}

final class ManualSyncBusy extends ManualSyncResult {
  const ManualSyncBusy();
}

final class ManualSyncCancelled extends ManualSyncResult {
  const ManualSyncCancelled();
}

final class ManualSyncUnreachable extends ManualSyncResult {
  const ManualSyncUnreachable();
}

final class ManualSyncFailed extends ManualSyncResult {
  const ManualSyncFailed(this.error);
  final Object error;
}

Future<ManualSyncResult> triggerManualSync({
  required BuildContext context,
  required WidgetRef ref,
  bool Function()? canPrompt,
  Future<bool> Function()? isOnline,
  Duration unreachableProbeTimeout = const Duration(seconds: 3),
}) async {
  final guard = ref.read(syncOperationGuardProvider);
  if (guard.isBusy) return const ManualSyncBusy();
  var entered = false;
  var cleanupIncomplete = false;
  try {
    final checkOnline =
        isOnline ?? ref.read<Future<bool> Function()>(syncOnlineCheckProvider);
    final online = await checkOnline();
    if (guard.isBusy) return const ManualSyncBusy();
    if (!context.mounted) return const ManualSyncCancelled();
    final controller = ref.read(syncControllerProvider.notifier);
    if (!online) {
      controller.markUnreachable();
      return const ManualSyncUnreachable();
    }

    final result = await controller.sync(
      prepare: (operation, backend) async {
        entered = true;
        if (!context.mounted || canPrompt?.call() == false) return false;
        final unreachable =
            ref.read(syncControllerProvider).health == .unreachable;
        return ensureSyncKeyReady(
          context: context,
          ref: ref,
          operation: operation,
          backend: backend,
          canPrompt: canPrompt,
          onCleanupIncomplete: () => cleanupIncomplete = true,
          manifestTimeout: unreachable ? unreachableProbeTimeout : null,
        );
      },
    );
    if (result != null) {
      return ManualSyncCompleted(result, cleanupIncomplete: cleanupIncomplete);
    }
    return entered ? const ManualSyncCancelled() : const ManualSyncBusy();
  } on SyncException catch (error) {
    return error.kind.isUnreachable
        ? const ManualSyncUnreachable()
        : ManualSyncFailed(error);
  } catch (error) {
    return ManualSyncFailed(error);
  }
}

void showManualSyncToast(ManualSyncResult result) {
  switch (result) {
    case ManualSyncCompleted(:final outcome, :final cleanupIncomplete):
      final message = switch (outcome.kind) {
        .failed => l10n.sync.failedToast(message: outcome.message),
        .partial || .stopped || .paused => outcome.message,
        .changed || .upToDate => l10n.sync.doneToast(message: outcome.message),
      };
      if (cleanupIncomplete) {
        toast.info(message: '$message · ${l10n.sync.cloudCleanup}');
      } else if (outcome.ok) {
        toast.success(message: message);
      } else if (outcome.kind != .paused) {
        toast.error(message: message);
      }
    case ManualSyncUnreachable():
      toast.error(message: l10n.sync.pullUnreachable);
    case ManualSyncFailed(error: CloudChangedException()):
      toast.info(message: l10n.sync.cloudChanged);
    case ManualSyncFailed():
      toast.error(message: l10n.sync.pullFailed);
    case ManualSyncBusy() || ManualSyncCancelled():
      break;
  }
}
