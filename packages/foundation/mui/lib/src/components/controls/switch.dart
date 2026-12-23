import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform, internal;
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/themes/colors.dart' show lerpPremultiplied;

enum _SwitchMetrics {
  touch(Size(46, 28), 22, 26),
  pointer(Size(34, 20), 14, 18);

  const _SwitchMetrics(this.track, this.thumb, this.pressedThumb);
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
  State<MSwitch> createState() => MSwitchState();
}

@internal
class MSwitchState extends State<MSwitch> with TickerProviderStateMixin {
  static const _fade = Duration(milliseconds: 150);
  late final _position = AnimationController.unbounded(
    vsync: this,
    value: widget.value ? 1 : 0,
  );
  late final _ink = AnimationController(vsync: this, value: _position.value);
  late final _press = AnimationController(vsync: this);
  late final _repaint = Listenable.merge([_position, _ink, _press]);
  double? _destination;
  double? _inkTarget;
  bool? _pending;
  int _requestGeneration = 0;
  FocusNode? _internalFocusNode;
  FocusNode get _focusNode =>
      widget.focusNode ?? (_internalFocusNode ??= FocusNode());
  bool _dragging = false, _pressed = false, _hovered = false;

  bool get _enabled => !widget.busy && widget.onChanged != null;
  bool get _focusable => widget.busy || widget.onChanged != null;
  bool get _preview => widget.busy && _pending != null;
  bool get _target => _preview ? _pending! : widget.value;
  _SwitchMetrics get _metrics =>
      context.theme.density.mode == MuiDensityMode.touch
      ? _SwitchMetrics.touch
      : _SwitchMetrics.pointer;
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

  void _setPressed(bool pressed) {
    if (pressed == _pressed) return;
    setState(() => _pressed = pressed);
    _press.animateTo(pressed ? 1 : 0, duration: context.motion(_fade));
  }

  void _sync({double? releaseVelocity}) {
    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled ||
        !_enabled) {
      _press.value = _pressed ? 1 : 0;
    }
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
    MHaptics.toggle(context, target);
    widget.onChanged!(target);
    binding.scheduleFrame();
  }

  void _finishDrag([double velocity = 0, bool canceled = false]) {
    final wasDragging = _dragging;
    _setPressed(false);
    _dragging = false;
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
    _internalFocusNode?.dispose();
    _position.dispose();
    _ink.dispose();
    _press.dispose();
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
        onEnter: (event) =>
            setState(() => _hovered = event.kind == PointerDeviceKind.mouse),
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
                    recognizer.onDown = (_) => _setPressed(true);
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
                    hoverColor: MColors.transparent,
                    pressedColor: MColors.transparent,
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

  Widget _track(BuildContext context, _SwitchMetrics metrics) {
    final theme = context.theme;
    final colors = theme.colors;
    final disabled = widget.onChanged == null && !widget.busy;
    final active = _enabled && (_hovered || _pressed);
    final off = active ? colors.fillHover : colors.fill;
    final on = active ? colors.accentHover : colors.accent;
    final edge = disabled ? colors.fill : colors.fillPressed;
    final thumbColor = disabled
        ? colors.fillSubtle
        : _target
        ? colors.switchThumb
        : colors.onMedia;
    final darkInk = theme.isDark ? colors.onInverse : colors.text;
    final spinnerColor = !_target
        ? darkInk
        : thumbColor.computeLuminance() < 0.5
        ? colors.accent
        : theme.isDark
        ? darkInk
        : colors.accentText;
    return _SwitchTrack(
      metrics: metrics,
      rtl: Directionality.of(context) == TextDirection.rtl,
      repaint: _repaint,
      position: _position,
      ink: _ink,
      press: _press,
      off: off,
      on: disabled ? off : on,
      edge: edge,
      borderWidth: theme.borders.thin,
      thumb: thumbColor,
      shadow: disabled ? null : colors.shadow.withValues(alpha: .18),
      child: widget.busy
          ? MSpinner(size: MSpinner.xs, color: spinnerColor, semanticLabel: '')
          : null,
    );
  }
}

class _SwitchTrack extends SingleChildRenderObjectWidget {
  const _SwitchTrack({
    required this.metrics,
    required this.rtl,
    required this.repaint,
    required this.position,
    required this.ink,
    required this.press,
    required this.off,
    required this.on,
    required this.edge,
    required this.borderWidth,
    required this.thumb,
    required this.shadow,
    super.child,
  });

  final _SwitchMetrics metrics;
  final bool rtl;
  final Listenable repaint;
  final Animation<double> position, ink, press;
  final Color off, on, edge, thumb;
  final double borderWidth;
  final Color? shadow;

  @override
  _RenderSwitchTrack createRenderObject(BuildContext context) =>
      _RenderSwitchTrack(this);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSwitchTrack renderObject,
  ) => renderObject.update(this);
}

class _RenderSwitchTrack extends RenderShiftedBox {
  _RenderSwitchTrack(this._config) : super(null);

  _SwitchTrack _config;
  final _fill = Paint();
  final _border = Paint()..style = PaintingStyle.stroke;
  final _shadow = Paint()
    ..maskFilter = MaskFilter.blur(
      BlurStyle.normal,
      Shadow.convertRadiusToSigma(2),
    );

  void update(_SwitchTrack next) {
    if (attached && _config.repaint != next.repaint) {
      _config.repaint.removeListener(markNeedsPaint);
      next.repaint.addListener(markNeedsPaint);
    }
    if (_config.metrics != next.metrics) markNeedsLayout();
    _config = next;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _config.repaint.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _config.repaint.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  double computeMinIntrinsicWidth(double height) => _config.metrics.track.width;
  @override
  double computeMaxIntrinsicWidth(double height) => _config.metrics.track.width;
  @override
  double computeMinIntrinsicHeight(double width) =>
      _config.metrics.track.height;
  @override
  double computeMaxIntrinsicHeight(double width) =>
      _config.metrics.track.height;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_config.metrics.track);

  @override
  void performLayout() {
    size = computeDryLayout(constraints);
    child?.layout(
      BoxConstraints.loose(Size.square(_config.metrics.thumb)),
      parentUsesSize: true,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final track = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    final rect = track.shift(offset);
    final config = _config;
    context.canvas.drawRRect(
      rect,
      _fill..color = lerpPremultiplied(config.off, config.on, config.ink.value),
    );
    context.canvas.drawRRect(
      rect.deflate(config.borderWidth / 2),
      _border
        ..color = config.edge
        ..strokeWidth = config.borderWidth,
    );
    final progress = config.position.value;
    if (progress < 0 || progress > 1) {
      context.pushClipRRect(
        needsCompositing,
        offset,
        track.outerRect,
        track,
        _paintThumb,
      );
    } else {
      _paintThumb(context, offset);
    }
  }

  void _paintThumb(PaintingContext context, Offset offset) {
    final config = _config;
    final metrics = config.metrics;
    final width =
        metrics.thumb +
        (metrics.pressedThumb - metrics.thumb) * config.press.value;
    final inset = (size.height - metrics.thumb) / 2;
    final overshoot = math.max(0.0, inset / metrics.travel);
    final progress = config.position.value.clamp(-overshoot, 1 + overshoot);
    final t = config.rtl ? 1 - progress : progress;
    final left = inset + (size.width - 2 * inset - width) * t;
    final rect = Rect.fromLTWH(left, inset, width, metrics.thumb);
    final thumb = RRect.fromRectAndRadius(
      rect.shift(offset),
      Radius.circular(metrics.thumb / 2),
    );
    if (config.shadow case final color?) {
      context.canvas.drawRRect(
        thumb.shift(const Offset(0, 1)),
        _shadow..color = color,
      );
    }
    context.canvas.drawRRect(thumb, _fill..color = config.thumb);
    if (child case final spinner?) {
      (spinner.parentData! as BoxParentData).offset =
          rect.center - spinner.size.center(Offset.zero);
      super.paint(context, offset);
    }
  }
}
