import 'dart:async';

import 'package:flutter/widgets.dart';

class _IntegralCurve extends Curve {
  static double delta = 0.01;

  const _IntegralCurve._(this.original, this.integral, this._values);

  final Curve original;
  final double integral;
  final Map<double, double> _values;

  factory _IntegralCurve(Curve original) {
    double integral = 0.0;
    final values = <double, double>{};

    for (double t = 0.0; t <= 1.0; t += delta) {
      integral += original.transform(t) * delta;
      values[t] = integral;
    }
    values[1.0] = integral;

    for (final double t in values.keys) {
      values[t] = values[t]! / integral;
    }

    return _IntegralCurve._(original, integral, values);
  }

  @override
  double transform(double t) {
    if (t < 0) return 0.0;
    for (final key in _values.keys) {
      if (key > t) return _values[key]!;
    }
    return 1.0;
  }
}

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
    Curve accelerationCurve = Curves.decelerate,
    this.decelerationDuration = .zero,
    Curve decelerationCurve = Curves.decelerate,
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
       ),
       _accelerationCurve = _IntegralCurve(accelerationCurve),
       _decelerationCurve = _IntegralCurve(decelerationCurve);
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
  final _IntegralCurve _accelerationCurve;
  final Duration decelerationDuration;
  final _IntegralCurve _decelerationCurve;
  final VoidCallback? onDone;

  @override
  State<StatefulWidget> createState() => _MarqueeState();
}

class _MarqueeState extends State<Marquee> with SingleTickerProviderStateMixin {
  final ScrollController _controller = ScrollController();

  late double _startPosition;
  late double _accelerationTarget;
  late double _linearTarget;
  late double _decelerationTarget;

  late Duration _totalDuration;

  Duration get _accelerationDuration => widget.accelerationDuration;
  Duration? _linearDuration;

  Duration get _decelerationDuration => widget.decelerationDuration;

  bool _running = false;
  int _roundCounter = 0;

  bool get isDone => widget.numberOfRounds == null
      ? false
      : widget.numberOfRounds == _roundCounter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!_running && mounted) {
        if (widget.text.isEmpty) return;
        _running = true;
        if (_controller.hasClients) {
          _controller.jumpTo(_startPosition);
          await Future<void>.delayed(widget.startAfter);
          if (!_running || !mounted) return;
          await Future.doWhile(_scroll);
        }
      }
    });
  }

  Future<bool> _scroll() async {
    if (!_running ||
        !mounted ||
        !_controller.hasClients ||
        widget.text.isEmpty) {
      return false;
    }
    await _makeRoundTrip();
    if (!_running || !mounted) return false;
    if (isDone) {
      widget.onDone?.call();
      return false;
    }
    if (widget.pauseAfterRound > Duration.zero) {
      await Future<void>.delayed(widget.pauseAfterRound);
      if (!_running || !mounted) return false;
    }
    return _running && mounted && !isDone && _controller.hasClients;
  }

  @override
  void didUpdateWidget(Widget oldWidget) {
    super.didUpdateWidget(oldWidget as Marquee);
  }

  @override
  void dispose() {
    _running = false;
    _controller.dispose();
    super.dispose();
  }

  void _initialize(BuildContext context) {
    final totalLength = _getTextWidth(context) + widget.blankSpace;
    final accelerationLength =
        widget._accelerationCurve.integral *
        widget.velocity *
        _accelerationDuration.inMilliseconds /
        1000.0;
    final decelerationLength =
        widget._decelerationCurve.integral *
        widget.velocity *
        _decelerationDuration.inMilliseconds /
        1000.0;
    final linearLength =
        (totalLength - accelerationLength.abs() - decelerationLength.abs()) *
        (widget.velocity > 0 ? 1 : -1);

    _startPosition = 2 * totalLength - widget.startPadding;
    _accelerationTarget = _startPosition + accelerationLength;
    _linearTarget = _accelerationTarget + linearLength;
    _decelerationTarget = _linearTarget + decelerationLength;

    _totalDuration =
        _accelerationDuration +
        _decelerationDuration +
        Duration(milliseconds: (linearLength / widget.velocity * 1000).toInt());
    _linearDuration =
        _totalDuration - _accelerationDuration - _decelerationDuration;
  }

  Future<void> _makeRoundTrip() async {
    if (!_running || !mounted || !_controller.hasClients) return;
    _controller.jumpTo(_startPosition);
    if (!_running || !mounted) return;

    await _accelerate();
    if (!_running || !mounted) return;

    await _moveLinearly();
    if (!_running || !mounted) return;

    await _decelerate();
    if (!_running || !mounted) return;

    _roundCounter++;
  }

  Future<void> _accelerate() async {
    await _animateTo(
      _accelerationTarget,
      _accelerationDuration,
      widget._accelerationCurve,
    );
  }

  Future<void> _moveLinearly() async {
    await _animateTo(_linearTarget, _linearDuration, Curves.linear);
  }

  Future<void> _decelerate() async {
    await _animateTo(
      _decelerationTarget,
      _decelerationDuration,
      widget._decelerationCurve.flipped,
    );
  }

  Future<void> _animateTo(
    double? target,
    Duration? duration,
    Curve curve,
  ) async {
    if (!_controller.hasClients) return;
    if (duration! > Duration.zero) {
      await _controller.animateTo(target!, duration: duration, curve: curve);
    } else {
      _controller.jumpTo(target!);
    }
  }

  double _getTextWidth(BuildContext context) {
    if (widget.text.isEmpty) return 0;
    final painter = TextPainter(
      text: TextSpan(
        text: widget.text,
        style: DefaultTextStyle.of(context).style.merge(widget.style),
      ),
      textDirection: widget.textDirection,
      textScaler: widget.textScaler ?? MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.text.isEmpty) return const SizedBox.shrink();
    _initialize(context);
    return ListView.builder(
      controller: _controller,
      scrollDirection: widget.scrollAxis,
      reverse: widget.scrollAxis == .horizontal
          ? widget.textDirection != Directionality.of(context)
          : widget.textDirection == .rtl,
      physics: const NeverScrollableScrollPhysics(),
      itemBuilder: (_, i) {
        return i.isEven
            ? Text(
                widget.text,
                style: widget.style,
                textScaler: widget.textScaler,
              )
            : SizedBox(
                width: widget.scrollAxis == .horizontal
                    ? widget.blankSpace
                    : null,
                height: widget.scrollAxis == .vertical
                    ? widget.blankSpace
                    : null,
              );
      },
    );
  }
}
