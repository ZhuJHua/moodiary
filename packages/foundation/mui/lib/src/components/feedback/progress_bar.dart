import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:mui/mui.dart';

class MProgressBar extends StatefulWidget {
  const MProgressBar({
    super.key,
    this.value,
    this.height = regular,
    this.color,
    this.trackColor,
    this.borderRadius,
  }) : assert(height > 0),
       assert(value == null || (value >= 0 && value <= 1));

  const MProgressBar.thin({
    Key? key,
    double? value,
    Color? color,
    Color? trackColor,
  }) : this(
         key: key,
         value: value,
         color: color,
         trackColor: trackColor,
         height: thinHeight,
         borderRadius: BorderRadius.zero,
       );

  static const double thinHeight = 2, regular = 4, thick = 8;
  final double? value;
  final double height;
  final Color? color, trackColor;
  final BorderRadius? borderRadius;

  @override
  State<MProgressBar> createState() => _MProgressBarState();
}

typedef _Segment = ({double start, double end});

_Segment _segment(double? value, _Segment from, double phase, double progress) {
  final _Segment target;
  if (value != null) {
    target = (start: 0, end: value);
  } else {
    final start = -.3 + 1.3 * phase;
    target = (start: start, end: start + .3 + .18 * math.sin(math.pi * phase));
  }
  if (progress == 1) return target;
  return (
    start: lerpDouble(from.start, target.start, progress)!,
    end: lerpDouble(from.end, target.end, progress)!,
  );
}

class _MProgressBarState extends State<MProgressBar>
    with TickerProviderStateMixin {
  late final _travel = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  late final _transition = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
    value: 1,
  );
  late final _repaint = Listenable.merge([_travel, _transition]);
  bool _animate = false;
  _Segment _from = (start: 0, end: 0);

  Animation<double> get _phase =>
      _animate ? _travel : const AlwaysStoppedAnimation(.5);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    _animate = TickerMode.valuesOf(context).enabled && !reduced;
    if (!_animate) _transition.value = 1;
    _syncTravel();
  }

  @override
  void didUpdateWidget(MProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value == oldWidget.value) return;
    _from = _segment(oldWidget.value, _from, _phase.value, _transition.value);
    _syncTravel();
    if (_animate) _transition.forward(from: 0);
  }

  void _syncTravel() {
    if (_animate && widget.value == null) {
      if (!_travel.isAnimating) _travel.repeat();
    } else {
      _travel.stop();
    }
  }

  @override
  void dispose() {
    _transition.dispose();
    _travel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final radius =
        widget.borderRadius ?? BorderRadius.circular(widget.height / 2);
    return Semantics(
      value: widget.value == null ? null : '${(widget.value! * 100).round()}%',
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _ProgressBarPainter(
              repaint: _repaint,
              value: widget.value,
              from: _from,
              phase: _phase,
              transition: _transition,
              rtl: rtl,
              radius: radius,
              track: widget.trackColor ?? colors.fill,
              color: widget.color ?? colors.accent,
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgressBarPainter extends CustomPainter {
  _ProgressBarPainter({
    required super.repaint,
    required this.value,
    required this.from,
    required this.phase,
    required this.transition,
    required this.rtl,
    required this.radius,
    required Color track,
    required Color color,
  }) : _track = Paint()..color = track,
       _fill = Paint()..color = color;

  final double? value;
  final _Segment from;
  final Animation<double> phase, transition;
  final bool rtl;
  final BorderRadius radius;
  final Paint _track, _fill;

  bool _continuous(Rect rect) {
    final corner = radius.topLeft;
    if (corner.x == corner.y &&
        corner.x >= rect.shortestSide / 2 &&
        corner == radius.topRight &&
        corner == radius.bottomLeft &&
        corner == radius.bottomRight) {
      return false;
    }
    bool large(Radius r) => r.x > 4 || r.y > 4;
    return large(corner) ||
        large(radius.topRight) ||
        large(radius.bottomLeft) ||
        large(radius.bottomRight);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final bounds = Offset.zero & size;
    final range = _segment(value, from, phase.value, transition.value);
    final continuous = _continuous(bounds);
    if (continuous) {
      canvas.drawRSuperellipse(radius.toRSuperellipse(bounds), _track);
    } else {
      canvas.drawRRect(radius.toRRect(bounds), _track);
    }
    if (range.end <= range.start) return;
    final rect = Rect.fromLTRB(
      (rtl ? 1 - range.end : range.start) * size.width,
      0,
      (rtl ? 1 - range.start : range.end) * size.width,
      size.height,
    );
    canvas.save();
    if (continuous) {
      canvas.clipRSuperellipse(radius.toRSuperellipse(bounds));
      canvas.drawRSuperellipse(radius.toRSuperellipse(rect), _fill);
    } else {
      canvas.clipRRect(radius.toRRect(bounds));
      canvas.drawRRect(radius.toRRect(rect), _fill);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ProgressBarPainter old) =>
      old.value != value ||
      old.from != from ||
      old.phase != phase ||
      old.transition != transition ||
      old.rtl != rtl ||
      old.radius != radius ||
      old._track.color != _track.color ||
      old._fill.color != _fill.color;
}
