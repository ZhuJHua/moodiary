import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/foundation/back_gesture.dart';

typedef MDateRange = ({DateTime start, DateTime end});

/// A cleared range has a null value. Dismissing the route returns null itself.
class MDateRangeResult {
  const MDateRangeResult(this.range);
  final MDateRange? range;
}

abstract final class MDatePicker {
  static Future<DateTime?> show(
    BuildContext context, {
    required DateTime initial,
    required DateTime first,
    required DateTime last,
    MOverlayAnchor? anchor,
  }) async {
    final result = await _showCalendar(
      context,
      first,
      last,
      (start: initial, end: initial),
      false,
      anchor,
    );
    return result?.range?.start;
  }
}

abstract final class MDateRangePicker {
  static Future<MDateRangeResult?> show(
    BuildContext context, {
    MDateRange? initial,
    required DateTime first,
    required DateTime last,
    MOverlayAnchor? anchor,
  }) => _showCalendar(context, first, last, initial, true, anchor);
}

DateTime _day(DateTime value) => DateTime(value.year, value.month, value.day);

Future<T?> _showPicker<T>(
  BuildContext context, {
  MOverlayAnchor? anchor,
  required WidgetBuilder builder,
}) {
  final motion = context.theme.motion;
  final animationStyle = AnimationStyle(
    duration: motion.enter,
    reverseDuration: motion.exit,
    curve: motion.enterCurve,
    reverseCurve: motion.exitCurve,
  );
  if (context.theme.density.mode == MuiDensityMode.pointer && anchor != null) {
    return MPopover.show<T>(
      context,
      anchor: anchor,
      rootNavigator: true,
      animationStyle: animationStyle,
      builder: (context) => MPredictiveBack(
        child: Semantics(
          namesRoute: true,
          explicitChildNodes: true,
          label: MuiLocalizations.of(context, allowFallback: true).dialogLabel,
          child: SizedBox(width: 344, child: builder(context)),
        ),
      ),
    );
  }
  return MSheet.show<T>(
    context,
    builder: builder,
    width: 344,
    animationStyle: animationStyle,
  );
}

Future<MDateRangeResult?> _showCalendar(
  BuildContext context,
  DateTime first,
  DateTime last,
  MDateRange? initial,
  bool range,
  MOverlayAnchor? anchor,
) => _showPicker(
  context,
  anchor: anchor,
  builder: (_) => _Calendar(
    first: _day(first),
    last: _day(last),
    initial: initial,
    range: range,
  ),
);

abstract final class MTimePicker {
  static Future<({int hour, int minute})?> show(
    BuildContext context, {
    required int hour,
    required int minute,
    MOverlayAnchor? anchor,
  }) {
    var valid = true;
    return _showPicker(
      context,
      anchor: anchor,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => MSheetScaffold<({int hour, int minute})>(
          actions: [
            MAction(label: context.muiL10n.cancel, role: .cancel),
            MAction(
              label: context.muiL10n.ok,
              role: .confirm,
              isPrimary: true,
              enabled: valid,
              value: (hour: hour, minute: minute),
            ),
          ],
          child: MTimeWheel(
            hour: hour,
            minute: minute,
            onValidityChanged: (value) => update(() => valid = value),
            onChanged: (hours, minutes) => update(() {
              hour = hours;
              minute = minutes;
            }),
          ),
        ),
      ),
    );
  }
}

class _Calendar extends StatefulWidget {
  const _Calendar({
    required this.first,
    required this.last,
    required this.initial,
    required this.range,
  });
  final DateTime first, last;
  final MDateRange? initial;
  final bool range;
  @override
  State<_Calendar> createState() => _CalendarState();
}

enum _Mode { calendar, years, input }

class _CalendarState extends State<_Calendar> {
  final focus = FocusNode();
  final startText = TextEditingController(), endText = TextEditingController();
  late DateTime? start = widget.initial == null
      ? null
      : _day(widget.initial!.start);
  late DateTime? end = widget.initial == null
      ? null
      : _day(widget.initial!.end);
  late DateTime cursor = _bound(start ?? _day(DateTime.now()));
  _Mode mode = .calendar;
  bool startEdited = false, endEdited = false;
  double dragDistance = 0;
  DateTime? hovered;
  Locale? _locale;
  late DateFormat format, _fullDateFormat, _monthFormat;
  late NumberFormat _dayFormat;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = Localizations.localeOf(context);
    if (locale == _locale) return;
    _locale = locale;
    final name = locale.toString();
    format = DateFormat.yMd(name);
    _fullDateFormat = DateFormat.yMMMMEEEEd(name);
    _monthFormat = DateFormat.yMMMM(name);
    _dayFormat = NumberFormat.decimalPattern(name);
  }

  DateTime _bound(DateTime date) => date.isBefore(widget.first)
      ? widget.first
      : date.isAfter(widget.last)
      ? widget.last
      : date;
  bool _allowed(DateTime? date) => date != null && _bound(date) == date;
  int get days => DateTime(cursor.year, cursor.month + 1, 0).day;
  int get firstWeekday => format.dateSymbols.FIRSTDAYOFWEEK + 1;

  @override
  void dispose() {
    focus.dispose();
    startText.dispose();
    endText.dispose();
    super.dispose();
  }

  void _select(DateTime date) {
    setState(() {
      cursor = date;
      if (!widget.range ||
          start == null ||
          end != null ||
          date.isBefore(start!)) {
        start = date;
        end = widget.range ? null : date;
      } else {
        end = date;
      }
    });
    focus.requestFocus();
  }

  void _move(DateTime date) => setState(() => cursor = _bound(date));
  void _month(int delta) {
    final last = DateTime(cursor.year, cursor.month + delta + 1, 0);
    _move(DateTime(last.year, last.month, cursor.day.clamp(1, last.day)));
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    final keyboard = HardwareKeyboard.instance;
    final byYear =
        (key == LogicalKeyboardKey.pageUp ||
            key == LogicalKeyboardKey.pageDown) &&
        keyboard.isShiftPressed;
    if (event is KeyUpEvent ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed ||
        (keyboard.isShiftPressed && !byYear)) {
      return .ignored;
    }
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft => -1,
      LogicalKeyboardKey.arrowRight => 1,
      LogicalKeyboardKey.arrowUp => -7,
      LogicalKeyboardKey.arrowDown => 7,
      _ => null,
    };
    if (step != null) {
      _move(DateTime(cursor.year, cursor.month, cursor.day + step));
    } else if (event.logicalKey == LogicalKeyboardKey.pageUp ||
        event.logicalKey == LogicalKeyboardKey.pageDown) {
      _month(
        (event.logicalKey == LogicalKeyboardKey.pageUp ? -1 : 1) *
            (byYear ? 12 : 1),
      );
    } else if (event.logicalKey == LogicalKeyboardKey.home ||
        event.logicalKey == LogicalKeyboardKey.end) {
      _move(
        DateTime(
          cursor.year,
          cursor.month,
          event.logicalKey == LogicalKeyboardKey.home ? 1 : days,
        ),
      );
    } else if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter ||
        event.logicalKey == LogicalKeyboardKey.space) {
      if (event is KeyDownEvent) _select(cursor);
    } else {
      return .ignored;
    }
    return .handled;
  }

  void _toggleInput() => setState(() {
    if (mode == .input) {
      mode = .calendar;
      cursor = _bound(start ?? cursor);
      return;
    }
    startText.text = start == null ? '' : format.format(start!);
    endText.text = end == null ? '' : format.format(end!);
    startEdited = endEdited = false;
    mode = .input;
  });

  Widget _field(bool ending) {
    final controller = ending ? endText : startText;
    final date = ending ? end : start;
    final strings = context.muiL10n;
    return MField(
      controller: controller,
      label: ending
          ? strings.endDate
          : widget.range
          ? strings.startDate
          : strings.date,
      hintText: format.pattern,
      keyboardType: TextInputType.datetime,
      errorText:
          (controller.text.isNotEmpty || (ending ? endEdited : startEdited)) &&
              !_allowed(date)
          ? strings.invalidDate
          : ending && start != null && end != null && end!.isBefore(start!)
          ? strings.reversedRange
          : null,
      onChanged: (text) => setState(() {
        final parsed = format.tryParseStrict(text.trim());
        if (ending) {
          endEdited = true;
          end = parsed;
        } else {
          startEdited = true;
          start = parsed;
          if (!widget.range) end = parsed;
        }
      }),
    );
  }

  Widget _cell(DateTime date, DateTime today) {
    final colors = context.theme.colors;
    final strings = context.muiL10n;
    final active = date == start || date == end;
    final isToday = date == today;
    final inside =
        widget.range &&
        start != null &&
        end != null &&
        !date.isBefore(start!) &&
        !date.isAfter(end!);
    final enabled = _allowed(date);
    final label = [
      _fullDateFormat.format(date),
      if (isToday) strings.today,
      if (widget.range && date == start) strings.startDate,
      if (widget.range && date == end) strings.endDate,
      if (inside && !active) strings.inRange,
    ].join(', ');
    final focused = date == cursor && focus.hasFocus;
    final showFocusRing = focused && MInputScope.focusVisibleOf(context);
    final band = colors.selected;
    return Semantics(
      label: label,
      button: true,
      enabled: enabled,
      selected: active || inside,
      focused: focused,
      excludeSemantics: true,
      onTap: enabled ? () => _select(date) : null,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: enabled ? (_) => setState(() => hovered = date) : null,
        onExit: (_) {
          if (hovered == date) setState(() => hovered = null);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? () => _select(date) : null,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: inside && start != end
                  ? LinearGradient(
                      stops: const [0.5, 0.5],
                      colors: [
                        date == start ? band.withValues(alpha: 0) : band,
                        date == end ? band.withValues(alpha: 0) : band,
                      ],
                    )
                  : null,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active
                    ? colors.accent
                    : hovered == date
                    ? colors.text.withValues(
                        alpha: context.theme.states.hoverOpacity,
                      )
                    : null,
                border: showFocusRing
                    ? Border.all(
                        color: active ? colors.onAccent : colors.focus,
                        width: context.theme.borders.focusRing,
                      )
                    : null,
              ),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _dayFormat.format(date.day),
                    style:
                        (isToday
                                ? context.theme.typography.bodyMedium.emphasized
                                : context.theme.typography.bodyMedium)
                            .text
                            .copyWith(
                              color: !enabled
                                  ? colors.text.withValues(
                                      alpha:
                                          context.theme.states.disabledOpacity,
                                    )
                                  : active
                                  ? colors.onAccent
                                  : isToday
                                  ? colors.accentText
                                  : colors.text,
                              decoration: isToday
                                  ? TextDecoration.underline
                                  : null,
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

  Widget _grid() {
    final today = _day(DateTime.now());
    final offset =
        (DateTime(cursor.year, cursor.month).weekday - firstWeekday) % 7;
    final height = MediaQuery.textScalerOf(context)
        .scale(22)
        .clamp(context.theme.density.mode == .touch ? 44.0 : 36.0, 80.0);
    return Focus(
      focusNode: focus,
      autofocus: true,
      onKeyEvent: _key,
      onFocusChange: (_) {
        if (mounted) setState(() {});
      },
      child: GestureDetector(
        onHorizontalDragStart: (_) => dragDistance = 0,
        onHorizontalDragUpdate: (details) => dragDistance += details.delta.dx,
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          final distance = dragDistance.abs() >= 32 ? dragDistance : velocity;
          if (distance != 0) _month(distance < 0 ? 1 : -1);
        },
        child: Column(
          children: [
            Row(
              children: [
                for (var index = 0; index < 7; index++)
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          format.dateSymbols.NARROWWEEKDAYS[(firstWeekday +
                                  index) %
                              7],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            for (var week = 0; week < 6; week++)
              Row(
                children: [
                  for (var column = 0; column < 7; column++)
                    Expanded(
                      child: SizedBox(
                        height: height,
                        child: switch (week * 7 + column - offset + 1) {
                          final day when day > 0 && day <= days => _cell(
                            DateTime(cursor.year, cursor.month, day),
                            today,
                          ),
                          _ => null,
                        },
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.muiL10n;
    final valid = _allowed(start) && _allowed(end) && !end!.isBefore(start!);
    final monthLabel = _monthFormat.format(cursor);
    return MSheetScaffold<MDateRangeResult>(
      actions: [
        MAction(label: strings.cancel, role: .cancel),
        MAction(
          label: strings.ok,
          role: .confirm,
          isPrimary: true,
          enabled: valid,
          value: valid ? MDateRangeResult((start: start!, end: end!)) : null,
        ),
      ],
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        spacing: 8,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Semantics(
                    liveRegion: true,
                    child: MButton(
                      label: monthLabel,
                      variant: .plain,
                      icon: const Icon(LucideIcons.chevronsUpDown),
                      onPressed: () => setState(
                        () => mode = mode == .years ? .calendar : .years,
                      ),
                    ),
                  ),
                ),
              ),
              if (mode == .calendar) ...[
                MIconButton(
                  icon: const Icon(LucideIcons.chevronLeft),
                  tooltip: strings.previousMonth,
                  onPressed:
                      DateTime(cursor.year, cursor.month).isAfter(widget.first)
                      ? () => _month(-1)
                      : null,
                ),
                MIconButton(
                  icon: const Icon(LucideIcons.chevronRight),
                  tooltip: strings.nextMonth,
                  onPressed:
                      !DateTime(
                        cursor.year,
                        cursor.month + 1,
                      ).isAfter(widget.last)
                      ? () => _month(1)
                      : null,
                ),
              ],
              MIconButton(
                icon: Icon(
                  mode == .input
                      ? LucideIcons.calendarDays
                      : LucideIcons.keyboard,
                ),
                tooltip: mode == .input ? strings.calendar : strings.input,
                onPressed: _toggleInput,
              ),
            ],
          ),
          if (widget.range && widget.initial != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: MButton(
                label: strings.clearRange,
                variant: .plain,
                onPressed: () =>
                    Navigator.pop(context, const MDateRangeResult(null)),
              ),
            ),
          if (mode == .input) ...[
            _field(false),
            if (widget.range) _field(true),
          ] else if (mode == .years)
            _Years(
              first: widget.first.year,
              last: widget.last.year,
              current: cursor.year,
              onSelect: (year) {
                _month(12 * (year - cursor.year));
                setState(() => mode = .calendar);
              },
            )
          else
            _grid(),
        ],
      ),
    );
  }
}

class _Years extends StatefulWidget {
  const _Years({
    required this.first,
    required this.last,
    required this.current,
    required this.onSelect,
  });
  final int first, last, current;
  final ValueChanged<int> onSelect;
  @override
  State<_Years> createState() => _YearsState();
}

class _YearsState extends State<_Years> {
  static const _rowHeight = 72.0;
  late final controller = ScrollController(
    initialScrollOffset: ((widget.current - widget.first) ~/ 3) * _rowHeight,
  );
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 3 * _rowHeight,
    child: GridView.builder(
      controller: controller,
      itemCount: widget.last - widget.first + 1,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisExtent: _rowHeight,
      ),
      itemBuilder: (_, index) {
        final year = widget.first + index;
        return MButton(
          label: year.toString(),
          variant: year == widget.current ? .tonal : .plain,
          onPressed: () => widget.onSelect(year),
        );
      },
    ),
  );
}
