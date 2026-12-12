import 'dart:math' as math;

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

class _MSliderState extends State<MSlider> {
  final _focus = FocusNode();
  double? _dragValue;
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
    if (widget.onChanged == null ||
        oldWidget.min != widget.min ||
        oldWidget.max != widget.max ||
        oldWidget.divisions != widget.divisions) {
      _dragValue = null;
    }
    if (widget.onChanged == null) _pressed = false;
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
    final shown = enabled ? _dragValue ?? widget.value : widget.value;
    final target = (shown - widget.min) / _range;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final dragging = _dragValue != null;
    final press = !enabled
        ? 0.0
        : dragging || _pressed
        ? 1.0
        : _hovered
        ? .4
        : 0.0;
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
        final glide = compact || (dragging && divisions == null);
        Widget track = TweenAnimationBuilder<double>(
          tween: Tween(end: target),
          duration: glide ? Duration.zero : fast,
          curve: Curves.easeOut,
          builder: (context, fraction, child) => SizedBox(
            width: width,
            height: height,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: press),
                    duration: fast,
                    curve: Curves.easeOut,
                    builder: (context, press, _) => CustomPaint(
                      painter: _SliderPainter(
                        fraction: fraction,
                        press: press,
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
                    ),
                  ),
                ),
                if (enabled && widget.label != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: (height + heldHeight) / 2 + 4,
                    child: Align(
                      alignment: Alignment(
                        (rtl ? 1 - fraction : fraction) * 2 - 1,
                        0,
                      ),
                      child: child,
                    ),
                  ),
              ],
            ),
          ),
          child: enabled && widget.label != null
              ? IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: dragging ? 1 : 0,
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
                )
              : null,
        );
        final tickLabel = widget.tickLabel;
        if (tickLabel != null && divisions != null) {
          final labels = [
            for (var i = 0; i <= divisions; i++)
              if (tickLabel(i) case final label?) (i, label),
          ];
          track = Column(
            mainAxisSize: .min,
            children: [
              track,
              _TickLabels(
                labels: labels,
                selected: (target * divisions).round(),
                inset: inset,
                spacing: spacing,
                width: width,
              ),
            ],
          );
        }
        if (compact) {
          return IgnorePointer(child: ExcludeSemantics(child: track));
        }
        void update(Offset offset) {
          final value = at(offset);
          if (_dragValue == value) return;
          final previous = _dragValue ?? widget.value;
          setState(() => _dragValue = value);
          _hapticForTransition(previous, value);
          widget.onChanged?.call(value);
        }

        void finish() {
          final value = _dragValue;
          setState(() => _dragValue = null);
          if (enabled && value != null) widget.onChangeEnd?.call(value);
        }

        return Semantics(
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
              onShowHoverHighlight: (value) => setState(() => _hovered = value),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTapDown: enabled
                    ? (_) => setState(() => _pressed = true)
                    : null,
                onTapCancel: enabled
                    ? () => setState(() => _pressed = false)
                    : null,
                onTapUp: enabled
                    ? (details) {
                        setState(() => _pressed = false);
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

class _TickLabels extends StatelessWidget {
  const _TickLabels({
    required this.labels,
    required this.selected,
    required this.inset,
    required this.spacing,
    required this.width,
  });

  final List<(int, String)> labels;
  final int selected;
  final double inset, spacing, width;

  @override
  Widget build(BuildContext context) {
    final style = context.theme.typography.labelMedium;
    var gap = width;
    for (var i = 1; i < labels.length; i++) {
      gap = math.min(gap, (labels[i].$1 - labels[i - 1].$1) * spacing);
    }
    final slot = math.max(0.0, gap - 4);
    return SizedBox(
      width: width,
      height: MediaQuery.textScalerOf(context).scale(20),
      child: Stack(
        children: [
          for (final (index, label) in labels)
            PositionedDirectional(
              start: (inset + index * spacing - slot / 2).clamp(
                0,
                math.max(0.0, width - slot),
              ),
              top: 0,
              bottom: 0,
              width: slot,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: switch (inset + index * spacing) {
                  final x when x < slot / 2 => .centerStart,
                  final x when x > width - slot / 2 => .centerEnd,
                  _ => .center,
                },
                child: Text(
                  label,
                  style: index == selected
                      ? style.emphasized.text
                      : style.textMuted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The active and inactive bars stop short of the handle, which thins and
/// grows as it is pressed.
class _SliderPainter extends CustomPainter {
  const _SliderPainter({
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

  final double fraction, press, trackHeight, handleHeight;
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
    final x = inset + span * fraction;
    final width = 4 - 1.5 * press;
    final gap = trackHeight * .35 + press + width / 2;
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
        Paint()..color = color,
      );
    }

    bar(0, x - gap, outer, inner, color);
    bar(x + gap, size.width, inner, outer, rail);
    final dots = [
      for (var i = 0; i <= ticks && ticks > 0; i++) inset + span * i / ticks,
      if (endDot) inset + span,
    ];
    for (final dot in dots) {
      if ((dot - x).abs() < gap + 3) continue;
      canvas.drawCircle(
        Offset(dot, y),
        2,
        Paint()
          ..color = dot < x
              ? activeTick.withValues(alpha: .7)
              : tick.withValues(alpha: .5),
      );
    }
    final handle = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(x, y),
        width: width,
        height: handleHeight + 8 * press,
      ),
      Radius.circular(width / 2),
    );
    if (ring case final ring?) {
      canvas.drawRRect(
        handle.inflate(3 + ringWidth / 2),
        Paint()
          ..color = ring
          ..style = PaintingStyle.stroke
          ..strokeWidth = ringWidth,
      );
    }
    canvas.drawRRect(handle, Paint()..color = color);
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
