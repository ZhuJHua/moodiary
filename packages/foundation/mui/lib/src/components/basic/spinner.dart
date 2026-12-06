import 'dart:math' as math;

import 'package:flutter/physics.dart';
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
    duration: const Duration(milliseconds: 1100),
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
        context.theme.colors.onSurfaceVariant;
    final spring = context.theme.motion.springSnappy;
    Widget result = AnimatedBuilder(
      animation: Listenable.merge([_spin, _finish]),
      builder: (context, child) => CustomPaint(
        size: Size.square(widget.size),
        painter: _SpinnerPainter(
          color,
          widget._stroke,
          _spin.value,
          !_animate,
          _finish.value,
          spring,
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
    this.spring,
  );
  final Color color;
  final double stroke, phase, finish;
  final bool still;
  final SpringDescription spring;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final elapsed = finish * 600;
    if (elapsed < 100) {
      final opacity = 1 - elapsed / 100;
      final arc = still ? 1.5 : 1 - 0.5 * math.cos(phase * 2 * math.pi);
      final paint = Paint()
        ..color = color.withValues(alpha: color.a * opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.min(stroke, radius * 2)
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(
          center: center,
          radius: (radius - paint.strokeWidth / 2) * (0.6 + 0.4 * opacity),
        ),
        math.pi * (2 * (still ? 0 : phase) - 0.5),
        arc * math.pi,
        false,
        paint,
      );
      return;
    }
    final scale = finish == 1
        ? 1.0
        : SpringSimulation(spring, 0, 1, 0).x((elapsed - 100) / 1000);
    final fraction = ((elapsed - 400) / 200).clamp(0.0, 1.0);
    if (fraction > 0) canvas.saveLayer(Offset.zero & size, Paint());
    canvas.drawCircle(center, radius * scale, Paint()..color = color);
    if (fraction == 0) return;
    final path = Path()
      ..moveTo(center.dx - radius * .48, center.dy)
      ..relativeLineTo(radius * .32, radius * .32)
      ..relativeLineTo(radius * .66, -radius * .68);
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * fraction),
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
      finish != old.finish ||
      spring != old.spring;
}
