import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

class MTimeWheel extends StatefulWidget {
  const MTimeWheel({
    super.key,
    required this.hour,
    required this.minute,
    required this.onChanged,
  });

  final int hour;
  final int minute;
  final void Function(int hour, int minute) onChanged;

  @override
  State<MTimeWheel> createState() => _MTimeWheelState();
}

class _MTimeWheelState extends State<MTimeWheel> {
  late final _hours = FixedExtentScrollController(
    initialItem: 2400 + widget.hour,
  );
  late final _minutes = FixedExtentScrollController(
    initialItem: 6000 + widget.minute,
  );
  int? _pendingHour;
  int? _pendingMinute;
  bool _syncScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.theme.density.mode == MuiInputMode.touch &&
        !_hours.hasClients) {
      _pendingHour = widget.hour;
      _pendingMinute = widget.minute;
      _scheduleSync();
    }
  }

  @override
  void didUpdateWidget(covariant MTimeWheel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _pendingHour = _hours.hasClients && _hours.selectedItem % 24 == widget.hour
        ? null
        : widget.hour;
    _pendingMinute =
        _minutes.hasClients && _minutes.selectedItem % 60 == widget.minute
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

  int? _sync(FixedExtentScrollController controller, int count, int? value) {
    if (value == null) return null;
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
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    if (theme.density.mode == MuiInputMode.pointer) {
      final labels = MaterialLocalizations.of(context);
      Widget field(bool hours) => Flexible(
        child: _TimeField(
          value: hours ? widget.hour : widget.minute,
          max: hours ? 23 : 59,
          label: hours
              ? labels.timePickerHourLabel
              : labels.timePickerMinuteLabel,
          onCommit: (value) => widget.onChanged(
            hours ? value : widget.hour,
            hours ? widget.minute : value,
          ),
          onStep: (value, direction, accelerated) {
            final hour = hours ? value : widget.hour;
            final minute = hours ? widget.minute : value;
            final step = accelerated
                ? 10
                : hours
                ? 60
                : 1;
            final total = (hour * 60 + minute + direction * step) % (24 * 60);
            widget.onChanged(total ~/ 60, total % 60);
          },
        ),
      );
      return Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [field(true), const Text(':'), field(false)],
      );
    }
    Widget column(
      int count,
      FixedExtentScrollController controller,
      ValueChanged<int> onChanged, {
      required Alignment alignment,
    }) => Expanded(
      child: ListWheelScrollView.useDelegate(
        controller: controller,
        itemExtent: 44,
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
                    style: theme.typography.headlineMedium.onSurface.tabular,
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
        height: 176,
        child: Stack(
          alignment: .center,
          children: [
            Container(
              height: 44,
              decoration: BoxDecoration(
                color: theme.colors.surfaceContainerHighest,
                borderRadius: .circular(theme.radii.md),
              ),
            ),
            ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) => LinearGradient(
                begin: .topCenter,
                end: .bottomCenter,
                stops: const [0, 0.25, 0.75, 1],
                colors: [
                  theme.colors.onSurface.withValues(alpha: 0),
                  theme.colors.onSurface,
                  theme.colors.onSurface,
                  theme.colors.onSurface.withValues(alpha: 0),
                ],
              ).createShader(bounds),
              child: Row(
                children: [
                  column(24, _hours, (hour) {
                    if (_pendingHour == null && hour != widget.hour) {
                      widget.onChanged(hour, widget.minute);
                    }
                  }, alignment: .centerRight),
                  column(60, _minutes, (minute) {
                    if (_pendingMinute == null && minute != widget.minute) {
                      widget.onChanged(widget.hour, minute);
                    }
                  }, alignment: .centerLeft),
                ],
              ),
            ),
            IgnorePointer(
              child: Text(
                ':',
                style: theme.typography.headlineMedium.onSurface,
              ),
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
    required this.onCommit,
    required this.onStep,
  });
  final int value;
  final int max;
  final String label;
  final ValueChanged<int> onCommit;
  final void Function(int value, int direction, bool accelerated) onStep;

  @override
  State<_TimeField> createState() => _TimeFieldState();
}

class _TimeFieldState extends State<_TimeField> {
  late final _text = TextEditingController(text: _format(widget.value));
  final _focus = FocusNode();
  bool _edited = false;
  String _format(int value) => value.toString().padLeft(2, '0');

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focusChanged);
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
    if (!_edited) return;
    _edited = false;
    final value = _parsed;
    _text.text = _format(value);
    if (value != widget.value) widget.onCommit(value);
  }

  void _step(int direction, bool accelerated) {
    final value = _parsed;
    _edited = false;
    _text.text = _format(value);
    widget.onStep(value, direction, accelerated);
  }

  @override
  void didUpdateWidget(_TimeField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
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
    child: SizedBox(
      width: 80,
      child: MField(
        controller: _text,
        focusNode: _focus,
        label: widget.label,
        minHeight: context.theme.density.fieldMin,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        showClear: false,
        onChanged: (_) => _edited = true,
        onSubmitted: (_) => _commit(),
      ),
    ),
  );
}
