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
  int? _pendingHour;
  int? _pendingMinute;
  bool _syncScheduled = false;
  bool _hourValid = true;
  bool _minuteValid = true;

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
          onCommit: (value) => widget.onChanged(
            hours ? value : widget.hour,
            hours ? widget.minute : value,
          ),
          onStep: (value, direction, accelerated) {
            final hour = hours ? value : widget.hour;
            final minute = hours ? widget.minute : value;
            final step = hours
                ? (accelerated ? 180 : 60)
                : (accelerated ? 10 : 1);
            final total = (hour * 60 + minute + direction * step) % (24 * 60);
            widget.onChanged(total ~/ 60, total % 60);
          },
        ),
      );
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [field(true), field(false)],
      );
    }
    final itemHeight = MediaQuery.textScalerOf(context)
        .scale(36)
        .clamp(44.0, double.infinity);
    Widget column(
      int count,
      FixedExtentScrollController controller,
      ValueChanged<int> onChanged, {
      required Alignment alignment,
    }) => Expanded(
      child: ListWheelScrollView.useDelegate(
        controller: controller,
        itemExtent: itemHeight,
        physics: const FixedExtentScrollPhysics(),
        diameterRatio: 1.6,
        overAndUnderCenterOpacity: 0.28,
        onSelectedItemChanged: (index) => onChanged(index % count),
        childDelegate: ListWheelChildLoopingListDelegate(
          children: [
            for (var value = 0; value < count; value++)
              Padding(
                padding: const .symmetric(horizontal: 22),
                child: Align(
                  alignment: alignment,
                  child: Text(
                    value.toString().padLeft(2, '0'),
                    style: theme.typography.headlineMedium.text.tabular,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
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
              child: Row(
                children: [
                  column(24, _ensureHours(), (hour) {
                    if (_pendingHour == null && hour != widget.hour) {
                      MHaptics.tick(context);
                      widget.onChanged(hour, widget.minute);
                    }
                  }, alignment: .centerRight),
                  column(60, _ensureMinutes(), (minute) {
                    if (_pendingMinute == null && minute != widget.minute) {
                      MHaptics.tick(context);
                      widget.onChanged(widget.hour, minute);
                    }
                  }, alignment: .centerLeft),
                ],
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
  final void Function(int value, int direction, bool accelerated) onStep;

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
    _text.text = _format(value);
    widget.onStep(value, direction, accelerated);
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
