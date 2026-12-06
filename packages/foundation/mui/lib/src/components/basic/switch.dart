import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:mui/mui.dart';

enum MSwitchMetrics {
  touch(Size(52, 32), 24, 30),
  pointer(Size(34, 20), 14, 18);

  const MSwitchMetrics(this.track, this.thumb, this.pressedThumb);
  final Size track;
  final double thumb, pressedThumb;
  double get travel => track.width - track.height;
}

class MSwitch extends StatefulWidget {
  const MSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.busy = false,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
  });

  final bool value, busy, autofocus;
  final ValueChanged<bool>? onChanged;
  final FocusNode? focusNode;
  final String? semanticLabel;

  @override
  MSwitchState createState() => MSwitchState();
}

class MSwitchState extends State<MSwitch> with TickerProviderStateMixin {
  static const _fade = Duration(milliseconds: 150);
  late final _position = AnimationController.unbounded(
    vsync: this,
    value: widget.value ? 1 : 0,
  );
  late final _ink = AnimationController(vsync: this, value: _position.value);
  double? _destination;
  double? _inkTarget;
  bool? _pending;
  int _requestGeneration = 0;
  late final _internalFocusNode = FocusNode();
  FocusNode get _focusNode => widget.focusNode ?? _internalFocusNode;
  bool _dragging = false, _pressed = false, _hovered = false;

  bool get _enabled => !widget.busy && widget.onChanged != null;
  bool get _focusable => widget.busy || widget.onChanged != null;
  bool get _preview => widget.busy && _pending != null;
  bool get _target => _preview ? _pending! : widget.value;
  MSwitchMetrics get _metrics =>
      context.theme.density.mode == MuiInputMode.touch
      ? MSwitchMetrics.touch
      : MSwitchMetrics.pointer;
  double get _direction =>
      Directionality.of(context) == TextDirection.ltr ? 1 : -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(MSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    _requestGeneration++;
    if (!widget.busy) _pending = null;
    if (!_enabled) {
      _pressed = false;
      _dragging = false;
    }
    _sync();
  }

  void _sync({double? releaseVelocity}) {
    if (_dragging) return;
    final end = _target ? 1.0 : 0.0;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final ticking = TickerMode.valuesOf(context).enabled;
    if (reduced || !ticking) {
      _position.value = end;
    } else if (_destination != end) {
      final velocity = releaseVelocity ?? _position.velocity;
      if (_position.value != end || velocity != 0) {
        _position.animateWith(
          SpringSimulation(
            context.theme.motion.springSnappy,
            _position.value,
            end,
            velocity,
            snapToEnd: true,
          ),
        );
      } else {
        _position.stop();
      }
    }
    _destination = end;
    final fill = _preview ? 0.4 : end;
    if (!ticking) {
      _ink.value = fill;
    } else if (_inkTarget != fill) {
      _ink.animateTo(fill, duration: _fade, curve: Curves.easeOut);
    }
    _inkTarget = fill;
  }

  void requestToggle() => _request(!widget.value);

  void _request(bool target) {
    if (!_enabled || target == widget.value) return;
    _pending = target;
    final generation = ++_requestGeneration;
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      if (!mounted || generation != _requestGeneration) return;
      binding.addPostFrameCallback((_) {
        if (mounted && generation == _requestGeneration) _pending = null;
      });
      binding.scheduleFrame();
    });
    widget.onChanged!(target);
    binding.scheduleFrame();
  }

  void _finishDrag([double velocity = 0, bool canceled = false]) {
    final wasDragging = _dragging;
    setState(() {
      _pressed = false;
      _dragging = false;
    });
    if (!wasDragging) return;
    if (!canceled) {
      final target = velocity.abs() > 300
          ? velocity > 0
          : _position.value >= .5;
      _request(target);
    }
    _sync(releaseVelocity: velocity / _metrics.travel);
  }

  @override
  void dispose() {
    _internalFocusNode.dispose();
    _position.dispose();
    _ink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final metrics = _metrics;
    final hit = context.theme.density.hitTarget;
    return ListenableBuilder(
      listenable: _focusNode,
      builder: (_, child) => Semantics(
        container: true,
        excludeSemantics: true,
        label: widget.semanticLabel,
        enabled: _enabled,
        focusable: _enabled,
        focused: _enabled ? _focusNode.hasPrimaryFocus : null,
        onFocus: _enabled && defaultTargetPlatform != TargetPlatform.iOS
            ? _focusNode.requestFocus
            : null,
        toggled: widget.value,
        onTap: _enabled ? requestToggle : null,
        child: child,
      ),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            if (_enabled) ...{
              TapGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                    TapGestureRecognizer.new,
                    (recognizer) => recognizer.onTap = requestToggle,
                  ),
              HorizontalDragGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    HorizontalDragGestureRecognizer
                  >(HorizontalDragGestureRecognizer.new, (recognizer) {
                    recognizer.gestureSettings =
                        MediaQuery.maybeGestureSettingsOf(context);
                    recognizer.dragStartBehavior = DragStartBehavior.down;
                    recognizer.minFlingDistance = 0;
                    recognizer.onDown = (_) => setState(() => _pressed = true);
                    recognizer.onStart = (_) {
                      _dragging = true;
                      _destination = null;
                      _inkTarget = null;
                      _position.stop();
                    };
                    recognizer.onUpdate = (details) {
                      if (!_dragging) return;
                      final delta =
                          details.primaryDelta! * _direction / metrics.travel;
                      _position.value = (_position.value + delta).clamp(0, 1);
                      _ink.value = _position.value;
                    };
                    recognizer.onEnd = (details) =>
                        _finishDrag(details.primaryVelocity! * _direction);
                    recognizer.onCancel = () => _finishDrag(0, true);
                  }),
            },
          },
          child: SizedBox(
            width: math.max(hit, metrics.track.width),
            height: math.max(hit, metrics.track.height),
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.fromSize(
                  size: metrics.track,
                  child: MInkWell(
                    semanticButton: false,
                    onTap: _focusable ? requestToggle : null,
                    enabled: _focusable,
                    focusNode: _focusNode,
                    autofocus: widget.autofocus,
                    shape: const StadiumBorder(),
                    child: const SizedBox.expand(),
                  ),
                ),
                IgnorePointer(child: _track(context, metrics)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _track(BuildContext context, MSwitchMetrics metrics) {
    final theme = context.theme;
    final colors = theme.colors;
    final disabled = widget.onChanged == null && !widget.busy;
    final hover = _enabled && _hovered;
    final off = disabled
        ? colors.onSurface.withValues(
            alpha: theme.states.disabledContainerOpacity,
          )
        : hover
        ? Color.alphaBlend(
            colors.onSurface.withValues(alpha: theme.states.hoverOpacity),
            colors.surfaceContainerHighest,
          )
        : colors.surfaceContainerHighest;
    final on = hover ? theme.dim.primary : colors.primary;
    final thumbColor = disabled
        ? colors.onSurface.withValues(alpha: theme.states.disabledOpacity)
        : _target
        ? colors.onPrimary
        : theme.isDark
        ? colors.onSurfaceVariant
        : colors.surfaceBright;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final size = metrics.track;
    final inset = (size.height - metrics.thumb) / 2;
    final diameter = 2 * size.width;
    final radius = BorderRadius.circular(size.height / 2);
    final thumb = AnimatedContainer(
      duration: reduced ? Duration.zero : _fade,
      width: _pressed ? metrics.pressedThumb : metrics.thumb,
      height: metrics.thumb,
      child: AnimatedContainer(
        duration: _fade,
        decoration: BoxDecoration(
          color: thumbColor,
          borderRadius: radius,
          boxShadow: disabled
              ? null
              : [
                  BoxShadow(
                    color: colors.shadow.withValues(alpha: .18),
                    offset: const Offset(0, 1),
                    blurRadius: 2,
                  ),
                ],
        ),
        child: widget.busy
            ? Center(
                child: MSpinner(
                  size: MSpinner.xs,
                  color: _target ? colors.primary : colors.onSurface,
                  semanticLabel: '',
                ),
              )
            : null,
      ),
    );
    return SizedBox.fromSize(
      size: size,
      child: ClipRRect(
        borderRadius: radius,
        child: AnimatedBuilder(
          animation: Listenable.merge([_position, _ink]),
          child: thumb,
          builder: (context, child) {
            final overshoot = inset / metrics.travel;
            final progress = _position.value.clamp(-overshoot, 1 + overshoot);
            final center = size.height / 2 + metrics.travel * progress;
            return ColoredBox(
              color: reduced && !disabled
                  ? Color.lerp(off, on, _ink.value)!
                  : off,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (!reduced && !disabled)
                    PositionedDirectional(
                      start: center - diameter / 2,
                      top: (size.height - diameter) / 2,
                      child: Transform.scale(
                        scale: _ink.value,
                        child: SizedBox.square(
                          dimension: diameter,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: on,
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned.fill(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: inset),
                      child: Align(
                        alignment: AlignmentDirectional(2 * progress - 1, 0),
                        child: child,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
