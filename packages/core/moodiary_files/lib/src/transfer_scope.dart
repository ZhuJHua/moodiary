import 'dart:async';

import 'package:flutter/widgets.dart';

/// A confirmed quit waits for any asynchronous cancellation cleanup.
typedef TransferCancel = FutureOr<void> Function();

enum TransferKind { backup, restore, export, send, receive, markdownImport }

/// Lets the window host account for in-flight work even if its page is popped.
class TransferScope extends InheritedWidget {
  const TransferScope({
    super.key,
    required this.register,
    required super.child,
  });

  final VoidCallback Function(
    TransferKind kind, {
    String? Function()? progress,
    TransferCancel? cancel,
  })
  register;

  static VoidCallback? begin(
    BuildContext context,
    TransferKind kind, {
    String? Function()? progress,
    TransferCancel? cancel,
  }) => context.getInheritedWidgetOfExactType<TransferScope>()?.register(
    kind,
    progress: progress,
    cancel: cancel,
  );

  @override
  bool updateShouldNotify(TransferScope oldWidget) => false;
}
