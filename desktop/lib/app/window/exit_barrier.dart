import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:mui/mui.dart';

enum ExitDecision { cancel, saved, discard }

/// Window close and application exit can arrive during the same write or alert.
class ExitBarrier {
  ExitBarrier({required this.flush, required this.reveal});

  final Future<bool> Function() flush;
  final VoidCallback reveal;
  final blocked = ValueNotifier(false);
  GlobalKey<NavigatorState>? navigatorKey;
  Future<ExitDecision>? _pending;

  bool _resetting = false;

  Future<void> runReset(Future<void> Function() reset) async {
    _resetting = true;
    try {
      await reset();
    } finally {
      _resetting = false;
    }
  }

  Future<ExitDecision> request() {
    if (_resetting) return Future.value(ExitDecision.cancel);
    return _pending ??= _decide().whenComplete(() => _pending = null);
  }

  // A required session notification has no close decision to make. In
  // particular it must never block input or authorize a subsequent close.
  Future<void> flushForSessionEnd() async {
    if (!_resetting && _pending == null) await _tryFlush();
  }

  Future<bool> _tryFlush() async {
    try {
      // Only the bounded result can decide the exit. The underlying editor
      // keeps its normal save lifecycle if the user cancels after a timeout.
      return await flush().timeout(
        const Duration(seconds: 4),
        onTimeout: () => false,
      );
    } catch (error, stack) {
      logger.e('Window flush failed', error: error, stackTrace: stack);
      return false;
    }
  }

  Future<ExitDecision> _decide() async {
    blocked.value = true;
    final saved = await _tryFlush();
    if (saved && !_resetting) return .saved;

    // The modal route takes over input. Destructive mui alerts focus Cancel.
    blocked.value = false;
    if (_resetting) return .cancel;
    try {
      reveal();
      final context = navigatorKey?.currentState?.overlay?.context;
      if (context == null || !context.mounted) return .cancel;
      final discard = await MAlert.confirm(
        context,
        title: l10n.diary.saveFailed,
        message: l10n.desktop.unsavedEdits,
        cancelLabel: l10n.common.cancel,
        confirmLabel: l10n.desktop.quitAnyway,
        isDestructive: true,
      );
      if (!discard || _resetting) return .cancel;
      blocked.value = true;
      return .discard;
    } catch (error, stack) {
      logger.e('Exit confirmation failed', error: error, stackTrace: stack);
      return .cancel;
    }
  }
}

class ExitInputGuard extends StatelessWidget {
  const ExitInputGuard({super.key, required this.barrier, required this.child});

  final ExitBarrier barrier;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: barrier.blocked,
    child: child,
    builder: (_, blocked, child) => ExcludeFocus(
      excluding: blocked,
      child: AbsorbPointer(absorbing: blocked, child: child),
    ),
  );
}
