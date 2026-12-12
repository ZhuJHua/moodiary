import 'dart:math' as math;

import 'package:mui/mui.dart';

class MSpinner extends StatefulWidget {
  const MSpinner({
    super.key,
    this.size = md,
    this.strokeWidth,
    this.color,
    this.done = false,
    this.semanticLabel,
  }) : _page = false,
       assert(size > 0),
       assert(strokeWidth == null || strokeWidth > 0);

  const MSpinner.page({super.key, String? label})
    : size = lg,
      strokeWidth = null,
      color = null,
      done = false,
      semanticLabel = label,
      _page = true;

  static const double xs = 12, sm = 16, md = 20, lg = 32, xl = 40;
  final double size;
  final double? strokeWidth;
  final Color? color;
  final bool done;
  final String? semanticLabel;
  final bool _page;

  double get _stroke {
    if (strokeWidth case final width?) return width;
    if (size <= (xs + sm) / 2) return 1.5;
    if (size <= (md + lg) / 2) return 2;
    if (size <= (lg + xl) / 2) return 3;
    return 3.5;
  }

  @override
  State<MSpinner> createState() => _MSpinnerState();
}

class _MSpinnerState extends State<MSpinner> with TickerProviderStateMixin {
  late final _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  late final _finish = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );
  bool _animate = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    _animate = TickerMode.valuesOf(context).enabled && !reduced;
    _sync();
  }

  @override
  void didUpdateWidget(MSpinner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.done != oldWidget.done) _sync();
  }

  void _sync() {
    if (_animate && !widget.done) {
      if (!_spin.isAnimating) _spin.repeat();
    } else {
      _spin.stop();
    }
    if (!widget.done) {
      _finish.reset();
    } else if (!_animate) {
      _finish.value = 1;
    } else if (!_finish.isAnimating && !_finish.isCompleted) {
      _finish.forward();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    _finish.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color =
        widget.color ??
        IconTheme.of(context).color ??
        context.theme.colors.textMuted;
    // The boundary keeps each frame's repaint off the surrounding list.
    Widget result = RepaintBoundary(
      child: AnimatedBuilder(
        animation: Listenable.merge([_spin, _finish]),
        builder: (context, child) => CustomPaint(
          size: Size.square(widget.size),
          painter: _SpinnerPainter(
            color,
            widget._stroke,
            _spin.value,
            !_animate,
            _finish.value,
          ),
        ),
      ),
    );
    if (widget._page) {
      result = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            result,
            if (widget.semanticLabel case final label? when label.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(top: context.theme.spacing.sm),
                child: Text(label, textAlign: TextAlign.center),
              ),
          ],
        ),
      );
      if (_animate) {
        result = TweenAnimationBuilder<double>(
          duration: const Duration(milliseconds: 150),
          tween: Tween(begin: 0, end: 1),
          builder: (_, opacity, child) =>
              Opacity(opacity: opacity, child: child),
          child: result,
        );
      }
    }
    final label =
        widget.semanticLabel ??
        (widget.done
            ? context.muiL10n.completed
            : context.muiL10n.toastLoading);
    return label.isEmpty
        ? ExcludeSemantics(child: result)
        : Semantics(label: label, excludeSemantics: true, child: result);
  }
}

class _SpinnerPainter extends CustomPainter {
  const _SpinnerPainter(
    this.color,
    this.stroke,
    this.phase,
    this.still,
    this.finish,
  );
  final Color color;
  final double stroke, phase, finish;
  final bool still;

  static const _turn = 2 * math.pi;
  static const _arc = 0.32, _breath = 0.07;

  double _part(double begin, double end, Curve curve) =>
      curve.transform(((finish - begin) / (end - begin)).clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final width = math.min(stroke, radius);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final rect = Rect.fromCircle(center: center, radius: radius - width / 2);
    final fill = _part(.3, .6, Curves.easeInOutCubic);
    if (fill == 0) {
      canvas.drawOval(
        rect,
        ring..color = color.withValues(alpha: color.a * .16),
      );
      // Both ends move around the middle of the arc, so neither turns back.
      final arc = still ? _arc : _arc - _breath * math.cos(_turn * phase);
      final close = _part(0, .35, Curves.easeInOutCubic);
      final sweep = arc + (1 - arc) * close;
      final start = (still ? 0 : 2 * phase) - .25 - arc / 2;
      canvas.drawArc(
        rect,
        _turn * start,
        _turn * sweep,
        false,
        ring
          ..color = color
          ..strokeCap = StrokeCap.round,
      );
      return;
    }
    final check = _part(.55, 1, Curves.easeOutCubic);
    if (check > 0) canvas.saveLayer(Offset.zero & size, Paint());
    if (fill == 1) {
      canvas.drawCircle(center, radius, Paint()..color = color);
    } else {
      final grown = width + (radius - width) * fill;
      canvas.drawCircle(
        center,
        radius - grown / 2,
        ring
          ..color = color
          ..strokeWidth = grown,
      );
    }
    if (check == 0) return;
    final path = Path()
      ..moveTo(center.dx - radius * .44, center.dy + radius * .02)
      ..relativeLineTo(radius * .30, radius * .30)
      ..relativeLineTo(radius * .58, -radius * .60);
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * check),
      Paint()
        ..blendMode = BlendMode.clear
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = radius * .19,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SpinnerPainter old) =>
      color != old.color ||
      stroke != old.stroke ||
      phase != old.phase ||
      still != old.still ||
      finish != old.finish;
}
