import 'package:flutter/foundation.dart' show internal;
import 'package:mui/mui.dart';

@internal
VoidCallback? obscureBlockingTaskHost(BuildContext context) =>
    context.findAncestorStateOfType<_MToastHostState>()?.beginTask();

class MToastHost extends StatefulWidget {
  const MToastHost({
    super.key,
    required this.navigatorKey,
    required this.child,
    this.bottomInset = 0,
    this.obscured = false,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;
  final double bottomInset;
  final bool obscured;

  @override
  State<MToastHost> createState() => _MToastHostState();
}

class _MToastHostState extends State<MToastHost> {
  int _tasks = 0;

  @override
  void initState() {
    super.initState();
    toast._hosts.add(this);
  }

  @override
  void dispose() {
    toast._hosts.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MSnackbarHost(
    bottomInset: widget.bottomInset,
    obscured: widget.obscured || _tasks > 0,
    honorExplicitBottom: true,
    child: widget.child,
  );

  VoidCallback beginTask() {
    setState(() => _tasks++);
    return () {
      if (mounted) setState(() => _tasks--);
    };
  }
}

class Toast {
  Toast._();

  static final Toast _instance = ._();

  factory Toast() => _instance;

  final _hosts = <_MToastHostState>[];
  final _legacyTasks = <MBlockingTaskHandle>[];

  BuildContext? get _context {
    final context =
        _hosts.lastOrNull?.widget.navigatorKey.currentState?.overlay?.context;
    // Without a mounted MToastHost (tests, helper trees) a toast is a no-op,
    // matching the old SmartDialog behaviour; log it so a missing host shows up.
    if (context == null) {
      debugPrint('toast ignored: no MToastHost with a mounted root Navigator.');
    }
    return context;
  }

  void info({required String message}) =>
      _show(LucideIcons.info, (_) => message);

  void success({String? message}) => _show(
    LucideIcons.circleCheck,
    (context) => message ?? context.muiL10n.toastSuccess,
  );

  void error({String? message}) => _show(
    LucideIcons.circleAlert,
    (context) => message ?? context.muiL10n.toastError,
  );

  void _show(IconData icon, String Function(BuildContext) message) {
    final context = _context;
    if (context == null) return;
    MSnackbar.show(
      context,
      message: message(context),
      icon: icon,
      duration: const Duration(seconds: 3),
    );
  }

  MBlockingTaskHandle block({String? message}) {
    final context = _context;
    if (context == null) return MBlockingTaskHandle.completed();
    return MBlockingTask.run(
      context,
      label: message ?? context.muiL10n.toastLoading,
    );
  }

  @Deprecated(
    'Use MBlockingTask.run(context) or toast.block() and retain the handle.',
  )
  void loading({String? message}) => _legacyTasks.add(block(message: message));

  @Deprecated('Use the task handle’s done() or MSnackbar.dismiss(context).')
  Future<void> dismiss() async {
    if (_legacyTasks.isNotEmpty) {
      await _legacyTasks.removeLast().done();
    } else {
      final context = _context;
      if (context != null) MSnackbar.dismiss(context);
    }
  }
}

final toast = Toast();
