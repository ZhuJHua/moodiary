import 'package:mui/mui.dart';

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
  final loading = <MBlockingTaskHandle>[];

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
    obscured: widget.obscured || loading.isNotEmpty,
    honorExplicitBottom: true,
    child: widget.child,
  );

  void start(MBlockingTaskHandle task) => setState(() => loading.add(task));

  Future<void> finish() {
    final task = loading.last;
    setState(loading.removeLast);
    return task.done();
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

  void loading({String? message}) {
    final context = _context;
    if (context == null) return;
    _hosts.last.start(
      MBlockingTask.run(
        context,
        label: message ?? context.muiL10n.toastLoading,
      ),
    );
  }

  Future<void> dismiss() async {
    final context = _context;
    if (context == null) return;
    final host = _hosts.last;
    if (host.loading.isNotEmpty) {
      await host.finish();
    } else {
      MSnackbar.dismiss(context);
    }
  }
}

final toast = Toast();
