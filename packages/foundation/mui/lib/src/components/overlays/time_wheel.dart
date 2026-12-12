import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

class MTimeWheel extends StatefulWidget {
  const MTimeWheel({
    super.key,
    required this.hour,
    required this.minute,
    required this.onChanged,
    this.onValidityChanged,
  });

  final int hour;
  final int minute;
  final void Function(int hour, int minute) onChanged;
  final ValueChanged<bool>? onValidityChanged;

  @override
  State<MTimeWheel> createState() => _MTimeWheelState();
}

class _MTimeWheelState extends State<MTimeWheel> {
  FixedExtentScrollController? _hours;
  FixedExtentScrollController? _minutes;
  final _hourFocus = FocusNode();
  final _minuteFocus = FocusNode();
  late int _hour;
  late int _minute;
  int? _pendingHour;
  int? _pendingMinute;
  bool _syncScheduled = false;
  bool _hourValid = true;
  bool _minuteValid = true;

  @override
  void initState() {
    super.initState();
    _hour = widget.hour;
    _minute = widget.minute;
  }

  FixedExtentScrollController _ensureHours() =>
      _hours ??= FixedExtentScrollController(initialItem: 2400 + widget.hour);

  FixedExtentScrollController _ensureMinutes() => _minutes ??=
      FixedExtentScrollController(initialItem: 6000 + widget.minute);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.theme.density.mode == MuiDensityMode.touch &&
        !(_hours?.hasClients ?? false)) {
      _pendingHour = widget.hour;
      _pendingMinute = widget.minute;
      _scheduleSync();
    }
  }

  @override
  void didUpdateWidget(covariant MTimeWheel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _hour = widget.hour;
    _minute = widget.minute;
    final hours = _hours;
    final minutes = _minutes;
    if (hours == null && minutes == null) return;
    _pendingHour =
        hours != null &&
            hours.hasClients &&
            hours.selectedItem % 24 == widget.hour
        ? null
        : widget.hour;
    _pendingMinute =
        minutes != null &&
            minutes.hasClients &&
            minutes.selectedItem % 60 == widget.minute
        ? null
        : widget.minute;
    _scheduleSync();
  }

  void _scheduleSync() {
    if (_syncScheduled || (_pendingHour == null && _pendingMinute == null)) {
      return;
    }
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (!mounted) return;
      _pendingHour = _sync(_hours, 24, _pendingHour);
      _pendingMinute = _sync(_minutes, 60, _pendingMinute);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  int? _sync(FixedExtentScrollController? controller, int count, int? value) {
    if (value == null || controller == null) return null;
    if (!controller.hasClients ||
        controller.position.isScrollingNotifier.value) {
      return value;
    }
    final current = controller.selectedItem;
    controller.jumpToItem(current - current % count + value);
    return null;
  }

  @override
  void dispose() {
    _hours?.dispose();
    _minutes?.dispose();
    _hourFocus.dispose();
    _minuteFocus.dispose();
    super.dispose();
  }

  void _stepTouchWheel({required bool isHour, required int delta}) {
    final nextHour = isHour ? (_hour + delta) % 24 : _hour;
    final nextMinute = isHour ? _minute : (_minute + delta) % 60;
    if (nextHour == _hour && nextMinute == _minute) return;
    _hour = nextHour;
    _minute = nextMinute;
    MHaptics.tick(context);
    widget.onChanged(_hour, _minute);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    if (theme.density.mode == MuiDensityMode.pointer) {
      final labels = context.muiL10n;
      Widget field(bool hours) => Expanded(
        child: _TimeField(
          autofocus: hours,
          value: hours ? widget.hour : widget.minute,
          max: hours ? 23 : 59,
          label: hours ? labels.hour : labels.minute,
          error: hours ? labels.invalidHour : labels.invalidMinute,
          onValid: (valid) {
            if (hours) {
              _hourValid = valid;
            } else {
              _minuteValid = valid;
            }
            widget.onValidityChanged?.call(_hourValid && _minuteValid);
          },
          onCommit: (value) {
            if (hours) {
              _hour = value;
            } else {
              _minute = value;
            }
            widget.onChanged(_hour, _minute);
          },
          onStep: (value, direction, accelerated) {
            final hour = hours ? value : _hour;
            final minute = hours ? _minute : value;
            final step = hours
                ? (accelerated ? 180 : 60)
                : (accelerated ? 10 : 1);
            final total = (hour * 60 + minute + direction * step) % (24 * 60);
            _hour = total ~/ 60;
            _minute = total % 60;
            widget.onChanged(_hour, _minute);
            return hours ? _hour : _minute;
          },
        ),
      );
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [field(true), field(false)],
      );
    }
    final labels = context.muiL10n;
    final focusVisible = MInputScope.focusVisibleOf(context);
    final itemHeight = MediaQuery.textScalerOf(context)
        .scale(36)
        .clamp(44.0, double.infinity);
    Widget column({
      required bool isHour,
      required int count,
      required int value,
      required String label,
      required FocusNode focusNode,
      required FixedExtentScrollController controller,
      required ValueChanged<int> onChanged,
      required Alignment alignment,
    }) {
      final fastStep = isHour ? 3 : 10;
      return Expanded(
        child: Semantics(
          label: label,
          value: value.toString().padLeft(2, '0'),
          increasedValue: ((value + 1) % count).toString().padLeft(2, '0'),
          decreasedValue: ((value - 1) % count).toString().padLeft(2, '0'),
          onIncrease: () => _stepTouchWheel(isHour: isHour, delta: 1),
          onDecrease: () => _stepTouchWheel(isHour: isHour, delta: -1),
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                  _stepTouchWheel(isHour: isHour, delta: 1),
              const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                  _stepTouchWheel(isHour: isHour, delta: -1),
              const SingleActivator(
                LogicalKeyboardKey.arrowUp,
                shift: true,
              ): () =>
                  _stepTouchWheel(isHour: isHour, delta: fastStep),
              const SingleActivator(
                LogicalKeyboardKey.arrowDown,
                shift: true,
              ): () =>
                  _stepTouchWheel(isHour: isHour, delta: -fastStep),
              const SingleActivator(LogicalKeyboardKey.pageUp): () =>
                  _stepTouchWheel(isHour: isHour, delta: fastStep),
              const SingleActivator(LogicalKeyboardKey.pageDown): () =>
                  _stepTouchWheel(isHour: isHour, delta: -fastStep),
              const SingleActivator(LogicalKeyboardKey.home): () {
                final current = isHour ? _hour : _minute;
                if (current != 0) {
                  if (isHour) {
                    _hour = 0;
                  } else {
                    _minute = 0;
                  }
                  MHaptics.tick(context);
                  widget.onChanged(_hour, _minute);
                }
              },
              const SingleActivator(LogicalKeyboardKey.end): () {
                final last = count - 1;
                final current = isHour ? _hour : _minute;
                if (current != last) {
                  if (isHour) {
                    _hour = last;
                  } else {
                    _minute = last;
                  }
                  MHaptics.tick(context);
                  widget.onChanged(_hour, _minute);
                }
              },
            },
            child: Focus(
              focusNode: focusNode,
              child: ListenableBuilder(
                listenable: focusNode,
                builder: (context, child) => DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: MuiShape.decoration(
                    borderRadius: BorderRadius.circular(
                      MuiRadius.forHeight(itemHeight),
                    ),
                    side: focusVisible && focusNode.hasPrimaryFocus
                        ? BorderSide(color: theme.colors.focus, width: 2)
                        : BorderSide.none,
                  ),
                  child: child,
                ),
                child: ExcludeSemantics(
                  child: ListWheelScrollView.useDelegate(
                    controller: controller,
                    itemExtent: itemHeight,
                    physics: const FixedExtentScrollPhysics(),
                    diameterRatio: 1.6,
                    overAndUnderCenterOpacity: 0.28,
                    onSelectedItemChanged: (index) => onChanged(index % count),
                    childDelegate: ListWheelChildLoopingListDelegate(
                      children: [
                        for (var v = 0; v < count; v++)
                          Padding(
                            padding: const .symmetric(horizontal: 22),
                            child: Align(
                              alignment: alignment,
                              child: Text(
                                v.toString().padLeft(2, '0'),
                                style: theme
                                    .typography
                                    .headlineMedium
                                    .text
                                    .tabular,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return NotificationListener<ScrollEndNotification>(
      onNotification: (_) {
        _scheduleSync();
        return false;
      },
      child: SizedBox(
        height: 4 * itemHeight,
        child: Stack(
          alignment: .center,
          children: [
            Container(
              height: itemHeight,
              decoration: MuiShape.decoration(
                color: theme.colors.selected,
                borderRadius: BorderRadius.circular(
                  MuiRadius.forHeight(itemHeight),
                ),
              ),
            ),
            ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) => LinearGradient(
                begin: .topCenter,
                end: .bottomCenter,
                stops: const [0, 0.25, 0.75, 1],
                colors: [
                  theme.colors.text.withValues(alpha: 0),
                  theme.colors.text,
                  theme.colors.text,
                  theme.colors.text.withValues(alpha: 0),
                ],
              ).createShader(bounds),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  children: [
                    column(
                      isHour: true,
                      count: 24,
                      value: widget.hour,
                      label: labels.hour,
                      focusNode: _hourFocus,
                      controller: _ensureHours(),
                      onChanged: (hour) {
                        if (_pendingHour == null && hour != _hour) {
                          _hour = hour;
                          MHaptics.tick(context);
                          widget.onChanged(_hour, _minute);
                        }
                      },
                      alignment: .centerRight,
                    ),
                    column(
                      isHour: false,
                      count: 60,
                      value: widget.minute,
                      label: labels.minute,
                      focusNode: _minuteFocus,
                      controller: _ensureMinutes(),
                      onChanged: (minute) {
                        if (_pendingMinute == null && minute != _minute) {
                          _minute = minute;
                          MHaptics.tick(context);
                          widget.onChanged(_hour, _minute);
                        }
                      },
                      alignment: .centerLeft,
                    ),
                  ],
                ),
              ),
            ),
            IgnorePointer(
              child: Text(':', style: theme.typography.headlineMedium.text),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimeField extends StatefulWidget {
  const _TimeField({
    required this.value,
    required this.max,
    required this.label,
    required this.error,
    required this.onValid,
    required this.onCommit,
    required this.onStep,
    this.autofocus = false,
  });
  final bool autofocus;
  final int value;
  final int max;
  final String label;
  final String error;
  final ValueChanged<bool> onValid;
  final ValueChanged<int> onCommit;
  final int Function(int value, int direction, bool accelerated) onStep;

  @override
  State<_TimeField> createState() => _TimeFieldState();
}

class _TimeFieldState extends State<_TimeField> {
  late final _text = TextEditingController(text: _format(widget.value));
  final _focus = FocusNode();
  bool _edited = false;
  bool _valid = true;
  late int _committed = widget.value;
  String _format(int value) => value.toString().padLeft(2, '0');

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focusChanged);
    if (widget.autofocus) {
      _text.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _text.text.length,
      );
    }
  }

  void _focusChanged() {
    if (!_focus.hasFocus) _commit();
  }

  int get _parsed {
    final value = int.tryParse(_text.text);
    return value != null && value >= 0 && value <= widget.max
        ? value
        : widget.value;
  }

  void _commit() {
    if (!_edited || !_valid) return;
    _edited = false;
    final value = _parsed;
    _text.text = _format(value);
  }

  void _step(int direction, bool accelerated) {
    if (!_valid) return;
    final value = _parsed;
    _edited = false;
    final next = widget.onStep(value, direction, accelerated);
    _committed = next;
    _text.text = _format(next);
  }

  @override
  void didUpdateWidget(_TimeField oldWidget) {
    super.didUpdateWidget(oldWidget);
    _committed = widget.value;
    if (_valid &&
        oldWidget.value != widget.value &&
        (!_edited || int.tryParse(_text.text) != widget.value)) {
      _edited = false;
      _text.text = _format(widget.value);
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.enter): _commit,
      const SingleActivator(LogicalKeyboardKey.numpadEnter): _commit,
      for (final shift in [false, true]) ...{
        SingleActivator(LogicalKeyboardKey.arrowUp, shift: shift): () =>
            _step(1, shift),
        SingleActivator(LogicalKeyboardKey.arrowDown, shift: shift): () =>
            _step(-1, shift),
      },
    },
    child: MField(
      controller: _text,
      focusNode: _focus,
      autofocus: widget.autofocus,
      label: widget.label,
      errorText: _valid ? null : widget.error,
      minHeight: context.theme.density.fieldMin,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      showClear: false,
      onChanged: (text) {
        _edited = true;
        final value = int.tryParse(text);
        final valid =
            RegExp(r'^\d{1,2}$').hasMatch(text) &&
            value != null &&
            value <= widget.max;
        if (valid != _valid) {
          setState(() => _valid = valid);
          widget.onValid(valid);
        }
        if (valid && value != _committed) {
          widget.onCommit(_committed = value);
        }
      },
      onSubmitted: (_) => _commit(),
    ),
  );
}
