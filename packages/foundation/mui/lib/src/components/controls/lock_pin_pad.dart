import 'dart:async';

import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

@visibleForTesting
const int kPinLength = 4;
@visibleForTesting
const Duration kLockPinVerifyDelay = Duration(milliseconds: 120);
@visibleForTesting
const Duration kLockPinShakeDuration = Duration(milliseconds: 320);

class LockPinPadController {
  _LockPinPadState? _state;

  void _attach(_LockPinPadState state) => _state = state;

  void _detach(_LockPinPadState state) {
    if (identical(_state, state)) _state = null;
  }

  void clear() => _state?._clear();

  void reject() => _state?._reject();
}

class LockPinPad extends StatefulWidget {
  final String title;

  final String? error;

  final bool showBiometric;

  final VoidCallback? onBiometric;

  final IconData biometricIcon;

  final ValueChanged<String> onCompleted;

  final bool enabled;
  final bool autofocus;

  final LockPinPadController? controller;

  const LockPinPad({
    super.key,
    required this.title,
    required this.onCompleted,
    this.error,
    this.showBiometric = false,
    this.onBiometric,
    this.biometricIcon = LucideIcons.fingerprintPattern,
    this.enabled = true,
    this.autofocus = false,
    this.controller,
  });

  @override
  State<LockPinPad> createState() => _LockPinPadState();
}

class _LockPinPadState extends State<LockPinPad>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shakeCtrl = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        unawaited(_shakeCtrl.reverse());
      }
    });
  late final CurvedAnimation _shake = CurvedAnimation(
    parent: _shakeCtrl,
    curve: Curves.easeInOut,
  );

  final _length = ValueNotifier(0);
  String _pin = '';
  Timer? _verification;

  @override
  void initState() {
    super.initState();
    widget.controller?._attach(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _shakeCtrl.duration = context.motion(kLockPinShakeDuration);
    if (_shakeCtrl.duration == Duration.zero) _shakeCtrl.reset();
  }

  @override
  void didUpdateWidget(LockPinPad oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach(this);
      widget.controller?._attach(this);
    }
    if (!widget.enabled && oldWidget.enabled) {
      _verification?.cancel();
    }
  }

  @override
  void dispose() {
    _verification?.cancel();
    widget.controller?._detach(this);
    _length.dispose();
    _shake.dispose();
    _shakeCtrl.dispose();
    super.dispose();
  }

  void _clear() {
    if (!mounted) return;
    _verification?.cancel();
    _pin = '';
    _length.value = 0;
  }

  void _reject() {
    if (!mounted) return;
    MHaptics.error(context);
    if (_shakeCtrl.duration != Duration.zero) {
      unawaited(_shakeCtrl.forward(from: 0));
    }
    _clear();
  }

  void _onDigit(String d) {
    if (!widget.enabled || _pin.length >= kPinLength) return;
    MHaptics.selection(context);
    _pin += d;
    _length.value = _pin.length;
    if (_pin.length == kPinLength) {
      final pin = _pin;
      _verification = Timer(kLockPinVerifyDelay, () {
        if (mounted && widget.enabled) widget.onCompleted(pin);
      });
    }
  }

  void _onBackspace() {
    if (!widget.enabled || _pin.isEmpty) return;
    _verification?.cancel();
    MHaptics.selection(context);
    _pin = _pin.substring(0, _pin.length - 1);
    _length.value = _pin.length;
  }

  double _shakeOffset(double v) {
    const amp = 10.0;
    if (v <= 0.25) return 4 * amp * v;
    if (v <= 0.75) return amp - 4 * amp * (v - 0.25);
    return -amp + 4 * amp * (v - 0.75);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final displayLarge = context.theme.typography.displayLarge.text;
    final dotSize = displayLarge.fontSize! * displayLarge.height!;
    final keypad = Focus(
      canRequestFocus: widget.enabled,
      autofocus: widget.enabled && widget.autofocus,
      onKeyEvent: (_, event) {
        final keyboard = HardwareKeyboard.instance;
        if (!widget.enabled ||
            event is! KeyDownEvent ||
            keyboard.isControlPressed ||
            keyboard.isMetaPressed ||
            keyboard.isAltPressed ||
            keyboard.isShiftPressed) {
          return KeyEventResult.ignored;
        }
        final key = event.logicalKey;
        if (key == LogicalKeyboardKey.backspace) {
          _onBackspace();
        } else {
          final digit =
              key.keyId >= LogicalKeyboardKey.numpad0.keyId &&
                  key.keyId <= LogicalKeyboardKey.numpad9.keyId
              ? key.keyId - LogicalKeyboardKey.numpad0.keyId
              : key.keyId - LogicalKeyboardKey.digit0.keyId;
          if (digit < 0 || digit > 9) return KeyEventResult.ignored;
          _onDigit('$digit');
        }
        return KeyEventResult.handled;
      },
      child: Column(
        mainAxisSize: .min,
        children: [
          Text(widget.title, style: context.theme.typography.titleMedium.text),
          const SizedBox(height: 24),
          AnimatedBuilder(
            animation: _shake,
            builder: (context, child) {
              return Transform.translate(
                offset: Offset(_shakeOffset(_shake.value), 0),
                child: child,
              );
            },
            child: ValueListenableBuilder<int>(
              valueListenable: _length,
              builder: (context, length, _) => Row(
                mainAxisAlignment: .center,
                children: .generate(kPinLength, (i) {
                  final filled = i < length;
                  return Padding(
                    padding: const .symmetric(horizontal: 8),
                    child: AnimatedContainer(
                      duration: context.motion(
                        const Duration(milliseconds: 150),
                      ),
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: .circle,
                        color: filled ? scheme.text : scheme.fill,
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
          const SizedBox(height: 32),
          SizedBox(
            width: dotSize * 3 + 20,
            height: dotSize * 4 + 30,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size = ((constraints.maxWidth - 20) / 3).clamp(
                    0.0,
                    dotSize,
                  );
                  Widget digit(String d) => _NumButton(
                    enabled: widget.enabled,
                    label: d,
                    onTap: () => _onDigit(d),
                    size: size,
                  );
                  return Column(
                    spacing: 10,
                    children: [
                      for (final row in const ['123', '456', '789'])
                        Row(
                          spacing: 10,
                          children: [for (var i = 0; i < 3; i++) digit(row[i])],
                        ),
                      Row(
                        spacing: 10,
                        children: [
                          widget.showBiometric
                              ? _IconButton(
                                  enabled:
                                      widget.enabled &&
                                      widget.onBiometric != null,
                                  icon: widget.biometricIcon,
                                  onTap: () {
                                    if (widget.enabled) {
                                      widget.onBiometric?.call();
                                    }
                                  },
                                  size: size,
                                  color: scheme.accentText,
                                  iconSize: 28,
                                )
                              : SizedBox(width: size, height: size),
                          digit('0'),
                          _IconButton(
                            enabled: widget.enabled,
                            icon: LucideIcons.delete,
                            onTap: _onBackspace,
                            size: size,
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 16),
          AnimatedOpacity(
            duration: context.motion(const Duration(milliseconds: 200)),
            opacity: widget.error == null ? 0 : 1,
            child: Text(
              widget.error ?? ' ',
              style: context.theme.typography.bodySmall.dangerText,
            ),
          ),
        ],
      ),
    );
    return ExcludeFocus(excluding: !widget.enabled, child: keypad);
  }
}

class _NumButton extends StatelessWidget {
  final bool enabled;
  final String label;
  final VoidCallback onTap;
  final double size;

  const _NumButton({
    required this.enabled,
    required this.label,
    required this.onTap,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    return MInkWell(
      enabled: enabled,
      shape: const CircleBorder(),
      backgroundColor: scheme.fill,
      hoverColor: scheme.fillHover,
      pressedColor: scheme.fillPressed,
      onTap: onTap,
      child: SizedBox(
        width: size,
        height: size,
        child: Center(
          child: Text(label, style: context.theme.typography.displaySmall.text),
        ),
      ),
    );
  }
}

class _IconButton extends StatelessWidget {
  final bool enabled;
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final Color? color;
  final double iconSize;

  const _IconButton({
    required this.enabled,
    required this.icon,
    required this.onTap,
    required this.size,
    this.color,
    this.iconSize = 24,
  });

  @override
  Widget build(BuildContext context) {
    return MInkWell.fade(
      enabled: enabled,
      onTap: onTap,
      child: SizedBox(
        width: size,
        height: size,
        child: Icon(
          icon,
          size: iconSize,
          color: color ?? context.theme.colors.text,
        ),
      ),
    );
  }
}
