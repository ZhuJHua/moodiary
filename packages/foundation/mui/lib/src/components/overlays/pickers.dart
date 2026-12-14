import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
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
  }) async {
    var valid = true;
    final confirmed = await _showPicker<bool>(
      context,
      anchor: anchor,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => MSheetScaffold<bool>(
          actions: [
            MAction(label: context.muiL10n.cancel, role: .cancel),
            MAction(
              label: context.muiL10n.ok,
              role: .confirm,
              isPrimary: true,
              enabled: valid,
              value: true,
            ),
          ],
          child: MTimeWheel(
            hour: hour,
            minute: minute,
            onValidityChanged: (value) {
              if (valid != value) update(() => valid = value);
            },
            onChanged: (hours, minutes) {
              hour = hours;
              minute = minutes;
            },
          ),
        ),
      ),
    );
    return confirmed == true ? (hour: hour, minute: minute) : null;
  }
}

typedef _DayLabel = ({DateTime date, String number, String full});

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
  final _cursorCell = GlobalKey();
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
  final hovered = ValueNotifier<DateTime?>(null);
  List<_DayLabel>? _labels;

  List<_DayLabel> get _monthLabels {
    final first = DateTime(cursor.year, cursor.month);
    if (_labels?.first.date != first) {
      _labels = List.generate(days, (index) {
        final date = DateTime(cursor.year, cursor.month, index + 1);
        return (
          date: date,
          number: _dayFormat.format(date.day),
          full: _fullDateFormat.format(date),
        );
      });
    }
    return _labels!;
  }

  Locale? _locale;
  late DateFormat format,
      _fullDateFormat,
      _monthFormat,
      _shortMonthDayFormat,
      _shortYearMonthDayFormat,
      _weekdayFormat,
      _abbrMonthFormat;
  late NumberFormat _dayFormat;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = Localizations.localeOf(context);
    if (locale == _locale) return;
    _locale = locale;
    _labels = null;
    final name = locale.toString();
    format = DateFormat.yMd(name);
    _fullDateFormat = DateFormat.yMMMMEEEEd(name);
    _monthFormat = DateFormat.yMMMM(name);
    _shortMonthDayFormat = DateFormat.MMMd(name);
    _shortYearMonthDayFormat = DateFormat.yMMMd(name);
    _weekdayFormat = DateFormat.EEEE(name);
    _abbrMonthFormat = DateFormat.MMM(name);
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

  String _compactDate(DateTime date, {required bool includeYear}) => includeYear
      ? _shortYearMonthDayFormat.format(date)
      : _shortMonthDayFormat.format(date);

  @override
  void dispose() {
    hovered.dispose();
    focus.dispose();
    startText.dispose();
    endText.dispose();
    super.dispose();
  }

  void _select(DateTime date) {
    MHaptics.selection(context);
    setState(() {
      cursor = date;
      if (!widget.range) {
        start = date;
        end = date;
      } else if (start == null || end != null) {
        start = date;
        end = null;
      } else if (date.isBefore(start!)) {
        end = start;
        start = date;
      } else {
        end = date;
      }
    });
    focus.requestFocus();
  }

  void _move(DateTime date) => setState(() {
    final next = _bound(date);
    if (next.year != cursor.year || next.month != cursor.month) {
      hovered.value = null;
    }
    cursor = next;
  });
  void _month(int delta) {
    final last = DateTime(cursor.year, cursor.month + delta + 1, 0);
    _move(DateTime(last.year, last.month, cursor.day.clamp(1, last.day)));
  }

  void _jumpToYearMonth(int year, int month) {
    final lastDay = DateTime(year, month + 1, 0).day;
    _move(DateTime(year, month, cursor.day.clamp(1, lastDay)));
  }

  void _jumpToday(DateTime today) {
    setState(() {
      final next = _bound(today);
      if (next.year != cursor.year || next.month != cursor.month) {
        hovered.value = null;
      }
      cursor = next;
      mode = .calendar;
      if (!widget.range && _allowed(today)) {
        start = today;
        end = today;
      }
    });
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
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft => rtl ? 1 : -1,
      LogicalKeyboardKey.arrowRight => rtl ? -1 : 1,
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
      return .handled;
    } else {
      return .ignored;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final cell = _cursorCell.currentContext;
      if (cell != null) Scrollable.ensureVisible(cell, alignment: 0.5);
    });
    return .handled;
  }

  void _toggleInput() => setState(() {
    if (mode == .input) {
      mode = .calendar;
      cursor = _bound(start ?? cursor);
      return;
    }
    hovered.value = null;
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

  Widget _editorialHeader(DateTime today, bool valid) {
    final theme = context.theme;
    final typography = theme.typography;
    final strings = context.muiL10n;
    final pointer = theme.density.mode == .pointer;

    final String titleText;
    final String? subtitleText;
    if (widget.range) {
      if (start != null && end != null) {
        if (start == end) {
          titleText = _compactDate(
            start!,
            includeYear: start!.year != today.year,
          );
          subtitleText = valid ? strings.selectedSingleDay : null;
        } else {
          final showYear =
              start!.year != today.year || end!.year != start!.year;
          titleText =
              '${_compactDate(start!, includeYear: showYear)} – ${_compactDate(end!, includeYear: showYear)}';
          final count =
              DateTime.utc(end!.year, end!.month, end!.day)
                  .difference(
                    DateTime.utc(start!.year, start!.month, start!.day),
                  )
                  .inDays +
              1;
          subtitleText = valid ? strings.selectedDays(count: count) : null;
        }
      } else if (start != null) {
        titleText = _compactDate(
          start!,
          includeYear: start!.year != today.year,
        );
        subtitleText = strings.selectAnotherDate;
      } else {
        titleText = strings.selectDateRange;
        subtitleText = null;
      }
    } else {
      if (start != null) {
        titleText = _shortYearMonthDayFormat.format(start!);
        final weekday = _weekdayFormat.format(start!);
        subtitleText = start == today ? '${strings.today} · $weekday' : weekday;
      } else {
        titleText = strings.selectDate;
        subtitleText = null;
      }
    }

    Widget? trailingAction;
    if (widget.range && (widget.initial != null || start != null)) {
      trailingAction = _QuietHeaderAction(
        label: strings.clearRange,
        onTap: () {
          MHaptics.light(context);
          if (widget.initial != null) {
            Navigator.pop(context, const MDateRangeResult(null));
          } else {
            setState(() {
              start = null;
              end = null;
              startText.clear();
              endText.clear();
              startEdited = false;
              endEdited = false;
            });
          }
        },
      );
    } else if (!widget.range && start != today && _allowed(today)) {
      trailingAction = _QuietHeaderAction(
        label: strings.today,
        onTap: () {
          MHaptics.light(context);
          _jumpToday(today);
        },
      );
    }

    final titleStyle =
        (pointer ? typography.titleMedium : typography.titleLarge)
            .emphasized
            .text
            .tabular;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Expanded(
          child: AnimatedSwitcher(
            duration: context.motion(theme.motion.fast),
            switchInCurve: theme.motion.enterCurve,
            switchOutCurve: theme.motion.exitCurve,
            layoutBuilder: (currentChild, previousChildren) => Stack(
              alignment: AlignmentDirectional.topStart,
              children: [...previousChildren, ?currentChild],
            ),
            child: Column(
              key: ValueKey((titleText, subtitleText)),
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: 2,
              children: [
                Text(
                  titleText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: titleStyle,
                ),
                ExcludeSemantics(
                  excluding: subtitleText == null,
                  child: Text(
                    subtitleText ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: typography.bodySmall.textMuted.tabular,
                  ),
                ),
              ],
            ),
          ),
        ),
        ?trailingAction,
      ],
    );
  }

  Widget _cell(
    _DayLabel day,
    DateTime today, {
    required double cellSize,
    required double cellRadius,
  }) {
    final theme = context.theme;
    final colors = theme.colors;
    final strings = context.muiL10n;
    final date = day.date;
    final isStart = date == start;
    final isEnd = date == end;
    final active = isStart || isEnd;
    final isToday = date == today;
    final inside =
        widget.range &&
        start != null &&
        end != null &&
        !date.isBefore(start!) &&
        !date.isAfter(end!);
    final enabled = _allowed(date);
    final label = [
      day.full,
      if (isToday) strings.today,
      if (widget.range && isStart) strings.startDate,
      if (widget.range && isEnd) strings.endDate,
      if (inside && !active) strings.inRange,
    ].join(', ');
    final focused = date == cursor && focus.hasFocus;
    final showFocusRing = focused && MInputScope.focusVisibleOf(context);

    final textColor = !enabled
        ? colors.text.withValues(alpha: theme.states.disabledOpacity)
        : active
        ? colors.onAccent
        : colors.text;

    return Semantics(
      key: date == cursor ? _cursorCell : null,
      label: label,
      button: true,
      enabled: enabled,
      selected: active || inside,
      focused: focused,
      excludeSemantics: true,
      onTap: enabled ? () => _select(date) : null,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: enabled ? (_) => hovered.value = date : null,
        onExit: (_) {
          if (hovered.value == date) hovered.value = null;
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? () => _select(date) : null,
          child: Center(
            child: SizedBox.square(
              dimension: cellSize,
              child: DecoratedBox(
                decoration: MuiShape.decoration(
                  color: active ? colors.accent : null,
                  borderRadius: BorderRadius.circular(cellRadius),
                  side: showFocusRing
                      ? BorderSide(
                          color: colors.focus,
                          width: theme.borders.focusRing,
                        )
                      : BorderSide.none,
                ),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          day.number,
                          style:
                              (active || isToday
                                      ? theme.typography.bodyMedium.emphasized
                                      : theme.typography.bodyMedium)
                                  .withColor(textColor)
                                  .tabular,
                        ),
                        if (isToday) ...[
                          const SizedBox(height: 2),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: active ? colors.onAccent : colors.accent,
                            ),
                            child: const SizedBox.square(dimension: 4),
                          ),
                        ],
                      ],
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

  Widget _grid(DateTime today, double width) {
    final theme = context.theme;
    final pointer = theme.density.mode == .pointer;
    final offset =
        (DateTime(cursor.year, cursor.month).weekday - firstWeekday) % 7;
    final scaledCellSize = MediaQuery.textScalerOf(context)
        .scale(22)
        .clamp(pointer ? 34.0 : 40.0, 72.0);
    final cellSize = math.min(scaledCellSize, width / 7);
    final cellRadius = pointer ? 8.0 : 10.0;
    final labels = _monthLabels;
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
          if (distance != 0) {
            final rtl = Directionality.of(context) == TextDirection.rtl;
            final forward = rtl ? distance > 0 : distance < 0;
            _month(forward ? 1 : -1);
          }
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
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
                            style: theme.typography.labelSmall.textMuted,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            RepaintBoundary(
              child: CustomPaint(
                painter: _RangePainter(
                  hovered: hovered,
                  start: start,
                  end: end,
                  range: widget.range,
                  labels: labels,
                  offset: offset,
                  height: cellSize,
                  radius: cellRadius,
                  direction: Directionality.of(context),
                  colors: theme.colors,
                ),
                child: RepaintBoundary(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: _weekGap,
                    children: [
                      for (var week = 0; week < 6; week++)
                        Row(
                          children: [
                            for (var column = 0; column < 7; column++)
                              Expanded(
                                child: SizedBox(
                                  height: cellSize,
                                  child: switch (week * 7 +
                                      column -
                                      offset +
                                      1) {
                                    final day
                                        when day > 0 && day <= labels.length =>
                                      _cell(
                                        labels[day - 1],
                                        today,
                                        cellSize: cellSize,
                                        cellRadius: cellRadius,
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
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final strings = context.muiL10n;
    final today = _day(DateTime.now());
    final valid = _allowed(start) && _allowed(end) && !end!.isBefore(start!);
    final monthLabel = _monthFormat.format(cursor);
    final rtl = Directionality.of(context) == TextDirection.rtl;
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
        spacing: 12,
        children: [
          _editorialHeader(today, valid),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Semantics(
                    liveRegion: true,
                    child: MInkWell(
                      borderRadius: BorderRadius.circular(
                        MuiRadius.forHeight(theme.density.controlSm),
                      ),
                      onTap: () => setState(
                        () => mode = mode == .years ? .calendar : .years,
                      ),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          2,
                          4,
                          6,
                          4,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 4,
                          children: [
                            Flexible(
                              child: Text(
                                monthLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme
                                    .typography
                                    .titleMedium
                                    .emphasized
                                    .text
                                    .tabular,
                              ),
                            ),
                            AnimatedRotation(
                              turns: mode == .years ? 0.5 : 0,
                              duration: context.motion(theme.motion.fast),
                              child: Icon(
                                LucideIcons.chevronDown,
                                size: 16,
                                color: colors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (mode == .calendar) ...[
                MIconButton(
                  size: .sm,
                  icon: Icon(
                    rtl ? LucideIcons.chevronRight : LucideIcons.chevronLeft,
                  ),
                  tooltip: strings.previousMonth,
                  onPressed:
                      DateTime(cursor.year, cursor.month).isAfter(widget.first)
                      ? () => _month(-1)
                      : null,
                ),
                MIconButton(
                  size: .sm,
                  icon: Icon(
                    rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight,
                  ),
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
                size: .sm,
                tone: mode == .input ? .tonal : .plain,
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
          if (mode == .input) ...[
            _field(false),
            if (widget.range) _field(true),
          ] else if (mode == .years)
            _YearMonthPicker(
              first: widget.first,
              last: widget.last,
              currentYear: cursor.year,
              currentMonth: cursor.month,
              today: today,
              monthFormatter: _abbrMonthFormat,
              onSelect: (year, month) {
                _jumpToYearMonth(year, month);
                setState(() => mode = .calendar);
              },
            )
          else
            LayoutBuilder(
              builder: (_, constraints) => _grid(today, constraints.maxWidth),
            ),
        ],
      ),
    );
  }
}

const _weekGap = 4.0;

class _RangePainter extends CustomPainter {
  _RangePainter({
    required this.hovered,
    required this.start,
    required this.end,
    required this.range,
    required this.labels,
    required this.offset,
    required this.height,
    required this.radius,
    required this.direction,
    required this.colors,
  }) : super(repaint: hovered);

  final ValueNotifier<DateTime?> hovered;
  final DateTime? start, end;
  final bool range;
  final List<_DayLabel> labels;
  final int offset;
  final double height, radius;
  final TextDirection direction;
  final MuiColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final hover = hovered.value;
    final anchor = start;
    final other = end ?? hover;
    final width = size.width / 7;
    final rtl = direction == TextDirection.rtl;
    final paint = Paint();
    final corner = Radius.circular(radius);
    double top(int row) => row * (height + _weekGap);
    if (range &&
        anchor != null &&
        other != null &&
        (end == null ? anchor != other : other.isAfter(anchor))) {
      final (from, to) = other.isBefore(anchor)
          ? (other, anchor)
          : (anchor, other);
      paint.color = end == null ? colors.accentSoftSubtle : colors.accentSoft;
      for (var row = 0; row < 6; row++) {
        final base = row * 7 - offset;
        final first = math.max(0, base);
        final last = math.min(labels.length - 1, base + 6);
        if (first > last ||
            labels[first].date.isAfter(to) ||
            labels[last].date.isBefore(from)) {
          continue;
        }
        final begins = !from.isBefore(labels[first].date);
        final ends = !to.isAfter(labels[last].date);
        final left = (begins ? from.day - 0.5 - base : first - base) * width;
        final right = (ends ? to.day - 0.5 - base : last + 1 - base) * width;
        final rect = Rect.fromLTWH(
          rtl ? size.width - right : left,
          top(row),
          right - left,
          height,
        );
        final corners = BorderRadiusDirectional.horizontal(
          start: begins ? Radius.zero : corner,
          end: ends ? Radius.zero : corner,
        ).resolve(direction);
        canvas.drawRSuperellipse(corners.toRSuperellipse(rect), paint);
      }
    }
    if (hover == null ||
        hover == start ||
        hover == end ||
        hover.isBefore(labels.first.date) ||
        hover.isAfter(labels.last.date)) {
      return;
    }
    final index = offset + hover.day - 1;
    final x = (rtl ? 6 - index % 7 : index % 7) * width;
    final rect = Rect.fromCenter(
      center: Offset(x + width / 2, top(index ~/ 7) + height / 2),
      width: math.min(width, height),
      height: height,
    );
    canvas.drawRSuperellipse(
      BorderRadius.circular(radius).toRSuperellipse(rect),
      paint..color = colors.fill,
    );
  }

  @override
  bool shouldRepaint(_RangePainter old) =>
      start != old.start ||
      end != old.end ||
      range != old.range ||
      labels != old.labels ||
      offset != old.offset ||
      height != old.height ||
      radius != old.radius ||
      direction != old.direction ||
      colors != old.colors ||
      hovered != old.hovered;
}

class _QuietHeaderAction extends StatelessWidget {
  const _QuietHeaderAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return MInkWell(
      borderRadius: BorderRadius.circular(
        MuiRadius.forHeight(theme.density.controlSm),
      ),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Text(label, style: theme.typography.labelMedium.textMuted),
      ),
    );
  }
}

class _YearMonthPicker extends StatefulWidget {
  const _YearMonthPicker({
    required this.first,
    required this.last,
    required this.currentYear,
    required this.currentMonth,
    required this.today,
    required this.monthFormatter,
    required this.onSelect,
  });

  final DateTime first;
  final DateTime last;
  final int currentYear;
  final int currentMonth;
  final DateTime today;
  final DateFormat monthFormatter;
  final void Function(int year, int month) onSelect;

  @override
  State<_YearMonthPicker> createState() => _YearMonthPickerState();
}

class _YearMonthPickerState extends State<_YearMonthPicker> {
  static const double _yearTileWidth = 68;
  late int _year = widget.currentYear;
  late final ScrollController _yearScroll;

  int get _yearCount => widget.last.year - widget.first.year + 1;

  @override
  void initState() {
    super.initState();
    final selectedIndex = (_year - widget.first.year).clamp(0, _yearCount - 1);
    _yearScroll = ScrollController(
      initialScrollOffset: math.max(0, (selectedIndex - 1) * _yearTileWidth),
    );
  }

  @override
  void dispose() {
    _yearScroll.dispose();
    super.dispose();
  }

  void _stepYear(int delta) {
    final next = (_year + delta).clamp(widget.first.year, widget.last.year);
    if (next == _year) return;
    setState(() => _year = next);
    if (_yearScroll.hasClients) {
      final index = _year - widget.first.year;
      final maxOffset = _yearScroll.position.maxScrollExtent;
      final viewport = _yearScroll.position.viewportDimension;
      final target = ((index + 0.5) * _yearTileWidth - viewport / 2).clamp(
        0.0,
        maxOffset,
      );
      final duration = context.motion(context.theme.motion.fast);
      if (duration == Duration.zero) {
        _yearScroll.jumpTo(target);
      } else {
        _yearScroll.animateTo(
          target,
          duration: duration,
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  bool _monthEnabled(int month) {
    final monthStart = DateTime(_year, month);
    final monthEnd = DateTime(_year, month + 1, 0);
    return !monthEnd.isBefore(widget.first) && !monthStart.isAfter(widget.last);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final strings = context.muiL10n;
    final pointer = theme.density.mode == .pointer;
    final yearBarHeight = MediaQuery.textScalerOf(context)
        .scale(22)
        .clamp(pointer ? 32.0 : 38.0, 56.0);
    final monthTileHeight = MediaQuery.textScalerOf(context)
        .scale(24)
        .clamp(pointer ? 38.0 : 44.0, 64.0);
    final tileRadius = BorderRadius.circular(pointer ? 8.0 : 10.0);
    final rtl = Directionality.of(context) == TextDirection.rtl;

    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        Row(
          spacing: 4,
          children: [
            MIconButton(
              size: .sm,
              icon: Icon(
                rtl ? LucideIcons.chevronRight : LucideIcons.chevronLeft,
              ),
              tooltip: strings.previousYear,
              onPressed: _year > widget.first.year ? () => _stepYear(-1) : null,
            ),
            Expanded(
              child: SizedBox(
                height: yearBarHeight,
                child: ListView.builder(
                  controller: _yearScroll,
                  scrollDirection: Axis.horizontal,
                  itemCount: _yearCount,
                  itemExtent: _yearTileWidth,
                  itemBuilder: (_, index) {
                    final year = widget.first.year + index;
                    final selected = year == _year;
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: MInkWell(
                          borderRadius: BorderRadius.circular(
                            MuiRadius.forHeight(yearBarHeight),
                          ),
                          backgroundColor: selected
                              ? colors.fill
                              : MColors.transparent,
                          hoverColor: selected ? colors.fillHover : colors.fill,
                          pressedColor: colors.fillPressed,
                          onTap: () {
                            MHaptics.selection(context);
                            if (selected) {
                              widget.onSelect(_year, _bestMonthForYear(_year));
                            } else {
                              setState(() => _year = year);
                            }
                          },
                          child: SizedBox(
                            width: _yearTileWidth - 4,
                            height: yearBarHeight,
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  year.toString(),
                                  style:
                                      (selected
                                              ? theme
                                                    .typography
                                                    .labelLarge
                                                    .emphasized
                                              : theme.typography.labelLarge)
                                          .withColor(
                                            selected
                                                ? colors.text
                                                : colors.textMuted,
                                          )
                                          .tabular,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            MIconButton(
              size: .sm,
              icon: Icon(
                rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight,
              ),
              tooltip: strings.nextYear,
              onPressed: _year < widget.last.year ? () => _stepYear(1) : null,
            ),
          ],
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            for (var row = 0; row < 3; row++)
              Row(
                spacing: 8,
                children: [
                  for (var col = 0; col < 4; col++)
                    Expanded(
                      child: _monthTile(
                        row * 4 + col + 1,
                        height: monthTileHeight,
                        radius: tileRadius,
                      ),
                    ),
                ],
              ),
          ],
        ),
      ],
    );
  }

  int _bestMonthForYear(int year) {
    if (_monthEnabled(widget.currentMonth)) return widget.currentMonth;
    for (var m = 1; m <= 12; m++) {
      if (_monthEnabled(m)) return m;
    }
    return widget.currentMonth;
  }

  Widget _monthTile(
    int month, {
    required double height,
    required BorderRadius radius,
  }) {
    final theme = context.theme;
    final colors = theme.colors;
    final enabled = _monthEnabled(month);
    final active = _year == widget.currentYear && month == widget.currentMonth;
    final isCurrentMonth =
        _year == widget.today.year && month == widget.today.month;
    final label = widget.monthFormatter.format(DateTime(_year, month));

    return MInkWell(
      enabled: enabled,
      borderRadius: radius,
      backgroundColor: active ? colors.accent : colors.fillSubtle,
      hoverColor: active ? colors.accentHover : colors.fill,
      pressedColor: active ? colors.accentPressed : colors.fillHover,
      onTap: enabled
          ? () {
              MHaptics.selection(context);
              widget.onSelect(_year, month);
            }
          : null,
      child: SizedBox(
        height: height,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style:
                      (active || isCurrentMonth
                              ? theme.typography.labelLarge.emphasized
                              : theme.typography.labelLarge)
                          .withColor(
                            !enabled
                                ? theme.disabledForeground
                                : active
                                ? colors.onAccent
                                : colors.text,
                          )
                          .tabular,
                ),
                if (isCurrentMonth) ...[
                  const SizedBox(height: 2),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: active ? colors.onAccent : colors.accent,
                    ),
                    child: const SizedBox.square(dimension: 4),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
