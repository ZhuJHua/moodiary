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
       semanticFormatter = null;

  final double value, min, max;
  final int? divisions;
  final ValueChanged<double>? onChanged, onChangeStart, onChangeEnd;
  final String? label;
  final String Function(double)? semanticFormatter;
  final bool _compact;

  @override
  State<MSlider> createState() => _MSliderState();
}

class _MSliderState extends State<MSlider> {
  final _focus = FocusNode();
  double? _dragValue;
  bool _focused = false, _hovered = false;
  double get _range => widget.max - widget.min;
  double get _step => _range / (widget.divisions ?? 20);

  double _atFraction(double fraction) {
    final bounded = fraction.clamp(0.0, 1.0);
    final divisions = widget.divisions;
    return widget.min +
        _range *
            (divisions == null
                ? bounded
                : (bounded * divisions).round() / divisions);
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
  }

  void _commit(double value) {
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
    final pointer = theme.density.mode == MuiInputMode.pointer;
    final radius = pointer || compact ? 7.0 : 10.0;
    final enabled = widget.onChanged != null;
    final shown = enabled ? _dragValue ?? widget.value : widget.value;
    final fraction = (shown - widget.min) / _range;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final position = rtl ? 1 - fraction : fraction;
    final color = enabled || compact
        ? theme.colors.primary
        : theme.colors.onSurface.withValues(
            alpha: theme.states.disabledOpacity,
          );
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : constraints.constrainWidth(144);
        final trackWidth = math.max(0.0, width - 2 * radius);
        final center = radius + trackWidth * position;
        final height = compact
            ? 2 * radius
            : pointer
            ? theme.density.controlMd
            : theme.density.hitTarget;
        final trackHeight = compact ? 3.0 : 4.0;
        double at(Offset offset) => _atFraction(
          trackWidth == 0
              ? 0
              : ((rtl ? width - offset.dx : offset.dx) - radius) / trackWidth,
        );
        final track = SizedBox(
          width: width,
          height: height,
          child: Stack(
            alignment: Alignment.centerLeft,
            clipBehavior: Clip.none,
            children: [
              for (final active in [false, true])
                PositionedDirectional(
                  start: radius,
                  width: trackWidth * (active ? fraction : 1),
                  child: Container(
                    height: trackHeight,
                    decoration: BoxDecoration(
                      color: active
                          ? color
                          : theme.colors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              if (enabled && (_hovered || _focused))
                Positioned(
                  left: center - radius - 4,
                  child: Container(
                    width: 2 * radius + 8,
                    height: 2 * radius + 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color.withValues(alpha: theme.states.hoverOpacity),
                      border: _focused
                          ? Border.all(
                              color: color,
                              width: theme.borders.focusRing,
                            )
                          : null,
                    ),
                  ),
                ),
              Positioned(
                left: center - radius,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                  ),
                  child: SizedBox.square(dimension: 2 * radius),
                ),
              ),
              if (enabled && _dragValue != null && widget.label != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: height - 2,
                  child: Align(
                    alignment: Alignment(position * 2 - 1, 0),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: theme.colors.inverseSurface,
                        borderRadius: MuiRadius.sm,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Text(
                          widget.label!,
                          style: theme.typography.labelLarge.withColor(
                            theme.colors.onInverseSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
        if (compact) {
          return IgnorePointer(child: ExcludeSemantics(child: track));
        }
        void update(Offset offset) {
          final value = at(offset);
          if (_dragValue == value) return;
          setState(() => _dragValue = value);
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
              onShowFocusHighlight: (value) => setState(() => _focused = value),
              onShowHoverHighlight: (value) => setState(() => _hovered = value),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTapUp: enabled
                    ? (details) {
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
