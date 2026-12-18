import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:mui/mui.dart';

const double _kCellSize = 11;

const _kCellBorderRadius = BorderRadius.all(Radius.circular(2.5));

const double _kSlotSize = 14;

const double _kMonthLabelHeight = 15;

const double _kMaxTextScale = 1.15;

const List<double> _kLevelStops = [0, 0.30, 0.53, 0.77, 1];

enum MHeatmapEmptyCell { filled, dashed }

class MHeatmap extends StatefulWidget {
  final DateTime endDate;

  /// Optional inclusive lower bound; preceding week slots stay blank.
  final DateTime? startDate;

  final int weeks;

  final Map<DateTime, int> levels;

  /// Overrides levels; null uses [emptyCell].
  final Color? Function(DateTime day)? colorOf;

  /// Style of past or present null days in [colorOf] mode; levels are unchanged.
  final MHeatmapEmptyCell emptyCell;

  final ValueChanged<DateTime>? onMonthSelected;

  final DateTime? selected;

  final ValueChanged<DateTime>? onDaySelected;

  final String Function(DateTime month) monthLabel;

  final String semanticsLabel;

  /// Scales week columns to fill the available horizontal width when possible.
  final bool fitWidth;

  const MHeatmap({
    super.key,
    required this.endDate,
    this.levels = const {},
    required this.monthLabel,
    required this.semanticsLabel,
    this.weeks = 53,
    this.startDate,
    this.colorOf,
    this.emptyCell = .filled,
    this.onMonthSelected,
    this.selected,
    this.onDaySelected,
    this.fitWidth = false,
  });

  static Color emptyColor(BuildContext context) => levelColor(context, 0);

  static Color levelColor(BuildContext context, int level) {
    final colors = context.theme.colors;
    final t = _kLevelStops[level.clamp(0, _kLevelStops.length - 1)];
    return Color.lerp(colors.chartLow, colors.chartHigh, t)!;
  }

  @override
  State<MHeatmap> createState() => _MHeatmapState();
}

class _MHeatmapState extends State<MHeatmap> {
  ScrollController? _controller;
  List<DateTime?> _days = const [];
  List<Color> _ramp = const [];
  List<Color?>? _fills;
  DateTime? _today;

  void _updateDays(DateTime firstColumn) {
    _days = List.generate(widget.weeks * 7, (i) {
      final day = _addDays(firstColumn, i);
      if (day.isAfter(widget.endDate) ||
          (widget.startDate != null && day.isBefore(widget.startDate!))) {
        return null;
      }
      return day;
    });
  }

  @override
  void didUpdateWidget(MHeatmap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.startDate != oldWidget.startDate ||
        widget.endDate != oldWidget.endDate ||
        widget.weeks != oldWidget.weeks) {
      _days = const [];
    }
    // A selection-only update reuses the day colors. Otherwise resolve the
    // callback again, including when its captured data changed in place.
    if (_days.isEmpty ||
        widget.selected == oldWidget.selected ||
        widget.colorOf != oldWidget.colorOf ||
        widget.levels != oldWidget.levels ||
        widget.emptyCell != oldWidget.emptyCell) {
      _fills = null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _fills = null;
    _ramp = [
      for (var i = 0; i < _kLevelStops.length; i++)
        MHeatmap.levelColor(context, i),
    ];
  }

  DateTime? _tappedDay;

  DateTime? _dayAt(Offset point, double width, double slotSize, bool rtl) {
    if (!(Offset.zero & Size(width, 7 * slotSize)).contains(point)) {
      return null;
    }
    final column = (point.dx ~/ slotSize).clamp(0, _days.length ~/ 7 - 1);
    final week = rtl ? _days.length ~/ 7 - 1 - column : column;
    final row = (point.dy ~/ slotSize).clamp(0, 6);
    return _days[week * 7 + row];
  }

  Widget _grid(double width, double slotSize, double cellSize) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final colors = context.theme.colors;
    final now = clock.now();
    final today = DateTime(now.year, now.month, now.day);
    if (_today != today) {
      _today = today;
      _fills = null;
    }
    final custom = widget.colorOf;
    Color? fill(DateTime? day) {
      if (day == null) return null;
      if (custom == null) {
        return _ramp[(widget.levels[day] ?? 0).clamp(0, _ramp.length - 1)];
      }
      final color = custom(day);
      if (color == null && widget.emptyCell == .dashed && !day.isAfter(today)) {
        return null;
      }
      return color ?? _ramp.first;
    }

    final days = _days;
    final grid = CustomPaint(
      painter: _GridPainter(
        days: days,
        rtl: rtl,
        slotSize: slotSize,
        cellSize: cellSize,
        fills: _fills ??= days.map(fill).toList(growable: false),
        divider: colors.divider,
        border: colors.border,
        text: colors.text,
        end: widget.endDate,
        selected: widget.selected,
      ),
    );
    final callback = widget.onDaySelected;
    return Skeleton.replace(
      width: width,
      height: 7 * slotSize,
      replacement: CustomPaint(
        painter: _GridPainter(
          days: days,
          rtl: rtl,
          slotSize: slotSize,
          cellSize: cellSize,
          bone: colors.fill,
        ),
      ),
      child: RepaintBoundary(
        child: callback == null
            ? grid
            : GestureDetector(
                behavior: .opaque,
                onTapDown: (details) => _tappedDay = _dayAt(
                  details.localPosition,
                  width,
                  slotSize,
                  rtl,
                ),
                onTap: () {
                  final day = _tappedDay;
                  _tappedDay = null;
                  if (day != null) callback(day);
                },
                onTapCancel: () => _tappedDay = null,
                child: grid,
              ),
      ),
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  static DateTime _addDays(DateTime d, int n) =>
      DateTime(d.year, d.month, d.day + n);

  static DateTime _weekStart(DateTime d) => _addDays(d, -(d.weekday % 7));

  @override
  Widget build(BuildContext context) {
    final firstColumn = _weekStart(
      _addDays(widget.endDate, -(widget.weeks - 1) * 7),
    );

    if (_days.isEmpty) _updateDays(firstColumn);
    return LayoutBuilder(
      builder: (context, constraints) {
        final slotSize = widget.fitWidth && constraints.maxWidth.isFinite
            ? (constraints.maxWidth / widget.weeks).clamp(10.5, 18.0)
            : _kSlotSize;
        final cellSize = widget.fitWidth && constraints.maxWidth.isFinite
            ? (slotSize - 3.0).clamp(7.5, 14.0)
            : _kCellSize;
        final contentWidth = widget.weeks * slotSize;
        final grid = _grid(contentWidth, slotSize, cellSize);
        _controller ??= ScrollController(
          initialScrollOffset: (contentWidth - constraints.maxWidth).clamp(
            0.0,
            double.infinity,
          ),
        );
        return Semantics(
          label: widget.semanticsLabel,
          child: ExcludeSemantics(
            child: SingleChildScrollView(
              controller: _controller,
              scrollDirection: .horizontal,
              child: SizedBox(
                width: contentWidth,
                child: Column(
                  crossAxisAlignment: .start,
                  children: [
                    _MonthLabels(
                      firstColumn: firstColumn,
                      weeks: widget.weeks,
                      slotSize: slotSize,
                      label: widget.monthLabel,
                      startDate: widget.startDate,
                      onSelected: widget.onMonthSelected,
                    ),
                    grid,
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MonthLabels extends StatelessWidget {
  final DateTime firstColumn;
  final int weeks;
  final double slotSize;
  final String Function(DateTime month) label;
  final DateTime? startDate;
  final ValueChanged<DateTime>? onSelected;

  const _MonthLabels({
    required this.firstColumn,
    required this.weeks,
    required this.slotSize,
    required this.label,
    required this.startDate,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final style = context.theme.typography.labelSmall.textMuted;
    final marks = <(double, DateTime, String)>[];
    var lastMonth = -1;
    for (var w = 0; w < weeks; w++) {
      final columnStart = DateTime(
        firstColumn.year,
        firstColumn.month,
        firstColumn.day + w * 7,
      );
      final start = startDate != null && columnStart.isBefore(startDate!)
          ? startDate!
          : columnStart;
      if (start.month == lastMonth) continue;
      lastMonth = start.month;
      if (w > weeks - 3 && !(w == 0 && startDate != null)) continue;
      // A month with one or two columns on screen yields to the next label.
      if (marks.isNotEmpty && w * slotSize - marks.last.$1 < 3 * slotSize) {
        marks.removeLast();
      }
      marks.add((
        w * slotSize,
        DateTime(start.year, start.month),
        label(start),
      ));
    }

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _kMaxTextScale,
      child: SizedBox(
        height: _kMonthLabelHeight,
        child: Stack(
          clipBehavior: .none,
          children: [
            for (final (x, month, text) in marks)
              PositionedDirectional(
                start: x,
                top: 0,
                child: onSelected == null
                    ? Text(text, style: style, maxLines: 1)
                    : ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: weeks * slotSize - x,
                        ),
                        child: GestureDetector(
                          behavior: .opaque,
                          onTap: () => onSelected!(month),
                          child: Text(text, style: style, maxLines: 1),
                        ),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter({
    required this.days,
    required this.rtl,
    required this.slotSize,
    required this.cellSize,
    this.fills = const [],
    this.bone,
    this.divider,
    this.border,
    this.text,
    this.end,
    this.selected,
  });

  final List<DateTime?> days;
  final bool rtl;
  final double slotSize, cellSize;
  final List<Color?> fills;
  final Color? bone, divider, border, text;
  final DateTime? end, selected;
  late final _fill = Paint();
  late final _stroke = Paint()..style = PaintingStyle.stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = (slotSize - cellSize) / 2;
    for (var i = 0; i < days.length; i++) {
      final day = days[i];
      if (day == null) continue;
      final x = (i ~/ 7) * slotSize;
      final offset = Offset(
        (rtl ? size.width - slotSize - x : x) + inset,
        (i % 7) * slotSize + inset,
      );
      final rect = _kCellBorderRadius.toRRect(offset & Size.square(cellSize));
      final fill = bone ?? fills[i];
      if (fill != null) {
        canvas.drawRRect(rect, _fill..color = fill);
      } else {
        canvas.save();
        canvas.translate(offset.dx, offset.dy);
        canvas.scale(cellSize / _kCellSize, cellSize / _kCellSize);
        canvas.drawPath(
          _DashedCellPainter.outline,
          _stroke
            ..color = divider!
            ..strokeWidth = _kCellSize / cellSize,
        );
        canvas.restore();
      }
      if (day == selected || day == end) {
        final width = day == selected ? 1.6 : 1.2;
        canvas.drawRRect(
          rect.deflate(width / 2),
          _stroke
            ..color = day == selected ? text! : border!
            ..strokeWidth = width,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) =>
      days != old.days ||
      rtl != old.rtl ||
      slotSize != old.slotSize ||
      cellSize != old.cellSize ||
      selected != old.selected ||
      end != old.end ||
      bone != old.bone ||
      divider != old.divider ||
      border != old.border ||
      text != old.text ||
      !listEquals(fills, old.fills);
}

/// Unfilled dashed square for empty heatmap cells.
class MHeatmapDashedSwatch extends StatelessWidget {
  const MHeatmapDashedSwatch({super.key});

  @override
  Widget build(BuildContext context) => Skeleton.replace(
    width: _kCellSize,
    height: _kCellSize,
    replacement: const Bone(
      width: _kCellSize,
      height: _kCellSize,
      borderRadius: _kCellBorderRadius,
    ),
    child: CustomPaint(
      size: const Size.square(_kCellSize),
      painter: _DashedCellPainter(context.theme.colors.divider),
    ),
  );
}

class _DashedCellPainter extends CustomPainter {
  _DashedCellPainter(this.color);

  final Color color;
  late final _stroke = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1;

  static final Path outline = _buildOutline();

  static Path _buildOutline() {
    final path = Path()
      ..addRRect(
        _kCellBorderRadius
            .toRRect(Offset.zero & const Size.square(_kCellSize))
            .deflate(.5),
      );
    final metric = path.computeMetrics().single;
    final count = (metric.length / 3).round();
    final step = metric.length / count;
    final dashes = Path();
    for (var i = 0; i < count; i++) {
      dashes.addPath(
        metric.extractPath(i * step, (i + .5) * step),
        Offset.zero,
      );
    }
    return dashes;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.scale(size.width / _kCellSize, size.height / _kCellSize);
    canvas.drawPath(outline, _stroke);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DashedCellPainter oldDelegate) =>
      color != oldDelegate.color;
}

class MHeatmapLegend extends StatelessWidget {
  final String lessLabel;
  final String moreLabel;

  /// Custom scale colors, ordered from less to more. Defaults to level colors.
  final List<Color>? colors;

  const MHeatmapLegend({
    super.key,
    required this.lessLabel,
    required this.moreLabel,
    this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final style = context.theme.typography.labelSmall.textMuted;
    return Row(
      mainAxisSize: .min,
      children: [
        Text(lessLabel, style: style),
        for (var i = 0; i < (colors?.length ?? _kLevelStops.length); i++)
          Padding(
            padding: const .symmetric(horizontal: 2),
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: colors?[i] ?? MHeatmap.levelColor(context, i),
                borderRadius: const .all(.circular(2)),
              ),
            ),
          ),
        Text(moreLabel, style: style),
      ],
    );
  }
}
