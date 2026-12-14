import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

class MTimeWheel extends StatefulWidget {
  const MTimeWheel({
    super.key,
    required this.hour,
    required this.minute,
    required this.onChanged,
    this.onValidityChanged,
    this.fadeColor,
  });

  /// Surface behind the wheel. Defaults to the raised surface color.
  final Color? fadeColor;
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
  late final _hour = ValueNotifier(widget.hour);
  late final _minute = ValueNotifier(widget.minute);
  int? _pendingHour;
  int? _pendingMinute;
  bool _syncScheduled = false;
  bool _syncing = false;
  double? _lastItemHeight;
  bool _hourValid = true;
  bool _minuteValid = true;

  double _itemHeightOf(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(36).clamp(44.0, double.infinity);

  FixedExtentScrollController _ensureHours() =>
      _hours ??= FixedExtentScrollController(initialItem: 2400 + _hour.value);

  FixedExtentScrollController _ensureMinutes() => _minutes ??=
      FixedExtentScrollController(initialItem: 6000 + _minute.value);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final itemHeight = _itemHeightOf(context);
    final heightChanged =
        _lastItemHeight != null && _lastItemHeight != itemHeight;
    _lastItemHeight = itemHeight;
    if (context.theme.density.mode == MuiDensityMode.touch &&
        (!(_hours?.hasClients ?? false) || heightChanged)) {
      _pendingHour = _hour.value;
      _pendingMinute = _minute.value;
      _scheduleSync();
    }
  }

  @override
  void didUpdateWidget(covariant MTimeWheel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final hourChanged = widget.hour != oldWidget.hour;
    final minuteChanged = widget.minute != oldWidget.minute;
    if (hourChanged) _hour.value = widget.hour;
    if (minuteChanged) _minute.value = widget.minute;
    final hours = _hours;
    final minutes = _minutes;
    if (hours == null && minutes == null) return;
    if (hourChanged) {
      _pendingHour =
          hours != null &&
              hours.hasClients &&
              hours.selectedItem % 24 == _hour.value
          ? null
          : _hour.value;
    }
    if (minuteChanged) {
      _pendingMinute =
          minutes != null &&
              minutes.hasClients &&
              minutes.selectedItem % 60 == _minute.value
          ? null
          : _minute.value;
    }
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
    _syncing = true;
    try {
      controller.jumpToItem(current - current % count + value);
    } finally {
      _syncing = false;
    }
    return null;
  }

  @override
  void dispose() {
    _hour.dispose();
    _minute.dispose();
    _hours?.dispose();
    _minutes?.dispose();
    _hourFocus.dispose();
    _minuteFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    if (theme.density.mode == MuiDensityMode.pointer) {
      final labels = context.muiL10n;
      Widget field(bool hours) => Expanded(
        child: _TimeField(
          autofocus: hours,
          value: hours ? _hour.value : _minute.value,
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
              _hour.value = value;
            } else {
              _minute.value = value;
            }
            widget.onChanged(_hour.value, _minute.value);
          },
          onStep: (value, direction, accelerated) {
            final hour = hours ? value : _hour.value;
            final minute = hours ? _minute.value : value;
            final step = hours
                ? (accelerated ? 180 : 60)
                : (accelerated ? 10 : 1);
            final total = (hour * 60 + minute + direction * step) % (24 * 60);
            setState(() {
              _hour.value = total ~/ 60;
              _minute.value = total % 60;
            });
            widget.onChanged(_hour.value, _minute.value);
            return hours ? _hour.value : _minute.value;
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
    final itemHeight = _itemHeightOf(context);
    final rowStyle = theme.typography.headlineMedium.text.tabular;
    final fade = widget.fadeColor ?? theme.colors.raised;
    Widget column({
      required bool isHour,
      required int count,
      required ValueNotifier<int> selection,
      required String label,
      required FocusNode focusNode,
      required FixedExtentScrollController controller,
      required ValueChanged<int> onChanged,
      required Alignment alignment,
    }) {
      final fastStep = isHour ? 3 : 10;
      void step(int delta) {
        if (isHour) {
          _pendingHour = null;
        } else {
          _pendingMinute = null;
        }
        final current = controller.selectedItem;
        final aligned = current - current % count + selection.value;
        controller.jumpToItem(aligned + delta);
      }

      return Expanded(
        child: ValueListenableBuilder<int>(
          valueListenable: selection,
          builder: (context, value, child) => Semantics(
            label: label,
            value: value.toString().padLeft(2, '0'),
            increasedValue: ((value + 1) % count).toString().padLeft(2, '0'),
            decreasedValue: ((value - 1) % count).toString().padLeft(2, '0'),
            onIncrease: () => step(1),
            onDecrease: () => step(-1),
            child: child,
          ),
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.arrowUp): () => step(1),
              const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                  step(-1),
              const SingleActivator(
                LogicalKeyboardKey.arrowUp,
                shift: true,
              ): () =>
                  step(fastStep),
              const SingleActivator(
                LogicalKeyboardKey.arrowDown,
                shift: true,
              ): () =>
                  step(-fastStep),
              const SingleActivator(LogicalKeyboardKey.pageUp): () =>
                  step(fastStep),
              const SingleActivator(LogicalKeyboardKey.pageDown): () =>
                  step(-fastStep),
              const SingleActivator(LogicalKeyboardKey.home): () =>
                  step(-selection.value),
              const SingleActivator(LogicalKeyboardKey.end): () =>
                  step(count - 1 - selection.value),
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
                    childDelegate: ListWheelChildBuilderDelegate(
                      builder: (_, index) => Padding(
                        padding: const .symmetric(horizontal: 22),
                        child: Align(
                          alignment: alignment,
                          child: Text(
                            (index % count).toString().padLeft(2, '0'),
                            style: rowStyle,
                          ),
                        ),
                      ),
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
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                children: [
                  column(
                    isHour: true,
                    count: 24,
                    selection: _hour,
                    label: labels.hour,
                    focusNode: _hourFocus,
                    controller: _ensureHours(),
                    onChanged: (hour) {
                      if (!_syncing &&
                          _pendingHour == null &&
                          hour != _hour.value) {
                        _hour.value = hour;
                        MHaptics.tick(context);
                        widget.onChanged(_hour.value, _minute.value);
                      }
                    },
                    alignment: .centerRight,
                  ),
                  column(
                    isHour: false,
                    count: 60,
                    selection: _minute,
                    label: labels.minute,
                    focusNode: _minuteFocus,
                    controller: _ensureMinutes(),
                    onChanged: (minute) {
                      if (!_syncing &&
                          _pendingMinute == null &&
                          minute != _minute.value) {
                        _minute.value = minute;
                        MHaptics.tick(context);
                        widget.onChanged(_hour.value, _minute.value);
                      }
                    },
                    alignment: .centerLeft,
                  ),
                ],
              ),
            ),
            for (final top in [true, false])
              Positioned(
                left: 0,
                right: 0,
                top: top ? 0 : null,
                bottom: top ? null : 0,
                height: itemHeight,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: top ? .topCenter : .bottomCenter,
                        end: top ? .bottomCenter : .topCenter,
                        colors: [fade, fade.withValues(alpha: 0)],
                      ),
                    ),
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
  late int _committed;
  String _format(int value) => value.toString().padLeft(2, '0');

  @override
  void initState() {
    super.initState();
    _committed = widget.value;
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
    if (_valid && _committed != widget.value) {
      _edited = false;
      _text.text = _format(widget.value);
    }
    _committed = widget.value;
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
