import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/themes/colors.dart' show lerpPremultiplied;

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
  final Clip clipBehavior;

  final bool enabled;
  final bool semanticButton;

  /// Fills painted behind the child; supply all three, even if transparent.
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
    this.clipBehavior = Clip.antiAlias,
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
       clipBehavior = Clip.antiAlias,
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
  final _pointers = <int>{};

  // Keep the repaint listener stable when either controller is first needed.
  final _feedback = _InkFeedback();
  final _contentKey = GlobalKey();
  final _surfaceKey = GlobalKey();
  late final _fade = ProxyAnimation(kAlwaysDismissedAnimation);

  _MInkWellPressedHost? _parent;

  bool get _hasTap => widget.onTap != null;

  bool get _hasLongPress =>
      widget.onLongPress != null ||
      widget.onLongPressStart != null ||
      widget.onLongPressUp != null;

  bool get _isInteractive =>
      _hasTap || widget.onSecondaryTapAt != null || _hasLongPress;

  bool get _isPressedAnywhere => _selfPressed || _pressedDescendants > 0;

  bool get _focusable =>
      widget.enabled && widget.onTap != null && widget.canRequestFocus;

  bool get _shouldRenderPressed =>
      widget.enabled && _selfPressed && _pressedDescendants == 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _syncFeedback();
      _syncHover();
    }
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
    if ((!widget.enabled || (!_hasTap && !_hasLongPress)) && _selfPressed) {
      _voided = true;
      _release();
    } else if (widget.enabled && _pointers.isEmpty) {
      _voided = false;
    }
    _syncFeedback();
    _syncHover();
  }

  void _endPointer(PointerEvent event) {
    _pointers.remove(event.pointer);
    if (_pointers.isEmpty && _voided) {
      scheduleMicrotask(() {
        if (mounted && _pointers.isEmpty) _voided = false;
      });
    }
  }

  @override
  void dispose() {
    _minPressedTimer?.cancel();
    if (_isPressedAnywhere) _parent?.onDescendantPressedChanged(false);
    _feedback.dispose();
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
    _selfPressed = value;
    _syncFeedback();
    if (was != _isPressedAnywhere) {
      _parent?.onDescendantPressedChanged(_isPressedAnywhere);
    }
  }

  void _syncFeedback() {
    if (_shouldRenderPressed) {
      final press = _feedback.press ??= AnimationController(vsync: this)
        ..addListener(_feedback.repaint);
      if (widget._fade) _fade.parent = press;
      if (press.value != 1 || press.isAnimating) press.value = 1;
    } else if (_feedback.press case final press?) {
      if (_reduceMotion ||
          _selfPressed ||
          _pressedDescendants > 0 ||
          !widget.enabled) {
        if (press.value != 0 || press.isAnimating) press.value = 0;
      } else if (press.value > 0 && !press.isAnimating) {
        unawaited(
          press.animateTo(0, duration: _kReleaseFade, curve: Curves.easeOut),
        );
      }
    }
  }

  void _syncHover() {
    final active = widget.enabled && _isInteractive && !_touchFeedback;
    final target = active && _hovered;
    if (!target && _feedback.hover == null) return;
    final anim = _feedback.hover ??= AnimationController(
      vsync: this,
      duration: _kReleaseFade,
    )..addListener(_feedback.repaint);
    if (_reduceMotion || !active) {
      final value = target ? 1.0 : 0.0;
      if (anim.value != value || anim.isAnimating) anim.value = value;
    } else if (target &&
        anim.status != AnimationStatus.forward &&
        !anim.isCompleted) {
      unawaited(anim.forward());
    } else if (!target &&
        anim.status != AnimationStatus.reverse &&
        !anim.isDismissed) {
      unawaited(anim.reverse());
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
    if (!held && _armed && (_feedback.press?.value ?? 0) == 0) _startHold();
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
    final secondary = widget.onSecondaryTapAt;
    final controlTap =
        secondary != null && context.theme.platform == TargetPlatform.macOS;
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
    final direction = Directionality.of(context);
    final unclipped = widget.clipBehavior == Clip.none;
    final feedback = _InkPainter(
      _feedback,
      rest,
      hover,
      pressed,
      unclipped ? widget.borderRadius?.resolve(direction) : null,
      unclipped && widget.borderRadius == null ? widget.shape : null,
      direction,
    );
    // Keep the content intact when the keyboard ring or control-click wrapper changes.
    Widget result = CustomPaint(
      key: _contentKey,
      painter: hasBackground ? feedback : null,
      foregroundPainter: hasBackground ? null : feedback,
      child: widget._fade
          ? FadeTransition(
              opacity: _fade.drive(
                Tween(begin: 1, end: states.pressedContentOpacity),
              ),
              child: widget.child,
            )
          : widget.child,
    );

    final hasTap = _hasTap;
    final hasLongPress = _hasLongPress;
    if (controlTap) {
      result = RawGestureDetector(
        excludeFromSemantics: true,
        behavior: behavior,
        gestures: {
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
    final focusSemantics = _focusable && node.canRequestFocus;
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
      result = MClip(
        borderRadius: borderRadius,
        clipBehavior: widget.clipBehavior,
        child: result,
      );
    } else if (shape is RoundedSuperellipseBorder) {
      result = MClip(
        borderRadius: shape.borderRadius,
        clipBehavior: widget.clipBehavior,
        child: result,
      );
    } else if (shape != null) {
      result = ClipPath(
        clipBehavior: widget.clipBehavior,
        clipper: ShapeBorderClipper(
          shape: shape,
          textDirection: Directionality.maybeOf(context),
        ),
        child: result,
      );
    }

    // Keep GestureDetector and its active recognizers alive across focus-ring Stack toggles.
    result = KeyedSubtree(key: _surfaceKey, child: result);

    if (!focused || widget.focusIndicator == MFocusIndicator.none) {
      return result;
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
        if (inset)
          Positioned.fill(
            child: IgnorePointer(child: CustomPaint(painter: ring(-ringWidth))),
          )
        else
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
            _pointers.add(event.pointer);
            if (event.kind != PointerDeviceKind.mouse && !_touchFeedback) {
              _touchFeedback = true;
              _hovered = false;
              _syncHover();
            }
          },
          onPointerUp: _endPointer,
          onPointerCancel: _endPointer,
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
                        event.logicalKey == LogicalKeyboardKey.space ||
                        event.logicalKey == LogicalKeyboardKey.select ||
                        event.logicalKey == LogicalKeyboardKey.gameButtonA) &&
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
      _hovered = value;
      if (value) _touchFeedback = false;
      _syncHover();
    }
  }
}

class _InkFeedback extends ChangeNotifier {
  AnimationController? press, hover;

  void repaint() => notifyListeners();

  @override
  void dispose() {
    press?.dispose();
    hover?.dispose();
    super.dispose();
  }
}

class _InkPainter extends CustomPainter {
  _InkPainter(
    this.feedback,
    this.rest,
    this.hover,
    this.pressed,
    this.radius,
    this.shape,
    this.direction,
  ) : super(repaint: feedback);

  final _InkFeedback feedback;
  final Color rest, hover, pressed;
  final BorderRadius? radius;
  final ShapeBorder? shape;
  final TextDirection direction;
  late final _paint = Paint();

  @override
  bool hitTest(Offset position) => false;

  @override
  void paint(Canvas canvas, Size size) {
    final h = feedback.hover?.value ?? 0;
    final p = feedback.press?.value ?? 0;
    final base = h == 0 ? rest : lerpPremultiplied(rest, hover, h);
    final color = p == 0 ? base : lerpPremultiplied(base, pressed, p);
    if (color.a == 0) return;
    _paint.color = color;
    final rect = Offset.zero & size;
    if (radius case final corners?) {
      canvas.drawRSuperellipse(corners.toRSuperellipse(rect), _paint);
    } else if (shape case final RoundedSuperellipseBorder superellipse) {
      canvas.drawRSuperellipse(
        superellipse.borderRadius.resolve(direction).toRSuperellipse(rect),
        _paint,
      );
    } else if (shape case final border?) {
      canvas.drawPath(
        border.getOuterPath(rect, textDirection: direction),
        _paint,
      );
    } else {
      canvas.drawRect(rect, _paint);
    }
  }

  @override
  bool shouldRepaint(_InkPainter old) =>
      feedback != old.feedback ||
      rest != old.rest ||
      hover != old.hover ||
      pressed != old.pressed ||
      radius != old.radius ||
      shape != old.shape ||
      direction != old.direction;
}

typedef _FocusRingSnapshot = ({
  Size size,
  _RingPainter painter,
  ScrollPosition? scrollPosition,
});

class _FocusRing extends StatefulWidget {
  const _FocusRing({required this.painter});
  final _RingPainter painter;

  @override
  State<_FocusRing> createState() => _FocusRingState();
}

// Drawn in a purely visual OverlayEntry (not OverlayPortal) so focus rings
// never allocate SemanticsNodes or collide with enclosing MTooltip portals.
class _FocusRingState extends State<_FocusRing> {
  final _link = LayerLink();
  final _snapshot = ValueNotifier<_FocusRingSnapshot?>(null);
  OverlayState? _overlay;
  OverlayEntry? _entry;
  _FocusRingSnapshot? _pending;
  bool _syncScheduled = false;
  bool _active = true;

  bool _sameSnapshot(_FocusRingSnapshot? a, _FocusRingSnapshot? b) =>
      a != null &&
      b != null &&
      a.size == b.size &&
      identical(a.scrollPosition, b.scrollPosition) &&
      !a.painter.shouldRepaint(b.painter);

  void _removeEntry() {
    final entry = _entry;
    _entry = null;
    if (entry != null) {
      entry.remove();
      entry.dispose();
    }
  }

  void _scheduleSync() {
    if (_syncScheduled) return;
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (!mounted || !_active) return;
      final overlay = Overlay.maybeOf(context);
      if (!identical(overlay, _overlay)) {
        _removeEntry();
        _overlay = overlay;
      }
      if (overlay == null || !overlay.mounted) {
        _removeEntry();
        return;
      }
      final pending = _pending;
      if (pending == null) return;
      if (!_sameSnapshot(_snapshot.value, pending)) {
        _snapshot.value = pending;
      }
      if (_entry == null) {
        final entry = OverlayEntry(builder: _buildOverlay);
        _entry = entry;
        overlay.insert(entry);
      }
    });
  }

  @override
  void activate() {
    super.activate();
    _active = true;
    if (_pending != null) _scheduleSync();
  }

  @override
  void deactivate() {
    _active = false;
    _removeEntry();
    super.deactivate();
  }

  @override
  void dispose() {
    _active = false;
    _removeEntry();
    _snapshot.dispose();
    super.dispose();
  }

  RenderObject? get _targetRenderObject =>
      _active && mounted ? context.findRenderObject() : null;

  Widget _buildOverlay(BuildContext context) => ValueListenableBuilder(
    valueListenable: _snapshot,
    builder: (_, data, _) {
      if (data == null || !mounted || !_active) {
        return const SizedBox.shrink();
      }
      final padding = data.painter.gap + data.painter.width;
      Widget ring = CustomPaint(painter: data.painter);
      if (data.scrollPosition case final position?) {
        ring = ClipRect(
          clipper: _ViewportClipper(this, padding, position),
          child: ring,
        );
      }
      return Positioned(
        left: 0,
        top: 0,
        width: data.size.width + 2 * padding,
        height: data.size.height + 2 * padding,
        child: ExcludeSemantics(
          child: IgnorePointer(
            child: CompositedTransformFollower(
              link: _link,
              offset: Offset(-padding, -padding),
              showWhenUnlinked: false,
              child: ring,
            ),
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final padding = widget.painter.gap + widget.painter.width;
    final overlay = Overlay.maybeOf(context);
    if (!identical(overlay, _overlay)) {
      _removeEntry();
      _overlay = overlay;
    }
    if (overlay == null) {
      _pending = null;
      return Positioned(
        left: -padding,
        right: -padding,
        top: -padding,
        bottom: -padding,
        child: ExcludeSemantics(
          child: IgnorePointer(child: CustomPaint(painter: widget.painter)),
        ),
      );
    }
    final scrollPosition = Scrollable.maybeOf(context)?.position;
    return Positioned.fill(
      child: LayoutBuilder(
        builder: (_, constraints) {
          final next = (
            size: constraints.biggest,
            painter: widget.painter,
            scrollPosition: scrollPosition,
          );
          if (_entry == null || !_sameSnapshot(_pending, next)) {
            _pending = next;
            _scheduleSync();
          }
          return CompositedTransformTarget(
            link: _link,
            child: const SizedBox.expand(),
          );
        },
      ),
    );
  }
}

class _ViewportClipper extends CustomClipper<Rect> {
  _ViewportClipper(this.target, this.padding, this.position)
    : super(reclip: position);

  final _FocusRingState target;
  final double padding;
  final ScrollPosition position;

  @override
  Rect getClip(Size size) {
    final box = target._targetRenderObject;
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
    final target = rect.inflate(outset);
    if (border == null) {
      final adjusted = MuiShape.adjustRadius(radius, outset);
      canvas.drawRSuperellipse(adjusted.toRSuperellipse(target), paint);
    } else if (border is RoundedSuperellipseBorder) {
      final resolved = border.borderRadius.resolve(direction);
      final adjusted = MuiShape.adjustRadius(resolved, outset);
      canvas.drawRSuperellipse(adjusted.toRSuperellipse(target), paint);
    } else if (border is RoundedRectangleBorder) {
      final resolved = border.borderRadius.resolve(direction);
      final adjusted = MuiShape.adjustRadius(resolved, outset);
      canvas.drawRRect(adjusted.toRRect(target), paint);
    } else {
      canvas.drawPath(
        border.getOuterPath(target, textDirection: direction),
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
