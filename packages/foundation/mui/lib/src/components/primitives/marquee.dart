import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:mui/src/themes/typography.dart';

class Marquee extends StatefulWidget {
  Marquee({
    super.key,
    required this.text,
    this.style,
    this.textScaler,
    this.textDirection = .ltr,
    this.scrollAxis = .horizontal,
    this.crossAxisAlignment = .center,
    this.blankSpace = 0.0,
    this.velocity = 50.0,
    this.startAfter = .zero,
    this.pauseAfterRound = .zero,
    this.fadingEdgeStartFraction = 0.0,
    this.fadingEdgeEndFraction = 0.0,
    this.numberOfRounds,
    this.startPadding = 0.0,
    this.accelerationDuration = .zero,
    this._accelerationCurve = Curves.decelerate,
    this.decelerationDuration = .zero,
    this._decelerationCurve = Curves.decelerate,
    this.onDone,
  }) : assert(!blankSpace.isNaN),
       assert(blankSpace >= 0, "The blankSpace needs to be positive or zero."),
       assert(blankSpace.isFinite),
       assert(!velocity.isNaN),
       assert(velocity != 0.0, "The velocity cannot be zero."),
       assert(velocity.isFinite),
       assert(
         pauseAfterRound >= Duration.zero,
         "The pauseAfterRound cannot be negative as time travel isn't "
         "invented yet.",
       ),
       assert(
         fadingEdgeStartFraction >= 0 && fadingEdgeStartFraction <= 1,
         "The fadingEdgeGradientFractionOnStart value should be between 0 and "
         "1, inclusive",
       ),
       assert(
         fadingEdgeEndFraction >= 0 && fadingEdgeEndFraction <= 1,
         "The fadingEdgeGradientFractionOnEnd value should be between 0 and "
         "1, inclusive",
       ),
       assert(numberOfRounds == null || numberOfRounds > 0),
       assert(
         accelerationDuration >= Duration.zero,
         "The accelerationDuration cannot be negative as time travel isn't "
         "invented yet.",
       ),
       assert(
         decelerationDuration >= Duration.zero,
         "The decelerationDuration must be positive or zero as time travel "
         "isn't invented yet.",
       );
  final String text;
  final TextStyle? style;
  final TextScaler? textScaler;
  final TextDirection textDirection;
  final Axis scrollAxis;
  final CrossAxisAlignment crossAxisAlignment;
  final double blankSpace;
  final double velocity;
  final Duration startAfter;
  final Duration pauseAfterRound;
  final int? numberOfRounds;
  final double fadingEdgeStartFraction;
  final double fadingEdgeEndFraction;
  final double startPadding;
  final Duration accelerationDuration;
  final Curve _accelerationCurve;
  final Duration decelerationDuration;
  final Curve _decelerationCurve;
  final VoidCallback? onDone;

  @override
  State<StatefulWidget> createState() => _MarqueeState();
}

class _MarqueeState extends State<Marquee> with SingleTickerProviderStateMixin {
  late final _offset = AnimationController.unbounded(vsync: this);
  Timer? _delay;
  double _extent = 0;
  bool _scheduled = false;
  bool _reduced = false;
  int _completedRounds = 0;
  bool _doneDelivered = false;
  TextStyle? _style;
  TextScaler? _scaler;

  bool get _isDone =>
      widget.numberOfRounds != null &&
      _completedRounds >= widget.numberOfRounds!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveText();
  }

  @override
  void didUpdateWidget(Marquee oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text ||
        oldWidget.numberOfRounds != widget.numberOfRounds) {
      _completedRounds = 0;
      _doneDelivered = false;
    }
    _resolveText();
    if (oldWidget.text != widget.text ||
        oldWidget.textDirection != widget.textDirection ||
        oldWidget.scrollAxis != widget.scrollAxis ||
        oldWidget.blankSpace != widget.blankSpace ||
        oldWidget.velocity != widget.velocity ||
        oldWidget.startAfter != widget.startAfter ||
        oldWidget.pauseAfterRound != widget.pauseAfterRound ||
        oldWidget.numberOfRounds != widget.numberOfRounds ||
        oldWidget.accelerationDuration != widget.accelerationDuration ||
        oldWidget.decelerationDuration != widget.decelerationDuration ||
        oldWidget._accelerationCurve != widget._accelerationCurve ||
        oldWidget._decelerationCurve != widget._decelerationCurve) {
      _restart();
    }
  }

  void _deliverDoneOnce() {
    if (_doneDelivered || !mounted) return;
    _doneDelivered = true;
    widget.onDone?.call();
  }

  void _resolveText() {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final style = resolveAccessibleTextStyle(context, widget.style);
    final scaler = widget.textScaler ?? MediaQuery.textScalerOf(context);
    if (_reduced == reduced && _style == style && _scaler == scaler) return;
    final wasRunning = !_reduced && (_offset.isAnimating || _delay != null);
    _reduced = reduced;
    _style = style;
    _scaler = scaler;
    if (reduced && wasRunning && widget.numberOfRounds != null && !_isDone) {
      _completedRounds = widget.numberOfRounds!;
      _delay?.cancel();
      _delay = null;
      _offset.value = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) => _deliverDoneOnce());
      return;
    }
    _restart();
  }

  void _measure(double extent) {
    if (_extent == extent) return;
    _extent = extent;
    _restart();
  }

  // Layout supplies the exact distance, including wrapped vertical text.
  // Coalesce changes to constraints, inherited styles and timing in one frame.
  void _restart() {
    _delay?.cancel();
    _delay = null;
    _offset.value = 0;
    if (_scheduled || _reduced || _isDone || widget.text.isEmpty) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted ||
          _reduced ||
          _isDone ||
          widget.text.isEmpty ||
          _extent <= 0) {
        return;
      }
      final distance = _extent + widget.blankSpace;
      final round = _RoundCurve(widget, distance);
      void start() {
        if (!mounted || _reduced || _isDone) return;
        _offset.value = 0;
        _offset
            .animateTo(
              distance * widget.velocity.sign,
              duration: round.duration,
              curve: round,
            )
            .then((_) {
              // Resetting or disposing the controller cancels its TickerFuture.
              if (!mounted || _reduced || _offset.value == 0) return;
              _completedRounds++;
              if (_isDone) {
                _deliverDoneOnce();
              } else if (widget.pauseAfterRound > Duration.zero) {
                _delay = Timer(widget.pauseAfterRound, start);
              } else {
                start();
              }
            });
      }

      if (widget.startAfter > Duration.zero && _completedRounds == 0) {
        _delay = Timer(widget.startAfter, start);
      } else {
        start();
      }
    });
  }

  @override
  void dispose() {
    _delay?.cancel();
    _offset.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.text.isEmpty) return const SizedBox.shrink();
    if (_reduced) {
      return Text(
        widget.text,
        style: widget.style,
        textScaler: _scaler,
        textDirection: widget.textDirection,
        maxLines: 1,
        overflow: .ellipsis,
      );
    }
    return RepaintBoundary(
      child: _MarqueeText(
        span: TextSpan(text: widget.text, style: _style),
        direction: widget.textDirection,
        scaler: _scaler!,
        axis: widget.scrollAxis,
        alignment: widget.crossAxisAlignment,
        gap: widget.blankSpace,
        padding: widget.startPadding,
        offset: _offset,
        onMeasure: _measure,
      ),
    );
  }
}

// Integrate the supplied velocity curves once per run. A small uniform table
// permits direct interpolation at any frame time, including skipped frames.
class _Ramp {
  _Ramp(Curve curve, Duration duration)
    : seconds = duration.inMicroseconds / 1e6 {
    if (seconds == 0) return;
    var previous = curve.transform(0);
    for (var i = 1; i <= _steps; i++) {
      final next = curve.transform(i / _steps);
      _area.add(_area.last + (previous + next) * seconds / (2 * _steps));
      previous = next;
    }
  }

  static const _steps = 16;
  final double seconds;
  final _area = <double>[0];
  double get total => _area.last;

  double at(double time) {
    if (time >= seconds) return total;
    final index = time / seconds * _steps;
    final i = math.min(index.floor(), _steps - 1);
    return _area[i] + (_area[i + 1] - _area[i]) * (index - i);
  }
}

class _RoundCurve extends Curve {
  _RoundCurve(Marquee marquee, double distance)
    : enter = _Ramp(marquee._accelerationCurve, marquee.accelerationDuration),
      exit = _Ramp(marquee._decelerationCurve, marquee.decelerationDuration) {
    // If both ramps alone exceed a short run, scale their speed to fit.
    cruise = math.max(
      0,
      distance / marquee.velocity.abs() - enter.total - exit.total,
    );
    seconds = enter.seconds + cruise + exit.seconds;
    duration = Duration(microseconds: math.max(1, (seconds * 1e6).round()));
  }

  final _Ramp enter, exit;
  late final double cruise, seconds;
  late final Duration duration;

  @override
  double transformInternal(double t) {
    final time = seconds * t;
    final total = enter.total + cruise + exit.total;
    if (time < enter.seconds) return enter.at(time) / total;
    if (time < enter.seconds + cruise) {
      return (enter.total + time - enter.seconds) / total;
    }
    return 1 - exit.at(seconds - time) / total;
  }
}

class _MarqueeText extends LeafRenderObjectWidget {
  const _MarqueeText({
    required this.span,
    required this.direction,
    required this.scaler,
    required this.axis,
    required this.alignment,
    required this.gap,
    required this.padding,
    required this.offset,
    required this.onMeasure,
  });

  final TextSpan span;
  final TextDirection direction;
  final TextScaler scaler;
  final Axis axis;
  final CrossAxisAlignment alignment;
  final double gap, padding;
  final Animation<double> offset;
  final ValueChanged<double> onMeasure;

  @override
  _RenderMarquee createRenderObject(BuildContext context) =>
      _RenderMarquee(this);

  @override
  void updateRenderObject(BuildContext context, _RenderMarquee renderObject) {
    renderObject.update(this);
  }
}

class _RenderMarquee extends RenderBox {
  _RenderMarquee(this._config) {
    _configurePainter();
  }

  final _painter = TextPainter();
  _MarqueeText _config;
  bool get _horizontal => _config.axis == Axis.horizontal;

  @override
  bool hitTestSelf(Offset position) => true;

  void _configurePainter() {
    _painter
      ..text = _config.span
      ..textDirection = _config.direction
      ..textScaler = _config.scaler
      ..maxLines = _horizontal ? 1 : null;
  }

  void update(_MarqueeText config) {
    final old = _config;
    _config = config;
    if (attached && old.offset != config.offset) {
      old.offset.removeListener(markNeedsPaint);
      config.offset.addListener(markNeedsPaint);
    }
    if (old.span != config.span ||
        old.direction != config.direction ||
        old.scaler != config.scaler ||
        old.axis != config.axis) {
      _configurePainter();
      markNeedsLayout();
      markNeedsSemanticsUpdate();
    } else if (old.offset != config.offset ||
        old.padding != config.padding ||
        old.gap != config.gap ||
        old.alignment != config.alignment) {
      markNeedsPaint();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _config.offset.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _config.offset.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void dispose() {
    _painter.dispose();
    super.dispose();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..textDirection = _config.direction
      ..label = _config.span.text!;
  }

  double _layoutWidth = double.infinity;

  Size _measure(double width) {
    final maxWidth = _horizontal ? double.infinity : width;
    _painter.layout(maxWidth: maxWidth);
    final result = _painter.size;
    // A speculative dry/intrinsic query must not affect the next paint.
    if (maxWidth != _layoutWidth) _painter.layout(maxWidth: _layoutWidth);
    return result;
  }

  @override
  double computeMinIntrinsicWidth(double height) {
    if (_horizontal) return computeMaxIntrinsicWidth(height);
    _painter.layout(maxWidth: _layoutWidth);
    return _painter.minIntrinsicWidth;
  }

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _measure(double.infinity).width;
  @override
  double computeMinIntrinsicHeight(double width) => _measure(width).height;
  @override
  double computeMaxIntrinsicHeight(double width) => _measure(width).height;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_measure(constraints.maxWidth));

  @override
  void performLayout() {
    _layoutWidth = _horizontal ? double.infinity : constraints.maxWidth;
    _painter.layout(maxWidth: _layoutWidth);
    size = constraints.constrain(_painter.size);
    _config.onMeasure(_horizontal ? _painter.width : _painter.height);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty) return;
    final extent = _horizontal ? _painter.width : _painter.height;
    final stride = extent + _config.gap;
    if (extent <= 0 || stride <= 0) return;
    final rtl = _config.direction == TextDirection.rtl;
    final viewport = _horizontal ? size.width : size.height;
    final slack = _horizontal
        ? size.height - _painter.height
        : size.width - _painter.width;
    final cross = switch (_config.alignment) {
      CrossAxisAlignment.start => !_horizontal && rtl ? slack : 0.0,
      CrossAxisAlignment.end => !_horizontal && rtl ? 0.0 : slack,
      _ => slack / 2,
    };
    final travel = (_config.offset.value - _config.padding) % stride;
    final canvas = context.canvas;
    canvas.save();
    canvas.clipRect(offset & size);
    // Normally two copies suffice. A wider viewport can fit more repeats.
    for (var pos = -travel; pos < viewport; pos += stride) {
      final main = rtl ? viewport - extent - pos : pos;
      _painter.paint(
        canvas,
        offset + (_horizontal ? Offset(main, cross) : Offset(cross, main)),
      );
    }
    canvas.restore();
  }
}
