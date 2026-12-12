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

  BuildContext? get _context {
    final context =
        _hosts.lastOrNull?.widget.navigatorKey.currentState?.overlay?.context;
    // Without a mounted MToastHost (tests, helper trees) a toast is a no-op;
    // log it so a missing host shows up.
    if (context == null) {
      debugPrint('toast ignored: no MToastHost with a mounted root Navigator.');
    }
    return context;
  }

  void info({required String message}) => _show(
    LucideIcons.info,
    (_) => message,
    iconColor: (colors) => colors.textMuted,
  );

  void success({String? message}) => _show(
    LucideIcons.circleCheck,
    (context) => message ?? context.muiL10n.toastSuccess,
    iconColor: (colors) => colors.success.text,
    haptic: MHapticType.success,
  );

  void error({String? message}) => _show(
    LucideIcons.circleAlert,
    (context) => message ?? context.muiL10n.toastError,
    iconColor: (colors) => colors.danger.text,
    haptic: MHapticType.error,
  );

  void _show(
    IconData icon,
    String Function(BuildContext) message, {
    required Color Function(MuiColors) iconColor,
    MHapticType? haptic,
  }) {
    final context = _context;
    if (context == null) return;
    if (haptic != null) MHaptics.trigger(context, haptic);
    MSnackbar.showToast(
      context,
      message: message(context),
      icon: icon,
      iconColor: iconColor,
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
}

final toast = Toast();
