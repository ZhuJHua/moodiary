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
  bool _animate = false;
  ({double start, double end}) _from = (start: 0, end: 0);

  ({double start, double end}) _segment(double? value) {
    final ({double start, double end}) target;
    if (value != null) {
      target = (start: 0, end: value);
    } else {
      final phase = _animate ? _travel.value : .5;
      final start = -.3 + 1.3 * phase;
      target = (
        start: start,
        end: start + .3 + .18 * math.sin(math.pi * phase),
      );
    }
    return (
      start: lerpDouble(_from.start, target.start, _transition.value)!,
      end: lerpDouble(_from.end, target.end, _transition.value)!,
    );
  }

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
    _from = _segment(oldWidget.value);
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
        child: ClipRRect(
          borderRadius: radius,
          child: ColoredBox(
            color: widget.trackColor ?? colors.surfaceContainerHighest,
            child: AnimatedBuilder(
              animation: Listenable.merge([_travel, _transition]),
              builder: (context, child) {
                final segment = _segment(widget.value);
                final width = segment.end - segment.start;
                if (width <= 0) return const SizedBox.shrink();
                return FractionalTranslation(
                  translation: Offset(rtl ? -segment.start : segment.start, 0),
                  child: FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: width,
                    child: child,
                  ),
                );
              },
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: widget.color ?? colors.primary,
                  borderRadius: radius,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
