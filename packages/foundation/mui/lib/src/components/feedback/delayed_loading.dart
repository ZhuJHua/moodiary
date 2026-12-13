import 'dart:async';

import 'package:clock/clock.dart';
import 'package:mui/mui.dart';

/// Delays loading presentation, restarting the grace period when loadKey changes.
class MDelayedLoading extends StatefulWidget {
  const MDelayedLoading({
    super.key,
    required this.loading,
    required this.builder,
    this.delay = const Duration(milliseconds: 300),
    this.minVisible = Duration.zero,
    this.loadKey,
  });

  final bool loading;
  final Duration delay;
  final Duration minVisible;
  final Object? loadKey;
  final Widget Function(BuildContext context, bool showLoading) builder;

  @override
  State<MDelayedLoading> createState() => _MDelayedLoadingState();
}

class _MDelayedLoadingState extends State<MDelayedLoading> {
  Timer? _timer;
  Stopwatch? _visible;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  @override
  void didUpdateWidget(MDelayedLoading oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loadKey != oldWidget.loadKey ||
        widget.delay != oldWidget.delay) {
      _restart();
      return;
    }
    final visible = _visible;
    if (visible == null) {
      if (widget.loading != oldWidget.loading) _restart();
      return;
    }
    if (widget.loading == oldWidget.loading &&
        widget.minVisible == oldWidget.minVisible) {
      return;
    }
    _timer?.cancel();
    if (widget.loading) return;
    final remaining = widget.minVisible - visible.elapsed;
    if (!visible.isRunning || remaining <= Duration.zero) {
      _visible = null;
    } else {
      _timer = Timer(remaining, () => setState(() => _visible = null));
    }
  }

  void _restart() {
    _timer?.cancel();
    _visible = null;
    if (!widget.loading) return;
    if (widget.delay <= Duration.zero) {
      _visible = clock.stopwatch();
    } else {
      _timer = Timer(widget.delay, () {
        setState(() => _visible = clock.stopwatch());
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _visible?.start();
    return widget.builder(context, _visible != null);
  }
}
