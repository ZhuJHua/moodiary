import 'package:mui/mui.dart';

enum TransferKind { backup, restore, export, send, receive }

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
    VoidCallback? cancel,
  })
  register;

  static VoidCallback? begin(
    BuildContext context,
    TransferKind kind, {
    String? Function()? progress,
    VoidCallback? cancel,
  }) => context.getInheritedWidgetOfExactType<TransferScope>()?.register(
    kind,
    progress: progress,
    cancel: cancel,
  );

  @override
  bool updateShouldNotify(TransferScope oldWidget) => false;
}
