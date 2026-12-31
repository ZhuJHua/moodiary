import 'dart:async';

import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_desktop/app/i18n/localizations.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';

enum ExitDecision { cancel, saved, discard }

/// Window close and application exit can arrive during the same write or alert.
class ExitBarrier {
  ExitBarrier({required this.flush, required this.reveal});

  final Future<bool> Function() flush;
  final VoidCallback reveal;
  final blocked = ValueNotifier(false);
  GlobalKey<NavigatorState>? navigatorKey;
  Future<ExitDecision>? _pending;

  final _writes = <Future<bool>>{};

  /// Register before a write starts, so exit waits even without an editor.
  Future<bool> runWrite(Future<void> Function() write) async {
    if (_pending != null || blocked.value) return false;
    final done = Completer<bool>();
    _writes.add(done.future);
    try {
      await write();
      done.complete(true);
      return true;
    } catch (_) {
      done.complete(false);
      rethrow;
    } finally {
      _writes.remove(done.future);
    }
  }

  bool _resetting = false;

  Future<void> runReset(Future<void> Function() reset) async {
    _resetting = true;
    try {
      await reset();
    } finally {
      _resetting = false;
    }
  }

  bool Function()? cloudWriteInProgress;
  String? Function()? syncBackend;
  VoidCallback? stopSync;
  final _transfers =
      <Object, (TransferKind, String? Function()?, TransferCancel?)>{};
  bool _hideOnly = false;
  bool _presenting = false;
  Route<dynamic>? _alert;

  // Only the exit confirmation may cover a blocking indicator.
  bool coversTasks(Route<dynamic> route) {
    if (_presenting) _alert = route;
    return identical(_alert, route);
  }

  VoidCallback register(
    TransferKind kind, {
    String? Function()? progress,
    TransferCancel? cancel,
  }) {
    final key = Object();
    _transfers[key] = (kind, progress, cancel);
    return () => _transfers.remove(key);
  }

  Future<ExitDecision> request({bool hideOnly = false}) {
    if (_pending == null || !hideOnly) _hideOnly = hideOnly;
    if (_resetting) return Future.value(ExitDecision.cancel);
    return _pending ??= _decide().whenComplete(() => _pending = null);
  }

  // Session end can't be refused: never block input or authorize a close.
  Future<void> flushForSessionEnd() async {
    if (!_resetting && _pending == null) await _tryFlush();
  }

  Future<bool> _tryFlush() async {
    try {
      // Only the bounded result decides; a cancelled exit leaves saving as is.
      final results = await Future.wait([..._writes, flush()])
          .timeout(const Duration(seconds: 4), onTimeout: () => [false]);
      return !results.contains(false);
    } catch (error, stack) {
      logger.e('Window flush failed', error: error, stackTrace: stack);
      return false;
    }
  }

  // An alert, because toasts stay hidden behind a blocking indicator.
  Future<ExitDecision> _refuse() async {
    reveal();
    final context = navigatorKey?.currentState?.overlay?.context;
    if (context == null || !context.mounted) return .cancel;
    _presenting = true;
    final closed = MAlert.notice(
      context,
      title: desktopL10n.exitBlocked,
      message: desktopL10n.exitBlockedMessage,
      icon: LucideIcons.triangleAlert,
    );
    _presenting = false;
    try {
      await closed;
    } finally {
      _alert = null;
    }
    return .cancel;
  }

  Future<ExitDecision> _decide() async {
    blocked.value = true;
    MBlockingTaskHandle? indicator;
    final delay = Timer(const Duration(milliseconds: 300), () {
      final context = navigatorKey?.currentState?.overlay?.context;
      if (context != null && context.mounted) {
        indicator = MBlockingTask.run(
          context,
          label: desktopL10n.savingChanges,
        );
      }
    });
    final saved = await _tryFlush();
    delay.cancel();
    // Removal is synchronous. A hidden window may never paint another frame.
    unawaited(indicator?.done());
    final tasks = <_Task>[];
    try {
      if (!saved) tasks.add(const _Task(.edits));
      if (!_hideOnly) {
        if (cloudWriteInProgress?.call() == true) {
          blocked.value = false;
          return await _refuse();
        }
        if (syncBackend?.call() case final name?) tasks.add(_Task(.sync, name));
        for (final (kind, progress, _) in _transfers.values) {
          tasks.add(
            _Task(switch (kind) {
              .backup => .backup,
              .restore => .restore,
              .markdownImport => .markdownImport,
              .export => .export,
              .send => .send,
              .receive => .receive,
            }, progress?.call()),
          );
        }
      }
    } catch (error, stack) {
      logger.e('Reading exit tasks failed', error: error, stackTrace: stack);
      blocked.value = false;
      return .cancel;
    }
    if (tasks.isEmpty && !_resetting) return .saved;

    // The modal route takes over input. Destructive mui alerts focus Cancel.
    blocked.value = false;
    if (_resetting) return .cancel;
    try {
      reveal();
      final context = navigatorKey?.currentState?.overlay?.context;
      if (context == null || !context.mounted) return .cancel;
      final single = tasks.length == 1 ? tasks.single : null;
      _presenting = true;
      final result = MAlert.confirm(
        context,
        title: single?.title ?? desktopL10n.exitTasks,
        message: single?.message ?? desktopL10n.exitMessage,
        icon: single?.icon ?? LucideIcons.triangleAlert,
        content: single == null
            ? Column(
                mainAxisSize: .min,
                children: [
                  for (final (index, task) in tasks.indexed) ...[
                    if (index > 0) const MListDivider(indent: 0, endIndent: 0),
                    task.row(context),
                  ],
                ],
              )
            : null,
        cancelLabel: single?.cancel ?? desktopL10n.stay,
        confirmLabel: single?.confirm ?? desktopL10n.quitAnyway,
        isDestructive: true,
      );
      _presenting = false;
      final discard = await result;
      if (!discard || _resetting) return .cancel;
      if (cloudWriteInProgress?.call() == true) return await _refuse();
      if (tasks.any((task) => task.kind == .sync)) stopSync?.call();
      blocked.value = true;
      if (!_hideOnly) {
        // Signal every owner first: cancelling can unregister synchronously.
        await Future.wait<void>([
          for (final (_, _, cancel) in _transfers.values.toList())
            if (cancel != null) Future<void>.sync(cancel),
        ]);
      }
      return .discard;
    } catch (error, stack) {
      blocked.value = false;
      logger.e('Exit confirmation failed', error: error, stackTrace: stack);
      return .cancel;
    } finally {
      _presenting = false;
      _alert = null;
    }
  }
}

enum _Kind {
  edits,
  sync,
  backup,
  restore,
  export,
  send,
  receive,
  markdownImport,
}

class _Task {
  const _Task(this.kind, [this.detail]);
  final _Kind kind;
  final String? detail;
  IconData get icon => switch (kind) {
    .edits => LucideIcons.triangleAlert,
    .sync => LucideIcons.cloud,
    .backup || .export => LucideIcons.fileOutput,
    .restore => LucideIcons.rotateCcw,
    .markdownImport => LucideIcons.fileInput,
    .send || .receive => LucideIcons.radioTower,
  };
  String get title => switch (kind) {
    .edits => l10n.diary.saveFailed,
    .sync => desktopL10n.exitSync,
    .backup => desktopL10n.exitExport,
    .export => desktopL10n.exportRunning,
    .restore => desktopL10n.exitRestore,
    .markdownImport => l10n.export.importTitle,
    .send || .receive => desktopL10n.exitLan,
  };
  Widget row(BuildContext context) {
    final type = context.theme.typography;
    final c = context.theme.colors;
    final failure = kind == .edits;
    final label = switch (kind) {
      .edits => desktopL10n.pendingChanges,
      .send => l10n.sync.lanSendTitle,
      .receive => l10n.sync.lanReceiveTitle,
      _ => title,
    };
    final status = failure ? l10n.diary.saveFailed : detail;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        spacing: 10,
        children: [
          Icon(
            failure ? LucideIcons.circleAlert : icon,
            size: 16,
            color: failure ? c.danger.text : c.textMuted,
          ),
          Expanded(child: Text(label, style: type.labelLarge.text)),
          if (status != null)
            Expanded(
              child: Text(
                status,
                textAlign: .end,
                style: failure
                    ? type.bodySmall.withColor(c.danger.text)
                    : type.bodySmall.textMuted.tabular,
              ),
            ),
        ],
      ),
    );
  }

  String get message {
    final text = switch (kind) {
      .edits => desktopL10n.unsavedEdits,
      .sync => desktopL10n.exitSyncMessage,
      .backup || .export => desktopL10n.exitExportMessage,
      .restore => desktopL10n.exitRestoreMessage,
      .markdownImport => desktopL10n.exitMessage,
      .send || .receive => desktopL10n.exitLanMessage,
    };
    return detail == null ? text : '$detail\n$text';
  }

  String get cancel => switch (kind) {
    .edits => l10n.common.cancel,
    .backup || .export => desktopL10n.continueExport,
    _ => desktopL10n.wait,
  };
  String get confirm => switch (kind) {
    .edits => desktopL10n.quitAnyway,
    .sync => desktopL10n.stopQuit,
    .backup || .export => desktopL10n.cancelQuit,
    _ => desktopL10n.interruptQuit,
  };
}

class ExitInputGuard extends StatelessWidget {
  const ExitInputGuard({super.key, required this.barrier, required this.child});

  final ExitBarrier barrier;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: barrier.blocked,
    child: WriteScope(
      runWrite: barrier.runWrite,
      child: TransferScope(register: barrier.register, child: child),
    ),
    builder: (_, blocked, child) => ExcludeFocus(
      excluding: blocked,
      child: AbsorbPointer(absorbing: blocked, child: child),
    ),
  );
}
