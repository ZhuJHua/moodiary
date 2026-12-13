import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

class MSlider extends StatefulWidget {
  const MSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.onChangeStart,
    this.onChangeEnd,
    this.label,
    this.tickLabel,
    this.semanticFormatter,
  }) : assert(min < max && value >= min && value <= max),
       assert(divisions == null || divisions > 0),
       _compact = false;

  const MSlider.compact({
    super.key,
    required this.value,
    this.min = 0,
    this.max = 1,
  }) : assert(min < max && value >= min && value <= max),
       _compact = true,
       onChanged = null,
       divisions = null,
       onChangeStart = null,
       onChangeEnd = null,
       label = null,
       tickLabel = null,
       semanticFormatter = null;

  final double value, min, max;
  final int? divisions;
  final ValueChanged<double>? onChanged, onChangeStart, onChangeEnd;
  final String? label;

  /// The caption under a division, or null to leave that one unlabeled.
  final String? Function(int index)? tickLabel;
  final String Function(double)? semanticFormatter;
  final bool _compact;

  @override
  State<MSlider> createState() => _MSliderState();
}

class _MSliderState extends State<MSlider> with TickerProviderStateMixin {
  late final _shown = ValueNotifier(widget.value);
  late final _fraction = AnimationController(vsync: this, value: _target);
  late final _press = AnimationController(vsync: this);
  late final _repaint = Listenable.merge([_fraction, _press]);
  double get _target => ((_shown.value - widget.min) / _range).clamp(0.0, 1.0);
  Duration get _fast => context.motion(context.theme.motion.fast);
  double get _pressure => widget.onChanged == null
      ? 0
      : _dragging || _pressed
      ? 1
      : _hovered
      ? .4
      : 0;
  _TickLabels? _labels;

  void _move(
    AnimationController controller,
    double target, {
    bool snap = false,
  }) {
    final duration = snap ? Duration.zero : _fast;
    if (duration == Duration.zero) {
      if (controller.isAnimating || controller.value != target) {
        controller.value = target;
      }
    } else if (controller.isAnimating || controller.value != target) {
      controller.animateTo(target, duration: duration, curve: Curves.easeOut);
    }
  }

  void _show(double value, {bool rangeChanged = false}) {
    if (_shown.value == value && !rangeChanged) return;
    _shown.value = value;
    _move(
      _fraction,
      _target,
      snap: widget._compact || (_dragging && widget.divisions == null),
    );
  }

  void _setPressed(bool pressed) {
    _pressed = pressed;
    _move(_press, _pressure);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_fast == Duration.zero) {
      _move(_fraction, _target);
      _move(_press, _pressure);
    }
  }

  final _focus = FocusNode();
  bool _dragging = false;
  bool _hovered = false, _pressed = false;
  double get _range => widget.max - widget.min;
  double get _step => _range / (widget.divisions ?? 20);

  double _atFraction(double fraction) {
    final bounded = fraction.clamp(0.0, 1.0);
    final divisions = widget.divisions;
    final raw =
        widget.min +
        _range *
            (divisions == null
                ? bounded
                : (bounded * divisions).round() / divisions);
    return raw.clamp(widget.min, widget.max);
  }

  double _next(int direction) =>
      _atFraction((widget.value + direction * _step - widget.min) / _range);
  String _format(double value) =>
      widget.semanticFormatter?.call(value) ??
      '${((value - widget.min) / _range * 100).round()}%';

  @override
  void didUpdateWidget(MSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    final rangeChanged =
        oldWidget.min != widget.min ||
        oldWidget.max != widget.max ||
        oldWidget.divisions != widget.divisions;
    if (widget.onChanged == null || rangeChanged) {
      _dragging = false;
      _setPressed(false);
    }
    if (!_dragging) _show(widget.value, rangeChanged: rangeChanged);
  }

  void _hapticForTransition(double previous, double next) {
    final divisions = widget.divisions;
    if (divisions != null) {
      final prevIndex = ((previous - widget.min) / _range * divisions).round();
      final nextIndex = ((next - widget.min) / _range * divisions).round();
      if (prevIndex != nextIndex) MHaptics.tick(context);
    } else if (next != previous && (next == widget.min || next == widget.max)) {
      MHaptics.medium(context);
    }
  }

  void _commit(double value) {
    _hapticForTransition(widget.value, value);
    widget.onChangeStart?.call(widget.value);
    widget.onChanged?.call(value);
    widget.onChangeEnd?.call(value);
  }

  @override
  void dispose() {
    _focus.dispose();
    _fraction.dispose();
    _press.dispose();
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final compact = widget._compact;
    final pointer = theme.density.mode == MuiDensityMode.pointer;
    final trackHeight = compact
        ? 8.0
        : pointer
        ? 10.0
        : 14.0;
    final handleHeight = compact
        ? 18.0
        : pointer
        ? 22.0
        : 30.0;
    final heldHeight = handleHeight + 8;
    final inset = trackHeight / 2;
    final enabled = widget.onChanged != null;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final focusRing =
        enabled && _focus.hasFocus && MInputScope.focusVisibleOf(context);
    final fast = context.motion(theme.motion.fast);
    final color = enabled || compact
        ? theme.colors.accent
        : Color.alphaBlend(theme.disabledForeground, theme.colors.background);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : constraints.constrainWidth(144);
        final trackWidth = math.max(0.0, width - 2 * inset);
        final height = compact
            ? 20.0
            : pointer
            ? theme.density.controlMd
            : theme.density.hitTarget;
        double at(Offset offset) => _atFraction(
          trackWidth == 0
              ? 0
              : ((rtl ? width - offset.dx : offset.dx) - inset) / trackWidth,
        );
        final divisions = widget.divisions;
        final spacing = divisions == null ? 0.0 : trackWidth / divisions;
        Widget track = SizedBox(
          width: width,
          height: height,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _SliderPainter(
                repaint: _repaint,
                fraction: _fraction,
                press: _press,
                trackHeight: trackHeight,
                handleHeight: handleHeight,
                ticks: spacing >= 12 ? divisions! : 0,
                endDot: !compact && divisions == null,
                rtl: rtl,
                color: color,
                rail: theme.colors.fill,
                activeTick: theme.colors.onAccent,
                tick: theme.colors.textMuted,
                ring: focusRing ? theme.colors.focus : null,
                ringWidth: theme.borders.focusRing,
              ),
              child: enabled && widget.label != null
                  ? IgnorePointer(
                      child: Flow(
                        clipBehavior: Clip.none,
                        delegate: _ValuePill(_fraction, rtl, heldHeight),
                        children: [
                          AnimatedOpacity(
                            opacity: _dragging ? 1 : 0,
                            duration: fast,
                            child: DecoratedBox(
                              decoration: MuiShape.decoration(
                                color: theme.colors.inverse,
                                borderRadius: BorderRadius.circular(
                                  MuiRadius.forHeight(28),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                child: Text(
                                  widget.label!,
                                  style: theme.typography.labelMedium.withColor(
                                    theme.colors.onInverse,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : null,
            ),
          ),
        );
        final tickLabel = widget.tickLabel;
        if (tickLabel != null && divisions != null) {
          final labels = [
            for (var i = 0; i <= divisions; i++)
              if (tickLabel(i) case final label?) (i, label),
          ];
          final old = _labels;
          if (old == null ||
              old.inset != inset ||
              old.spacing != spacing ||
              old.width != width ||
              old.min != widget.min ||
              old.range != _range ||
              old.divisions != divisions ||
              !listEquals(old.labels, labels)) {
            _labels = _TickLabels(
              labels: labels,
              shown: _shown,
              min: widget.min,
              range: _range,
              divisions: divisions,
              inset: inset,
              spacing: spacing,
              width: width,
            );
          }
          track = Column(mainAxisSize: .min, children: [track, _labels!]);
        }
        if (compact) {
          return IgnorePointer(child: ExcludeSemantics(child: track));
        }
        void update(Offset offset) {
          final value = at(offset);
          final starting = !_dragging;
          if (starting) {
            setState(() => _dragging = true);
            _move(_press, _pressure);
          }
          final previous = _shown.value;
          if (!starting && previous == value) return;
          _show(value);
          _hapticForTransition(previous, value);
          widget.onChanged?.call(value);
        }

        void finish() {
          if (!_dragging) return;
          final value = _shown.value;
          setState(() => _dragging = false);
          _move(_press, _pressure);
          _show(widget.value);
          if (enabled) widget.onChangeEnd?.call(value);
        }

        return ValueListenableBuilder<double>(
          valueListenable: _shown,
          builder: (context, shown, child) => Semantics(
            container: true,
            slider: true,
            enabled: enabled,
            focusable: enabled,
            focused: enabled && _focus.hasFocus,
            value: _format(shown),
            increasedValue: enabled ? _format(_next(1)) : null,
            decreasedValue: enabled ? _format(_next(-1)) : null,
            onIncrease: enabled ? () => _commit(_next(1)) : null,
            onDecrease: enabled ? () => _commit(_next(-1)) : null,
            child: child,
          ),
          child: CallbackShortcuts(
            bindings: {
              for (final key in [
                rtl
                    ? LogicalKeyboardKey.arrowLeft
                    : LogicalKeyboardKey.arrowRight,
                LogicalKeyboardKey.arrowUp,
              ])
                SingleActivator(key): () => _commit(_next(1)),
              for (final key in [
                rtl
                    ? LogicalKeyboardKey.arrowRight
                    : LogicalKeyboardKey.arrowLeft,
                LogicalKeyboardKey.arrowDown,
              ])
                SingleActivator(key): () => _commit(_next(-1)),
              const SingleActivator(LogicalKeyboardKey.home): () =>
                  _commit(widget.min),
              const SingleActivator(LogicalKeyboardKey.end): () =>
                  _commit(widget.max),
            },
            child: FocusableActionDetector(
              includeFocusSemantics: false,
              enabled: enabled,
              focusNode: _focus,
              onFocusChange: (_) => setState(() {}),
              mouseCursor: enabled
                  ? SystemMouseCursors.click
                  : SystemMouseCursors.basic,
              onShowHoverHighlight: (value) {
                _hovered = value;
                _move(_press, _pressure);
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTapDown: enabled ? (_) => _setPressed(true) : null,
                onTapCancel: enabled ? () => _setPressed(false) : null,
                onTapUp: enabled
                    ? (details) {
                        _setPressed(false);
                        _focus.requestFocus();
                        _commit(at(details.localPosition));
                      }
                    : null,
                onHorizontalDragStart: enabled
                    ? (details) {
                        _focus.requestFocus();
                        widget.onChangeStart?.call(widget.value);
                        update(details.localPosition);
                      }
                    : null,
                onHorizontalDragUpdate: enabled
                    ? (details) => update(details.localPosition)
                    : null,
                onHorizontalDragEnd: enabled ? (_) => finish() : null,
                onHorizontalDragCancel: enabled ? finish : null,
                child: ExcludeSemantics(child: track),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ValuePill extends FlowDelegate {
  _ValuePill(this.fraction, this.rtl, this.heldHeight)
    : super(repaint: fraction);
  final Animation<double> fraction;
  final bool rtl;
  final double heldHeight;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints(maxWidth: constraints.maxWidth);

  @override
  void paintChildren(FlowPaintingContext context) {
    final size = context.getChildSize(0)!;
    final t = rtl ? 1 - fraction.value : fraction.value;
    context.paintChild(
      0,
      transform: Matrix4.translationValues(
        (context.size.width - size.width) * t,
        (context.size.height - heldHeight) / 2 - 4 - size.height,
        0,
      ),
    );
  }

  @override
  bool shouldRepaint(_ValuePill old) =>
      fraction != old.fraction ||
      rtl != old.rtl ||
      heldHeight != old.heldHeight;
}

class _TickLabels extends StatelessWidget {
  const _TickLabels({
    required this.labels,
    required this.shown,
    required this.min,
    required this.range,
    required this.divisions,
    required this.inset,
    required this.spacing,
    required this.width,
  });

  final List<(int, String)> labels;
  final ValueNotifier<double> shown;
  final int divisions;
  final double min, range, inset, spacing, width;

  @override
  Widget build(BuildContext context) {
    final style = context.theme.typography.labelMedium;
    double x(int i) => (inset + labels[i].$1 * spacing).clamp(0.0, width);
    Widget caption(int i, bool selected) {
      final center = x(i);
      final start = i == 0
          ? 0.0
          : math.min(center, (x(i - 1) + center) / 2 + 2);
      final end = i == labels.length - 1
          ? width
          : math.max(center, (center + x(i + 1)) / 2 - 2);
      final half = math.min(center - start, end - center);
      final first = i == 0 && labels[i].$1 == 0;
      final last = i == labels.length - 1 && labels[i].$1 == divisions;
      return PositionedDirectional(
        start: first || last ? start : center - half,
        top: 0,
        bottom: 0,
        width: first || last ? end - start : 2 * half,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: first
              ? .centerStart
              : last
              ? .centerEnd
              : .center,
          child: Text(
            labels[i].$2,
            style: selected ? style.emphasized.text : style.textMuted,
          ),
        ),
      );
    }

    // Reuse all unchanged subtrees when the selected tick moves.
    final normal = [for (var i = 0; i < labels.length; i++) caption(i, false)];
    final active = [for (var i = 0; i < labels.length; i++) caption(i, true)];
    return SizedBox(
      width: width,
      height: MediaQuery.textScalerOf(context).scale(20),
      child: ValueListenableBuilder<double>(
        valueListenable: shown,
        builder: (context, value, _) {
          final selected = ((value - min) / range * divisions).round();
          return Stack(
            children: [
              for (var i = 0; i < labels.length; i++)
                if (labels[i].$1 == selected) active[i] else normal[i],
            ],
          );
        },
      ),
    );
  }
}

/// The active and inactive bars stop short of the handle, which thins and
/// grows as it is pressed.
class _SliderPainter extends CustomPainter {
  _SliderPainter({
    required super.repaint,
    required this.fraction,
    required this.press,
    required this.trackHeight,
    required this.handleHeight,
    required this.ticks,
    required this.endDot,
    required this.rtl,
    required this.color,
    required this.rail,
    required this.activeTick,
    required this.tick,
    required this.ringWidth,
    required this.ring,
  });

  final Animation<double> fraction, press;
  final double trackHeight, handleHeight;
  final _fill = Paint();
  late final _stroke = Paint()..style = PaintingStyle.stroke;
  late final _activeDot = activeTick.withValues(alpha: .7);
  late final _dot = tick.withValues(alpha: .5);
  final int ticks;
  final bool endDot, rtl;
  final Color color, rail, activeTick, tick;
  final double ringWidth;
  final Color? ring;

  @override
  void paint(Canvas canvas, Size size) {
    if (rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final y = size.height / 2;
    final inset = trackHeight / 2;
    final span = math.max(0.0, size.width - trackHeight);
    final x = inset + span * fraction.value;
    final width = 4 - 1.5 * press.value;
    final gap = trackHeight * .35 + press.value + width / 2;
    final outer = Radius.circular(inset);
    const inner = Radius.circular(2);
    void bar(double left, double right, Radius start, Radius end, Color color) {
      if (right <= left) return;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(left, y - inset, right, y + inset),
          topLeft: start,
          bottomLeft: start,
          topRight: end,
          bottomRight: end,
        ),
        _fill..color = color,
      );
    }

    bar(0, x - gap, outer, inner, color);
    bar(x + gap, size.width, inner, outer, rail);
    for (var i = 0; i <= ticks && (ticks > 0 || endDot); i++) {
      final dot = inset + (endDot ? span : span * i / ticks);
      if ((dot - x).abs() < gap + 3) continue;
      canvas.drawCircle(
        Offset(dot, y),
        2,
        _fill..color = dot < x ? _activeDot : _dot,
      );
    }
    final handle = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(x, y),
        width: width,
        height: handleHeight + 8 * press.value,
      ),
      Radius.circular(width / 2),
    );
    if (ring case final ring?) {
      canvas.drawRRect(
        handle.inflate(3 + ringWidth / 2),
        _stroke
          ..color = ring
          ..strokeWidth = ringWidth,
      );
    }
    canvas.drawRRect(handle, _fill..color = color);
  }

  @override
  bool shouldRepaint(_SliderPainter old) =>
      old.fraction != fraction ||
      old.press != press ||
      old.trackHeight != trackHeight ||
      old.handleHeight != handleHeight ||
      old.ticks != ticks ||
      old.endDot != endDot ||
      old.rtl != rtl ||
      old.color != color ||
      old.rail != rail ||
      old.activeTick != activeTick ||
      old.tick != tick ||
      old.ring != ring ||
      old.ringWidth != ringWidth;
}
