import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

import 'desktop_lock_view.dart';

/// App input is the only activity signal. Losing focus, hiding and
/// minimizing a desktop window are not lock requests.
class IdleLock extends StatefulWidget {
  const IdleLock({
    super.key,
    required this.timeout,
    required this.child,
    this.lockFrameBuilder,
    this.lockedNotifier,
    this.fromSleepNotifier,
    this.onLockedChanged,
  });

  final Duration? timeout;
  final Widget child;
  final Widget Function(BuildContext context, Widget lockView)?
  lockFrameBuilder;
  final ValueListenable<bool>? lockedNotifier;
  final ValueListenable<bool>? fromSleepNotifier;
  final ValueChanged<bool>? onLockedChanged;

  @override
  State<IdleLock> createState() => _IdleLockState();
}

class _IdleLockState extends State<IdleLock> {
  Timer? timer;
  bool locked = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_key);
    widget.lockedNotifier?.addListener(_onExternalLock);
    if (widget.timeout != null && (widget.lockedNotifier?.value ?? false)) {
      locked = true;
    }
    _reset();
  }

  @override
  void didUpdateWidget(IdleLock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lockedNotifier != widget.lockedNotifier) {
      oldWidget.lockedNotifier?.removeListener(_onExternalLock);
      widget.lockedNotifier?.addListener(_onExternalLock);
    }
    if (widget.timeout != oldWidget.timeout) {
      if (widget.timeout == null && locked) {
        locked = false;
        widget.onLockedChanged?.call(false);
      } else if (oldWidget.timeout == null &&
          widget.timeout != null &&
          !locked &&
          (widget.lockedNotifier?.value ?? false)) {
        timer?.cancel();
        FocusManager.instance.primaryFocus?.unfocus();
        locked = true;
      }
      _reset();
    }
  }

  void _onExternalLock() {
    if (!mounted || widget.timeout == null) return;
    final next = widget.lockedNotifier?.value ?? false;
    if (next == locked) return;
    if (next) {
      timer?.cancel();
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() => locked = true);
    } else {
      setState(() => locked = false);
      _reset();
    }
  }

  bool _key(KeyEvent event) {
    _reset();
    return false;
  }

  void _reset([PointerEvent? event]) {
    if (locked) return;
    timer?.cancel();
    if (widget.timeout case final delay?) {
      timer = Timer(delay, () {
        FocusManager.instance.primaryFocus?.unfocus();
        setState(() => locked = true);
        widget.onLockedChanged?.call(true);
      });
    }
  }

  @override
  void dispose() {
    widget.lockedNotifier?.removeListener(_onExternalLock);
    HardwareKeyboard.instance.removeHandler(_key);
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final minutes =
        widget.timeout?.inMinutes ?? MoodiaryKVs.desktopLockMinutes.get()!;
    final fromSleep = widget.fromSleepNotifier?.value ?? false;
    final reason = fromSleep
        ? context.l10n.desktop.lockReasonLaunch
        : context.l10n.desktop.lockReasonIdle(minutes: minutes);
    final lockView = DesktopLockView(
      reason: reason,
      onVerified: () {
        setState(() => locked = false);
        widget.onLockedChanged?.call(false);
        _reset();
      },
    );
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _reset,
      onPointerMove: _reset,
      onPointerHover: _reset,
      onPointerSignal: _reset,
      onPointerPanZoomUpdate: _reset,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Offstage(
            offstage: locked,
            child: ExcludeFocus(
              excluding: locked,
              child: TickerMode(enabled: !locked, child: widget.child),
            ),
          ),
          if (locked)
            widget.lockFrameBuilder?.call(context, lockView) ?? lockView,
        ],
      ),
    );
  }
}
