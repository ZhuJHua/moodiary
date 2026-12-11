import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

const Duration _kMinPressed = Duration(milliseconds: 100);

const Duration _kReleaseFade = Duration(milliseconds: 150);

abstract class _MInkWellPressedHost {
  void onDescendantPressedChanged(bool pressed);
}

class _MInkWellScope extends InheritedWidget {
  const _MInkWellScope({required this.host, required super.child});

  final _MInkWellPressedHost host;

  static _MInkWellPressedHost? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_MInkWellScope>()?.host;

  @override
  bool updateShouldNotify(_MInkWellScope oldWidget) =>
      !identical(host, oldWidget.host);
}

enum MFocusIndicator { ring, inset, none }

class _ControlClickRecognizer extends TapGestureRecognizer {
  _ControlClickRecognizer()
    : super(
        supportedDevices: {PointerDeviceKind.mouse},
        allowedButtonsFilter: (buttons) =>
            buttons == kPrimaryMouseButton &&
            HardwareKeyboard.instance.isControlPressed,
      );

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolvePointer(event.pointer, GestureDisposition.accepted);
  }
}

/// Whether clicking an [MInkWell] below moves keyboard focus to it.
class MPointerFocus extends InheritedWidget {
  const MPointerFocus({super.key, required this.enabled, required super.child});

  final bool enabled;

  static bool enabledOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<MPointerFocus>()?.enabled ?? true;

  @override
  bool updateShouldNotify(MPointerFocus oldWidget) =>
      enabled != oldWidget.enabled;
}

class MInkWell extends StatefulWidget {
  final Widget child;

  final GestureTapCallback? onTap;
  final ValueChanged<Offset>? onSecondaryTapAt;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool canRequestFocus;
  final MFocusIndicator focusIndicator;
  final GestureLongPressCallback? onLongPress;
  final GestureLongPressStartCallback? onLongPressStart;
  final GestureLongPressUpCallback? onLongPressUp;

  final HitTestBehavior? behavior;

  final BorderRadiusGeometry? borderRadius;
  final ShapeBorder? shape;

  final bool enabled;
  final bool semanticButton;

  /// Replacement fills painted behind the child. A surface with its own fill
  /// supplies all three, including a transparent resting fill for a ghost.
  final Color? backgroundColor, hoverColor, pressedColor;

  /// An explicit overlay painted above the child, for example over media.
  final Color? overlayColor;

  final bool _fade;

  const MInkWell({
    super.key,
    required this.child,
    this.onTap,
    this.onSecondaryTapAt,
    this.focusNode,
    this.autofocus = false,
    this.canRequestFocus = true,
    this.focusIndicator = MFocusIndicator.ring,
    this.onLongPress,
    this.onLongPressStart,
    this.onLongPressUp,
    this.behavior,
    this.borderRadius,
    this.shape,
    this.enabled = true,
    this.semanticButton = true,
    this.backgroundColor,
    this.hoverColor,
    this.pressedColor,
    this.overlayColor,
  }) : assert(
         overlayColor == null ||
             (backgroundColor == null &&
                 hoverColor == null &&
                 pressedColor == null),
       ),
       _fade = false,
       assert(
         borderRadius == null || shape == null,
         'Specify at most one of borderRadius or shape.',
       );

  const MInkWell.fade({
    super.key,
    required this.child,
    this.onTap,
    this.enabled = true,
    this.semanticButton = true,
  }) : _fade = true,
       onSecondaryTapAt = null,
       focusNode = null,
       autofocus = false,
       canRequestFocus = true,
       focusIndicator = MFocusIndicator.ring,
       onLongPress = null,
       onLongPressStart = null,
       onLongPressUp = null,
       behavior = null,
       borderRadius = null,
       shape = null,
       backgroundColor = null,
       hoverColor = null,
       pressedColor = null,
       overlayColor = null;

  @override
  State<MInkWell> createState() => _MInkWellState();
}

class _MInkWellState extends State<MInkWell>
    with TickerProviderStateMixin
    implements _MInkWellPressedHost {
  bool _selfPressed = false;
  bool _hovered = false;
  bool _touchFeedback = false;
  bool _reduceMotion = false;
  int _pressedDescendants = 0;

  Timer? _minPressedTimer;
  bool _releasePending = false;
  bool _voided = false;

  late final AnimationController _feedback = AnimationController(vsync: this);
  AnimationController? _hoverAnim;
  Listenable? _combinedFeedback;

  _MInkWellPressedHost? _parent;

  bool get _isInteractive =>
      widget.onTap != null ||
      widget.onSecondaryTapAt != null ||
      widget.onLongPress != null ||
      widget.onLongPressStart != null ||
      widget.onLongPressUp != null;

  bool get _isPressedAnywhere => _selfPressed || _pressedDescendants > 0;

  bool get _focusable =>
      widget.enabled && widget.onTap != null && widget.canRequestFocus;

  bool get _shouldRenderPressed =>
      widget.enabled && _selfPressed && _pressedDescendants == 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    final next = _MInkWellScope.maybeOf(context);
    if (identical(next, _parent)) return;
    final reporting = _isPressedAnywhere;
    if (reporting) _parent?.onDescendantPressedChanged(false);
    _parent = next;
    if (reporting) _parent?.onDescendantPressedChanged(true);
  }

  @override
  void didUpdateWidget(covariant MInkWell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && _selfPressed) {
      _voided = true;
      _release();
    }
    _syncFeedback();
    _syncHover();
  }

  @override
  void dispose() {
    _minPressedTimer?.cancel();
    if (_isPressedAnywhere) _parent?.onDescendantPressedChanged(false);
    _feedback.dispose();
    _hoverAnim?.dispose();
    super.dispose();
  }

  @override
  void onDescendantPressedChanged(bool pressed) {
    if (!mounted) return;
    final was = _isPressedAnywhere;
    _pressedDescendants += pressed ? 1 : -1;
    assert(
      _pressedDescendants >= 0,
      'MInkWell pressed descendant count underflowed',
    );
    if (_shouldRenderPressed) {
      scheduleMicrotask(() {
        if (mounted) _syncFeedback();
      });
    } else {
      _syncFeedback();
    }
    if (was != _isPressedAnywhere) {
      _parent?.onDescendantPressedChanged(_isPressedAnywhere);
    }
  }

  void _setPressed(bool value) {
    if (!mounted || _selfPressed == value) return;
    final was = _isPressedAnywhere;
    setState(() => _selfPressed = value);
    _syncFeedback();
    if (was != _isPressedAnywhere) {
      _parent?.onDescendantPressedChanged(_isPressedAnywhere);
    }
  }

  void _syncFeedback() {
    if (_shouldRenderPressed) {
      _feedback.value = 1;
    } else if (_reduceMotion ||
        _selfPressed ||
        _pressedDescendants > 0 ||
        !widget.enabled) {
      _feedback.value = 0;
    } else if (_feedback.value > 0 && !_feedback.isAnimating) {
      unawaited(
        _feedback.animateTo(0, duration: _kReleaseFade, curve: Curves.easeOut),
      );
    }
  }

  void _syncHover() {
    final active = widget.enabled && _isInteractive;
    final target = active && _hovered && !_touchFeedback;
    if (_reduceMotion) {
      _hoverAnim?.value = target ? 1 : 0;
      return;
    }
    if (target) {
      final anim = _hoverAnim ??= AnimationController(
        vsync: this,
        duration: _kReleaseFade,
      );
      _combinedFeedback ??= Listenable.merge([_feedback, anim]);
      unawaited(anim.forward());
    } else if (_hoverAnim case final anim?) {
      if (active && !_touchFeedback) {
        unawaited(anim.reverse());
      } else {
        anim.value = 0;
      }
    }
  }

  bool get _armed => widget.enabled && !_voided;

  void _startHold() {
    _minPressedTimer?.cancel();
    _minPressedTimer = Timer(_kMinPressed, () {
      if (_releasePending) _setPressed(false);
      _releasePending = false;
    });
  }

  void _scheduleRelease() {
    final held = _minPressedTimer?.isActive ?? false;
    if (!held && _armed && _feedback.value == 0) _startHold();
    if (_minPressedTimer?.isActive ?? false) {
      _releasePending = true;
    } else {
      _setPressed(false);
    }
  }

  void _press() {
    _voided = false;
    _releasePending = false;
    _startHold();
    _setPressed(true);
  }

  void _release() {
    _minPressedTimer?.cancel();
    _releasePending = false;
    _setPressed(false);
  }

  void _onTap() {
    if (_armed) widget.onTap?.call();
    _scheduleRelease();
  }

  void _onLongPress() {
    if (_armed) widget.onLongPress?.call();
    _release();
  }

  void _onLongPressStart(LongPressStartDetails details) {
    if (_armed) widget.onLongPressStart?.call(details);
    _release();
  }

  Widget _buildSurface(BuildContext context) {
    final behavior = widget.behavior ?? HitTestBehavior.opaque;
    final active = widget.enabled && _isInteractive;
    final secondary = widget.onSecondaryTapAt;
    final macOS = context.theme.platform == TargetPlatform.macOS;
    final controlTap = secondary != null && macOS;
    final focused =
        _focusable &&
        Focus.of(context).hasPrimaryFocus &&
        MInputScope.focusVisibleOf(context);
    final theme = context.theme;
    final states = theme.states;
    final colors = theme.colors;
    final overlay = widget.overlayColor;
    final rest = widget.backgroundColor ?? MColors.transparent;
    final hover =
        widget.hoverColor ??
        (overlay == null
            ? colors.fill
            : overlay.withValues(
                alpha: overlay.a == 0 ? 0 : states.hoverOpacity,
              ));
    final pressed = widget._fade
        ? MColors.transparent
        : widget.pressedColor ?? overlay ?? colors.fillHover;
    final hasBackground =
        widget.backgroundColor != null ||
        widget.hoverColor != null ||
        widget.pressedColor != null;
    final feedback = Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _combinedFeedback ?? _feedback,
          builder: (_, _) {
            final hoverAmount =
                _hoverAnim?.value ??
                (active && _hovered && !_touchFeedback ? 1.0 : 0.0);
            final base = Color.lerp(rest, hover, hoverAmount)!;
            if (widget._fade && base.a == 0) return const SizedBox.shrink();
            return ColoredBox(
              color: Color.lerp(base, pressed, _feedback.value)!,
            );
          },
        ),
      ),
    );
    Widget result = Stack(
      fit: StackFit.passthrough,
      children: [
        if (hasBackground) feedback,
        KeyedSubtree(
          key: const ValueKey('ink-content'),
          child: widget._fade
              ? FadeTransition(
                  opacity: _feedback.drive(
                    Tween(begin: 1, end: states.pressedContentOpacity),
                  ),
                  child: widget.child,
                )
              : widget.child,
        ),
        if (!hasBackground) feedback,
      ],
    );

    final hasTap = widget.onTap != null;
    final hasLongPress =
        widget.onLongPress != null ||
        widget.onLongPressStart != null ||
        widget.onLongPressUp != null;
    if (macOS) {
      result = RawGestureDetector(
        excludeFromSemantics: true,
        behavior: controlTap ? behavior : HitTestBehavior.deferToChild,
        gestures: {
          if (controlTap)
            _ControlClickRecognizer:
                GestureRecognizerFactoryWithHandlers<_ControlClickRecognizer>(
                  _ControlClickRecognizer.new,
                  (recognizer) => recognizer.onTapUp = (details) {
                    if (widget.enabled) secondary(details.globalPosition);
                  },
                ),
        },
        child: result,
      );
    }
    result = IgnorePointer(
      ignoring: _isInteractive && !widget.enabled,
      child: GestureDetector(
        behavior: _isInteractive ? behavior : HitTestBehavior.deferToChild,
        onTapDown: hasTap ? (_) => _press() : null,
        onTapUp: hasTap
            ? (details) {
                if (_focusable &&
                    details.kind == PointerDeviceKind.mouse &&
                    MPointerFocus.enabledOf(context)) {
                  Focus.of(context).requestFocus();
                }
              }
            : null,
        onTap: hasTap ? _onTap : null,
        onTapCancel: hasTap ? _release : null,
        onSecondaryTapUp: secondary == null
            ? null
            : (details) {
                if (widget.enabled) secondary(details.globalPosition);
              },
        onLongPressDown: hasLongPress && !hasTap ? (_) => _press() : null,
        onLongPress: widget.onLongPress != null ? _onLongPress : null,
        onLongPressStart: hasLongPress ? _onLongPressStart : null,
        onLongPressUp: widget.onLongPressUp == null
            ? null
            : () {
                if (_armed) widget.onLongPressUp!();
              },
        onLongPressCancel: hasLongPress && !hasTap ? _release : null,
        child: result,
      ),
    );

    final button = hasTap && widget.semanticButton;
    final node = Focus.of(context);
    final focusSemantics = button && _focusable;
    result = Semantics(
      button: button ? true : null,
      enabled: button ? widget.enabled : null,
      focusable: focusSemantics ? true : null,
      focused: focusSemantics ? node.hasPrimaryFocus : null,
      onFocus: focusSemantics && defaultTargetPlatform != TargetPlatform.iOS
          ? node.requestFocus
          : null,
      child: result,
    );

    final borderRadius = widget.borderRadius;
    final shape = widget.shape;
    if (borderRadius != null) {
      result = ClipRRect(borderRadius: borderRadius, child: result);
    } else if (shape != null) {
      result = ClipPath(
        clipper: ShapeBorderClipper(
          shape: shape,
          textDirection: Directionality.maybeOf(context),
        ),
        child: result,
      );
    }

    final inset = widget.focusIndicator == MFocusIndicator.inset;
    final ringWidth = theme.borders.focusRing;
    _RingPainter ring(double gap) => _RingPainter(
      color: theme.colors.focus,
      width: ringWidth,
      gap: gap,
      radius:
          borderRadius?.resolve(Directionality.of(context)) ??
          BorderRadius.zero,
      shape: shape,
      direction: Directionality.of(context),
    );
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.passthrough,
      children: [
        result,
        if (focused && inset)
          Positioned.fill(
            child: IgnorePointer(child: CustomPaint(painter: ring(-ringWidth))),
          )
        else if (focused && widget.focusIndicator == MFocusIndicator.ring)
          _FocusRing(painter: ring(theme.borders.ringOffset)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final focusable = _focusable;
    return _MInkWellScope(
      host: this,
      child: MouseRegion(
        hitTestBehavior: _isInteractive
            ? HitTestBehavior.translucent
            : HitTestBehavior.deferToChild,
        cursor: !widget.enabled
            ? SystemMouseCursors.basic
            : _isInteractive
            ? SystemMouseCursors.click
            : MouseCursor.defer,
        onEnter: (event) => _hover(event.kind == PointerDeviceKind.mouse),
        onHover: (event) => _hover(event.kind == PointerDeviceKind.mouse),
        onExit: (_) => _hover(false),
        child: Listener(
          onPointerDown: (event) {
            if (event.kind != PointerDeviceKind.mouse && !_touchFeedback) {
              setState(() {
                _touchFeedback = true;
                _hovered = false;
              });
              _syncHover();
            }
          },
          child: Actions(
            actions: {
              if (focusable)
                ActivateIntent: CallbackAction<ActivateIntent>(
                  onInvoke: (_) => widget.onTap!(),
                ),
            },
            child: Focus(
              focusNode: widget.focusNode,
              onKeyEvent: (node, event) {
                if (node.hasPrimaryFocus &&
                    event is KeyRepeatEvent &&
                    (event.logicalKey == LogicalKeyboardKey.enter ||
                        event.logicalKey == LogicalKeyboardKey.numpadEnter ||
                        event.logicalKey == LogicalKeyboardKey.space) &&
                    SingleActivator(event.logicalKey)
                        .accepts(event, HardwareKeyboard.instance)) {
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              autofocus: focusable && widget.autofocus,
              canRequestFocus: focusable,
              includeSemantics: false,
              child: Builder(builder: _buildSurface),
            ),
          ),
        ),
      ),
    );
  }

  void _hover(bool value) {
    if (_hovered != value) {
      setState(() {
        _hovered = value;
        if (value) _touchFeedback = false;
      });
      _syncHover();
    }
  }
}

@internal
class ButtonSurface extends StatelessWidget {
  const ButtonSurface({
    super.key,
    required this.onTap,
    this.onLongPress,
    this.focusNode,
    required this.fill,
    this.hoverFill,
    this.pressedFill,
    this.overlayColor,
    this.fillWhenDisabled = true,
    this.shape,
    this.borderRadius,
    required this.child,
  });

  final VoidCallback? onTap, onLongPress;
  final FocusNode? focusNode;
  final Color fill;
  final Color? hoverFill, pressedFill, overlayColor;
  final bool fillWhenDisabled;
  final ShapeBorder? shape;
  final BorderRadius? borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final background = onTap == null && fillWhenDisabled
        ? context.theme.disabledFill
        : fill;
    final overlay = overlayColor != null;
    return MInkWell(
      semanticButton: false,
      enabled: onTap != null,
      onTap: onTap,
      onLongPress: onTap != null ? onLongPress : null,
      focusNode: focusNode,
      shape: shape,
      borderRadius: borderRadius,
      backgroundColor: overlay ? null : background,
      hoverColor: hoverFill,
      pressedColor: pressedFill,
      overlayColor: overlayColor,
      child: DecoratedBox(
        decoration: shape != null
            ? ShapeDecoration(shape: shape!, color: overlay ? background : null)
            : BoxDecoration(
                borderRadius: borderRadius,
                color: overlay ? background : null,
              ),
        child: child,
      ),
    );
  }
}

class _FocusRing extends StatefulWidget {
  const _FocusRing({required this.painter});
  final _RingPainter painter;

  @override
  State<_FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<_FocusRing> {
  final _controller = OverlayPortalController()..show();
  final _link = LayerLink();

  @override
  Widget build(BuildContext context) {
    final padding = widget.painter.gap + widget.painter.width;
    if (Overlay.maybeOf(context) == null) {
      return Positioned(
        left: -padding,
        right: -padding,
        top: -padding,
        bottom: -padding,
        child: IgnorePointer(child: CustomPaint(painter: widget.painter)),
      );
    }
    return Positioned.fill(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          final scrollable = Scrollable.maybeOf(context);
          Widget ring = CustomPaint(painter: widget.painter);
          if (scrollable != null) {
            ring = ClipRect(
              clipper: _ViewportClipper(context, padding, scrollable.position),
              child: ring,
            );
          }
          return OverlayPortal(
            controller: _controller,
            overlayChildBuilder: (_) => Positioned(
              left: 0,
              top: 0,
              width: size.width + 2 * padding,
              height: size.height + 2 * padding,
              child: IgnorePointer(
                child: CompositedTransformFollower(
                  link: _link,
                  offset: Offset(-padding, -padding),
                  showWhenUnlinked: false,
                  child: ring,
                ),
              ),
            ),
            child: CompositedTransformTarget(
              link: _link,
              child: const SizedBox.expand(),
            ),
          );
        },
      ),
    );
  }
}

class _ViewportClipper extends CustomClipper<Rect> {
  _ViewportClipper(this.target, this.padding, this.position)
    : super(reclip: position);

  final BuildContext target;
  final double padding;
  final ScrollPosition position;

  @override
  Rect getClip(Size size) {
    if (!target.mounted) return Rect.zero;
    final box = target.findRenderObject();
    if (box == null || !box.attached) return Rect.zero;
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport == null || !viewport.attached) return Offset.zero & size;
    final visible = MatrixUtils.transformRect(
      viewport.getTransformTo(box),
      viewport.paintBounds,
    ).shift(Offset(padding, padding)).intersect(Offset.zero & size);
    return visible.isFinite && !visible.isEmpty ? visible : Rect.zero;
  }

  @override
  bool shouldReclip(_ViewportClipper oldClipper) =>
      !identical(target, oldClipper.target) ||
      padding != oldClipper.padding ||
      !identical(position, oldClipper.position);
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.color,
    required this.width,
    required this.gap,
    required this.radius,
    required this.shape,
    required this.direction,
  });
  final Color color;
  final double width, gap;
  final BorderRadius radius;
  final ShapeBorder? shape;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(gap + width);
    final outset = gap + width / 2;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final border = shape;
    if (border == null) {
      canvas.drawRRect(radius.toRRect(rect).inflate(outset), paint);
    } else {
      canvas.drawPath(
        border.getOuterPath(rect.inflate(outset), textDirection: direction),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      color != oldDelegate.color ||
      width != oldDelegate.width ||
      gap != oldDelegate.gap ||
      radius != oldDelegate.radius ||
      shape != oldDelegate.shape ||
      direction != oldDelegate.direction;
}
