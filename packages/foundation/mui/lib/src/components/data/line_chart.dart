import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

/// A discrete, nullable series. Missing samples break the line by default.
class MLineChart extends StatelessWidget {
  final List<double?> values;
  final bool connectGaps;
  final double yMin;
  final double yMax;
  final double? baseline;
  final Widget Function(int tick)? yLabelBuilder;
  final List<(int, String)> xLabels;
  final Color Function(int index, double value) pointColor;
  final Color? ringColor;
  final String semanticsLabel;
  final double height;

  /// Detail for a non-missing sample, shown on hover or keyboard navigation.
  final Widget Function(int index, double value)? tooltipBuilder;

  /// Called on click or Enter. Requires [tooltipBuilder].
  final ValueChanged<int>? onPointSelected;

  const MLineChart({
    super.key,
    required this.values,
    this.connectGaps = false,
    required this.yMin,
    required this.yMax,
    this.baseline,
    this.yLabelBuilder,
    this.xLabels = const [],
    required this.pointColor,
    this.ringColor,
    required this.semanticsLabel,
    this.height = 220,
    this.tooltipBuilder,
    this.onPointSelected,
  }) : assert(yMax > yMin),
       assert(onPointSelected == null || tooltipBuilder != null);

  List<int> _ticks(double plotHeight) {
    if (!yMin.isFinite || !yMax.isFinite) return const [];
    final first = yMin.ceil();
    final last = yMax.floor();
    if (last < first) return const [];
    if (first == last) return [first];
    final intervals = (plotHeight / 20).floor().clamp(1, 20);
    final span = last.toDouble() - first;
    if (span <= intervals) {
      return [for (var i = 0; i <= last - first; i++) first + i];
    }
    return [
      first,
      for (var i = 1; i < intervals; i++)
        (first + span * i / intervals).round(),
      last,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Skeleton.replace(
      replacement: Bone(
        width: double.infinity,
        height: height,
        borderRadius: .circular(12),
      ),
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final left = yLabelBuilder == null ? 10.0 : 28.0;
            final plot = Rect.fromLTRB(
              left + 7,
              yLabelBuilder == null ? 7 : 10,
              constraints.maxWidth - 10,
              height - 30,
            );
            final ticks = _ticks(plot.height);
            double x(int index) => values.length <= 1
                ? plot.center.dx
                : plot.left + plot.width * index / (values.length - 1);
            double y(double value) =>
                plot.bottom -
                plot.height * ((value - yMin) / (yMax - yMin)).clamp(0, 1);
            final chart = Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _LinePainter(
                      values: values,
                      connectGaps: connectGaps,
                      yMin: yMin,
                      yMax: yMax,
                      baseline: baseline,
                      plot: plot,
                      ticks: ticks,
                      grid: colors.divider,
                      line: colors.textMuted,
                      ring: ringColor ?? colors.fillSubtle,
                      pointColors: [
                        for (var i = 0; i < values.length; i++)
                          values[i] == null
                              ? colors.border
                              : pointColor(i, values[i]!),
                      ],
                    ),
                  ),
                ),
                if (yLabelBuilder != null)
                  for (final tick in ticks)
                    Positioned(
                      left: 0,
                      top: y(tick.toDouble()) - 10,
                      width: left,
                      height: 20,
                      child: Center(child: yLabelBuilder!(tick)),
                    ),
                for (final (index, label) in xLabels)
                  if (index >= 0 && index < values.length)
                    Positioned(
                      left: (x(index) - 18).clamp(
                        0.0,
                        math.max(0.0, constraints.maxWidth - 36),
                      ),
                      bottom: 0,
                      width: 36,
                      height: 22,
                      child: Center(
                        child: Text(
                          label,
                          maxLines: 1,
                          style: context.theme.typography.labelSmall.textMuted,
                        ),
                      ),
                    ),
              ],
            );
            if (tooltipBuilder == null || plot.isEmpty || values.isEmpty) {
              return Semantics(
                container: true,
                label: semanticsLabel,
                excludeSemantics: true,
                child: chart,
              );
            }
            return _ChartInspector(
              semanticsLabel: semanticsLabel,
              plot: plot,
              values: values,
              point: (index) => Offset(x(index), y(values[index]!)),
              builder: tooltipBuilder!,
              onSelected: onPointSelected,
              child: chart,
            );
          },
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  final List<double?> values;
  final bool connectGaps;
  final double yMin;
  final double yMax;
  final double? baseline;
  final Rect plot;
  final List<int> ticks;
  final Color grid;
  final Color line;
  final Color ring;
  final List<Color> pointColors;

  _LinePainter({
    required this.values,
    required this.connectGaps,
    required this.yMin,
    required this.yMax,
    required this.baseline,
    required this.plot,
    required this.ticks,
    required this.grid,
    required this.line,
    required this.ring,
    required this.pointColors,
  });

  @override
  void paint(Canvas canvas, Size size) {
    double x(int index) => values.length <= 1
        ? plot.center.dx
        : plot.left + plot.width * index / (values.length - 1);
    double y(double value) =>
        plot.bottom -
        plot.height * ((value - yMin) / (yMax - yMin)).clamp(0, 1);
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 0;
    for (final tick in ticks) {
      canvas.drawLine(
        Offset(plot.left, y(tick.toDouble())),
        Offset(plot.right, y(tick.toDouble())),
        gridPaint,
      );
    }
    final reference = baseline;
    if (reference != null && reference >= yMin && reference <= yMax) {
      canvas.drawLine(
        Offset(plot.left, y(reference)),
        Offset(plot.right, y(reference)),
        gridPaint..strokeWidth = 1,
      );
    }
    final linePaint = Paint()
      ..color = line
      ..strokeWidth = 2
      ..style = .stroke;
    Offset? previous;
    for (var index = 0; index < values.length; index++) {
      final value = values[index];
      if (value == null) {
        if (!connectGaps) previous = null;
        continue;
      }
      final point = Offset(x(index), y(value));
      if (previous != null) canvas.drawLine(previous, point, linePaint);
      previous = point;
    }
    final ringFill = Paint()..color = ring;
    final pointFill = Paint();
    final outline = Paint()
      ..color = ring
      ..style = .stroke
      ..strokeWidth = 2;
    for (var index = 0; index < values.length; index++) {
      final value = values[index];
      if (value == null) continue;
      final point = Offset(x(index), y(value));
      canvas.drawCircle(point, 5.5, ringFill);
      canvas.drawCircle(point, 4.5, pointFill..color = pointColors[index]);
      canvas.drawCircle(point, 5.5, outline);
    }
  }

  @override
  bool shouldRepaint(_LinePainter oldDelegate) =>
      !listEquals(values, oldDelegate.values) ||
      connectGaps != oldDelegate.connectGaps ||
      yMin != oldDelegate.yMin ||
      yMax != oldDelegate.yMax ||
      baseline != oldDelegate.baseline ||
      plot != oldDelegate.plot ||
      grid != oldDelegate.grid ||
      line != oldDelegate.line ||
      ring != oldDelegate.ring ||
      !listEquals(pointColors, oldDelegate.pointColors);
}

class _ChartInspector extends StatefulWidget {
  const _ChartInspector({
    required this.semanticsLabel,
    required this.plot,
    required this.values,
    required this.point,
    required this.builder,
    required this.onSelected,
    required this.child,
  });

  final String semanticsLabel;
  final Rect plot;
  final List<double?> values;
  final Offset Function(int) point;
  final Widget Function(int, double) builder;
  final ValueChanged<int>? onSelected;
  final Widget child;

  @override
  State<_ChartInspector> createState() => _ChartInspectorState();
}

class _ChartInspectorState extends State<_ChartInspector> {
  final _portal = OverlayPortalController();
  int? _index;

  void _show(int? index) {
    if (_index == index) return;
    setState(() => _index = index);
    if (index == null) {
      _portal.hide();
    } else {
      _portal.show();
    }
  }

  @override
  void didUpdateWidget(_ChartInspector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_index case final i?
        when i >= widget.values.length || widget.values[i] == null) {
      _index = null;
      _portal.hide();
    }
  }

  int? _sample(Offset local) {
    final plot = widget.plot;
    if (!plot.inflate(8).contains(local)) return null;
    final last = widget.values.length - 1;
    final i = ((local.dx - plot.left) * last / plot.width).round().clamp(
      0,
      last,
    );
    return widget.values[i] == null ? null : i;
  }

  void _step(int direction) {
    final count = widget.values.length;
    var i = _index ?? (direction > 0 ? -1 : count);
    for (i += direction; i >= 0 && i < count; i += direction) {
      if (widget.values[i] != null) return _show(i);
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: Focus(
      onFocusChange: (focused) {
        if (!focused) {
          _show(null);
        } else if (_index == null) {
          _step(1);
        }
      },
      onKeyEvent: (_, event) {
        if (event is KeyUpEvent) return KeyEventResult.ignored;
        switch (event.logicalKey) {
          case LogicalKeyboardKey.arrowLeft:
            _step(-1);
          case LogicalKeyboardKey.arrowRight:
            _step(1);
          case LogicalKeyboardKey.enter
              when _index != null && widget.onSelected != null:
            if (event is KeyDownEvent) widget.onSelected!(_index!);
          case LogicalKeyboardKey.escape when _index != null:
            _show(null);
          default:
            return KeyEventResult.ignored;
        }
        return KeyEventResult.handled;
      },
      child: MouseRegion(
        onEnter: (event) => _show(_sample(event.localPosition)),
        onHover: (event) => _show(_sample(event.localPosition)),
        onExit: (_) => _show(null),
        child: OverlayPortal.overlayChildLayoutBuilder(
          controller: _portal,
          overlayChildBuilder: (context, info) {
            final index = _index!;
            final point = MatrixUtils.transformPoint(
              info.childPaintTransform,
              widget.point(index),
            );
            return IgnorePointer(
              child: CustomSingleChildLayout(
                delegate: _PointPlacement(point),
                child: MSurface.floating(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 9,
                  ),
                  child: widget.builder(index, widget.values[index]!),
                ),
              ),
            );
          },
          child: Semantics(
            label: widget.semanticsLabel,
            excludeSemantics: true,
            child: Stack(
              fit: StackFit.expand,
              children: [
                widget.child,
                if (widget.onSelected case final select?)
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (event) {
                        if (_sample(event.localPosition) case final index?) {
                          select(index);
                        }
                      },
                    ),
                  ),
                if (_index case final i?)
                  Positioned.fromRect(
                    rect: Rect.fromCircle(center: widget.point(i), radius: 9),
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: .circle,
                          border: Border.all(color: context.theme.colors.text),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _PointPlacement extends SingleChildLayoutDelegate {
  const _PointPlacement(this.point);
  final Offset point;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen().deflate(const EdgeInsets.all(8));

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final right = point.dx + 16;
    final x = right + childSize.width + 8 <= size.width
        ? right
        : point.dx - childSize.width - 16;
    return Offset(
      x.clamp(8, math.max(8.0, size.width - childSize.width - 8)),
      (point.dy - 24).clamp(
        8,
        math.max(8.0, size.height - childSize.height - 8),
      ),
    );
  }

  @override
  bool shouldRelayout(_PointPlacement oldDelegate) =>
      point != oldDelegate.point;
}
