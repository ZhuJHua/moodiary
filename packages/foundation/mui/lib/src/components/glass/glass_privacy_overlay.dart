import 'package:mui/mui.dart';

class MGlassPrivacyOverlay extends StatefulWidget {
  const MGlassPrivacyOverlay({
    super.key,
    required this.isEnabled,
    required this.child,
  });

  final ValueGetter<bool> isEnabled;
  final Widget child;

  @override
  State<MGlassPrivacyOverlay> createState() => _MGlassPrivacyOverlayState();
}

class _MGlassPrivacyOverlayState extends State<MGlassPrivacyOverlay>
    with WidgetsBindingObserver {
  AppLifecycleState? _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = WidgetsBinding.instance.lifecycleState;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    setState(() => _lifecycle = state);
  }

  @override
  Widget build(BuildContext context) {
    final inactive = switch (_lifecycle) {
      .inactive || .hidden || .paused => true,
      _ => false,
    };
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        if (inactive && widget.isEnabled())
          Positioned.fill(
            child: BackdropFilter(
              filter: .blur(sigmaX: 10, sigmaY: 10),
              child: const AbsorbPointer(child: SizedBox.expand()),
            ),
          ),
      ],
    );
  }
}
