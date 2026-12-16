import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/physics.dart' show SpringDescription, SpringSimulation;
import 'package:flutter/rendering.dart';
import 'package:mui/mui.dart';

const double _kMenuScreenPadding = 12;
const double _kMenuAnchorGap = 6;

// Real spring physics tuned per density: touch menus bloom out of the anchor
// with a restrained organic settle (~1.5% overshoot), while pointer menus stay
// crisp and immediate.
final SpringDescription _kTouchMenuSpring = SpringDescription.withDampingRatio(
  mass: 1,
  stiffness: 560,
  ratio: 0.77,
);
final SpringDescription _kPointerMenuSpring =
    SpringDescription.withDampingRatio(mass: 1, stiffness: 900, ratio: 0.92);
final SpringDescription _kPopoverSpring = SpringDescription.withDampingRatio(
  mass: 1,
  stiffness: 760,
  ratio: 0.90,
);
const Tolerance _kSpringTolerance = Tolerance(distance: 1e-3, velocity: 1e-2);

/// The widget bounds or global rectangle used to position a popover or sheet.
sealed class MOverlayAnchor {
  const MOverlayAnchor._();
  const factory MOverlayAnchor.widget(BuildContext context) = _WidgetAnchor;
  const factory MOverlayAnchor.rect(Rect globalRect) = _RectAnchor;

  Rect _relativeTo(RenderBox overlay);
}

final class _WidgetAnchor extends MOverlayAnchor {
  const _WidgetAnchor(this.context) : super._();
  final BuildContext context;

  @override
  Rect _relativeTo(RenderBox overlay) {
    final box = context.findRenderObject()! as RenderBox;
    return Rect.fromPoints(
      box.localToGlobal(Offset.zero, ancestor: overlay),
      box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
    );
  }
}

final class _RectAnchor extends MOverlayAnchor {
  const _RectAnchor(this.globalRect) : super._();
  final Rect globalRect;

  @override
  Rect _relativeTo(RenderBox overlay) => Rect.fromPoints(
    overlay.globalToLocal(globalRect.topLeft),
    overlay.globalToLocal(globalRect.bottomRight),
  );
}

class MPopover extends StatelessWidget {
  const MPopover({super.key, required this.child});
  final Widget child;

  static Future<T?> show<T>(
    BuildContext context, {
    required MOverlayAnchor anchor,
    required WidgetBuilder builder,
    bool barrierDismissible = true,
    bool rootNavigator = false,
    bool side = false,
    bool alignEnd = false,
    AnimationStyle? animationStyle,
  }) => showPopoverRoute<T>(
    context,
    anchor: anchor,
    side: side,
    alignEnd: alignEnd,
    barrierDismissible: barrierDismissible,
    rootNavigator: rootNavigator,
    animationStyle: animationStyle,
    builder: (context) => MPopover(child: Builder(builder: builder)),
  );

  @override
  Widget build(BuildContext context) {
    return MSurface.floating(child: child);
  }
}

@internal
Future<T?> showPopoverRoute<T>(
  BuildContext context, {
  required MOverlayAnchor anchor,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  VoidCallback? onBarrierTap,
  bool rootNavigator = false,
  bool side = false,
  bool alignEnd = false,
  bool touchMenuAnchor = false,
  bool springMenu = false,
  AnimationStyle? animationStyle,
}) {
  final navigator = Navigator.of(context, rootNavigator: rootNavigator);
  final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
  final anchorRect = anchor._relativeTo(overlay);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  final touchDensity = context.theme.density.mode == MuiDensityMode.touch;
  final style = MediaQuery.disableAnimationsOf(context)
      ? AnimationStyle.noAnimation
      : animationStyle;
  final Duration enterDuration;
  final Duration exitDuration;
  if (springMenu) {
    enterDuration = touchDensity
        ? const Duration(milliseconds: 320)
        : const Duration(milliseconds: 170);
    exitDuration = touchDensity
        ? const Duration(milliseconds: 160)
        : const Duration(milliseconds: 110);
  } else {
    enterDuration = const Duration(milliseconds: 200);
    exitDuration = const Duration(milliseconds: 130);
  }
  return navigator.push(
    _PopoverRoute<T>(
      anchorPoint: anchorRect.center,
      style: style,
      defaultDuration: enterDuration,
      defaultReverseDuration: exitDuration,
      barrierDismissible: barrierDismissible,
      onBarrierTap: onBarrierTap,
      barrierLabel: MuiLocalizations.of(
        context,
        allowFallback: true,
      ).modalBarrierDismissLabel,
      pageBuilder: (context, animation, _) => _PopoverHost(
        anchorRect: _subScreenAnchor(context, anchorRect),
        side: side,
        alignEnd: alignEnd,
        flipHorizontally: !touchMenuAnchor || alignEnd,
        springMenu: springMenu,
        touchDensity: touchDensity,
        animation: animation,
        style: style,
        child: themes.wrap(Builder(builder: builder)),
      ),
    ),
  );
}

// RawDialogRoute pads its page to the sub-screen nearest the anchor.
Rect _subScreenAnchor(BuildContext context, Rect anchor) {
  if (MediaQuery.displayFeaturesOf(context).isEmpty) return anchor;
  final media = MediaQuery.of(context);
  final screens = DisplayFeatureSubScreen.subScreensInBounds(
    Offset.zero & media.size,
    DisplayFeatureSubScreen.avoidBounds(media),
  );
  final point = anchor.center;
  double distance(Rect screen) {
    final nearest = Offset(
      point.dx.clamp(screen.left, screen.right),
      point.dy.clamp(screen.top, screen.bottom),
    );
    return (nearest - point).distanceSquared;
  }

  final closest = screens.reduce((a, b) => distance(a) <= distance(b) ? a : b);
  return anchor.shift(-closest.topLeft);
}

class _PopoverHost extends StatefulWidget {
  const _PopoverHost({
    required this.anchorRect,
    required this.side,
    required this.alignEnd,
    required this.flipHorizontally,
    required this.springMenu,
    required this.touchDensity,
    required this.animation,
    required this.style,
    required this.child,
  });

  final Rect anchorRect;
  final bool side;
  final bool alignEnd;
  final bool flipHorizontally;
  final bool springMenu;
  final bool touchDensity;
  final Animation<double> animation;
  final AnimationStyle? style;
  final Widget child;

  @override
  State<_PopoverHost> createState() => _PopoverHostState();
}

class _PopoverHostState extends State<_PopoverHost>
    with TickerProviderStateMixin {
  Size? _lastMediaSize;
  bool _dismissScheduled = false;
  late final AnimationController _scale;
  late final AnimationController _opacity;
  CurvedAnimation? _progress;

  bool get _useSpring => widget.style == null;

  double get _enterStartScale =>
      widget.springMenu ? (widget.touchDensity ? 0.48 : 0.92) : 0.92;

  double get _exitEndScale =>
      widget.springMenu ? (widget.touchDensity ? 0.56 : 0.94) : 0.94;

  SpringDescription get _spring => widget.springMenu
      ? (widget.touchDensity ? _kTouchMenuSpring : _kPointerMenuSpring)
      : _kPopoverSpring;

  Duration get _fadeInDuration => widget.springMenu && !widget.touchDensity
      ? const Duration(milliseconds: 90)
      : const Duration(milliseconds: 110);

  Duration get _exitDuration => widget.springMenu
      ? (widget.touchDensity
            ? const Duration(milliseconds: 155)
            : const Duration(milliseconds: 105))
      : const Duration(milliseconds: 120);

  @override
  void initState() {
    super.initState();
    _scale = AnimationController.unbounded(
      vsync: this,
      value: _useSpring ? _enterStartScale : 1.0,
    );
    _opacity = AnimationController(vsync: this, value: _useSpring ? 0.0 : 1.0);
    if (_useSpring) {
      _runEnter();
    }
    _bindRoute();
  }

  void _bindRoute() {
    _progress?.dispose();
    _progress = null;
    if (_useSpring) {
      widget.animation.addStatusListener(_onRouteStatus);
    } else {
      _progress = CurvedAnimation(
        parent: widget.animation,
        curve: widget.style?.curve ?? Curves.easeOutCubic,
        reverseCurve: widget.style?.reverseCurve ?? Curves.easeInCubic,
      );
    }
  }

  @override
  void didUpdateWidget(covariant _PopoverHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation ||
        oldWidget.style != widget.style) {
      oldWidget.animation.removeStatusListener(_onRouteStatus);
      _bindRoute();
    }
  }

  @override
  void dispose() {
    if (_useSpring) {
      widget.animation.removeStatusListener(_onRouteStatus);
    }
    _progress?.dispose();
    _scale.dispose();
    _opacity.dispose();
    super.dispose();
  }

  void _runEnter() {
    _scale
        .animateWith(
          SpringSimulation(
            _spring,
            _scale.value,
            1.0,
            0.0,
            tolerance: _kSpringTolerance,
          ),
        )
        .then((_) {
          if (mounted && widget.animation.status != AnimationStatus.reverse) {
            _scale.value = 1.0;
          }
        });
    _opacity.animateTo(1.0, duration: _fadeInDuration, curve: Curves.easeOut);
  }

  void _onRouteStatus(AnimationStatus status) {
    if (status == AnimationStatus.reverse) {
      _scale.animateTo(
        _exitEndScale,
        duration: _exitDuration,
        curve: Curves.easeInCubic,
      );
      _opacity.animateTo(
        0.0,
        duration: Duration(
          milliseconds: (_exitDuration.inMilliseconds * 0.85).round(),
        ),
        curve: Curves.easeIn,
      );
    } else if (status == AnimationStatus.forward) {
      _runEnter();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final mediaSize = MediaQuery.sizeOf(context);
    if (_lastMediaSize != null && _lastMediaSize != mediaSize) {
      _scheduleDismiss();
    }
    _lastMediaSize = mediaSize;
  }

  void _scheduleDismiss() {
    if (_dismissScheduled) return;
    _dismissScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final route = ModalRoute.of(context);
      if (route == null || !route.isActive) return;
      final navigator = Navigator.of(context);
      if (route.isCurrent) {
        navigator.pop();
      } else {
        navigator.removeRoute(route);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenPadding =
        MediaQuery.paddingOf(context) + MediaQuery.viewInsetsOf(context);
    final textDirection = Directionality.of(context);
    final progress = _progress;
    return _AnchoredPopoverLayout(
      anchorRect: widget.anchorRect,
      side: widget.side,
      alignEnd: widget.alignEnd,
      flipHorizontally: widget.flipHorizontally,
      screenPadding: screenPadding,
      textDirection: textDirection,
      scale: progress?.drive(Tween(begin: .9, end: 1.0)) ?? _scale,
      child: FadeTransition(
        opacity: progress?.drive(_ClampOpacity()) ?? _opacity,
        child: widget.child,
      ),
    );
  }
}

// A custom route curve may overshoot, which is only valid for scale.
class _ClampOpacity extends Animatable<double> {
  @override
  double transform(double t) => t.clamp(0.0, 1.0);
}

class _PopoverRoute<T> extends RawDialogRoute<T> {
  _PopoverRoute({
    required this.style,
    required Duration defaultDuration,
    required this.defaultReverseDuration,
    required this.onBarrierTap,
    required super.barrierDismissible,
    required super.barrierLabel,
    required super.pageBuilder,
    required super.anchorPoint,
  }) : super(
         transitionDuration: style?.duration ?? defaultDuration,
         barrierColor: MColors.transparent,
         requestFocus: true,
         traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
         transitionBuilder: (_, _, _, child) => child,
       );

  final AnimationStyle? style;
  final Duration defaultReverseDuration;
  final VoidCallback? onBarrierTap;

  @override
  Widget buildModalBarrier() => onBarrierTap == null
      ? super.buildModalBarrier()
      : ModalBarrier(
          dismissible: barrierDismissible,
          onDismiss: onBarrierTap,
          semanticsLabel: barrierLabel,
          barrierSemanticsDismissible: semanticsDismissible,
        );

  @override
  Duration get reverseTransitionDuration =>
      style?.reverseDuration ?? style?.duration ?? defaultReverseDuration;
}

class _AnchoredPopoverLayout extends SingleChildRenderObjectWidget {
  const _AnchoredPopoverLayout({
    required this.anchorRect,
    required this.side,
    required this.alignEnd,
    required this.flipHorizontally,
    required this.screenPadding,
    required this.textDirection,
    required this.scale,
    required super.child,
  });

  final Rect anchorRect;
  final bool side;
  final bool alignEnd;
  final bool flipHorizontally;
  final EdgeInsets screenPadding;
  final TextDirection textDirection;
  final Animation<double> scale;

  @override
  _RenderAnchoredPopoverLayout createRenderObject(BuildContext context) =>
      _RenderAnchoredPopoverLayout(
        anchorRect: anchorRect,
        side: side,
        alignEnd: alignEnd,
        flipHorizontally: flipHorizontally,
        screenPadding: screenPadding,
        textDirection: textDirection,
        scale: scale,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderAnchoredPopoverLayout renderObject,
  ) {
    renderObject
      ..anchorRect = anchorRect
      ..side = side
      ..alignEnd = alignEnd
      ..flipHorizontally = flipHorizontally
      ..screenPadding = screenPadding
      ..textDirection = textDirection
      ..scale = scale;
  }
}

class _RenderAnchoredPopoverLayout extends RenderShiftedBox {
  _RenderAnchoredPopoverLayout({
    required this._anchorRect,
    required this._side,
    required this._alignEnd,
    required this._flipHorizontally,
    required this._screenPadding,
    required this._textDirection,
    required this._scale,
  }) : super(null);

  Rect _anchorRect;
  bool _side;
  bool _alignEnd;
  bool _flipHorizontally;
  EdgeInsets _screenPadding;
  TextDirection _textDirection;
  Animation<double> _scale;
  Alignment _alignment = Alignment.topCenter;

  set anchorRect(Rect value) {
    if (_anchorRect == value) return;
    _anchorRect = value;
    markNeedsLayout();
  }

  set side(bool value) {
    if (_side == value) return;
    _side = value;
    markNeedsLayout();
  }

  set alignEnd(bool value) {
    if (_alignEnd == value) return;
    _alignEnd = value;
    markNeedsLayout();
  }

  set flipHorizontally(bool value) {
    if (_flipHorizontally == value) return;
    _flipHorizontally = value;
    markNeedsLayout();
  }

  set screenPadding(EdgeInsets value) {
    if (_screenPadding == value) return;
    _screenPadding = value;
    markNeedsLayout();
  }

  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  set scale(Animation<double> value) {
    if (_scale == value) return;
    if (attached) _scale.removeListener(_onScale);
    _scale = value;
    if (attached) _scale.addListener(_onScale);
    _onScale();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _scale.addListener(_onScale);
  }

  @override
  void detach() {
    _scale.removeListener(_onScale);
    super.detach();
  }

  @override
  void dispose() {
    if (attached) _scale.removeListener(_onScale);
    super.dispose();
  }

  void _onScale() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    final child = this.child;
    if (child == null) return;
    final childConstraints = BoxConstraints.loose(size)
        .deflate(const EdgeInsets.all(_kMenuScreenPadding) + _screenPadding);
    child.layout(childConstraints, parentUsesSize: true);
    final placement = _computePlacement(size, child.size);
    (child.parentData! as BoxParentData).offset = placement.offset;
    _alignment = placement.alignment;
  }

  ({Offset offset, Alignment alignment}) _computePlacement(
    Size size,
    Size childSize,
  ) {
    final topLimit = _kMenuScreenPadding + _screenPadding.top;
    final bottomLimit =
        size.height - _kMenuScreenPadding - _screenPadding.bottom;
    final belowSpace = bottomLimit - _anchorRect.bottom;
    final aboveSpace = _anchorRect.top - topLimit;

    final double rawY;
    final bool placeAbove;
    if (_side) {
      placeAbove = false;
      rawY = _anchorRect.top;
    } else {
      final fitsBelow = childSize.height + _kMenuAnchorGap <= belowSpace;
      placeAbove = !fitsBelow && aboveSpace > belowSpace;
      rawY = placeAbove
          ? _anchorRect.top - _kMenuAnchorGap - childSize.height
          : _anchorRect.bottom + _kMenuAnchorGap;
    }
    final y = rawY.clamp(
      topLimit,
      (bottomLimit - childSize.height).clamp(topLimit, double.infinity),
    );

    final leftLimit = _kMenuScreenPadding + _screenPadding.left;
    final rightLimit = size.width - _kMenuScreenPadding - _screenPadding.right;
    final anchorRight = _alignEnd
        ? _textDirection == .ltr
        : _textDirection == .rtl;
    double rawX = anchorRight
        ? _anchorRect.right - childSize.width
        : _anchorRect.left;
    var sideUseRight = _textDirection == TextDirection.ltr;
    if (_side) {
      final fitsRight = _anchorRect.right + childSize.width <= rightLimit;
      final fitsLeft = _anchorRect.left - childSize.width >= leftLimit;
      sideUseRight = _textDirection == TextDirection.ltr
          ? fitsRight || !fitsLeft
          : !fitsLeft && fitsRight;
      rawX = sideUseRight
          ? _anchorRect.right
          : _anchorRect.left - childSize.width;
    }
    if (_flipHorizontally &&
        !_side &&
        (rawX < leftLimit || rawX + childSize.width > rightLimit)) {
      final flipped = anchorRight
          ? _anchorRect.left
          : _anchorRect.right - childSize.width;
      if (flipped >= leftLimit && flipped + childSize.width <= rightLimit) {
        rawX = flipped;
      }
    }
    final x = rawX.clamp(
      leftLimit,
      (rightLimit - childSize.width).clamp(leftLimit, double.infinity),
    );

    final Alignment alignment;
    if (_side) {
      alignment = sideUseRight ? Alignment.topLeft : Alignment.topRight;
    } else {
      final relX = childSize.width > 0
          ? ((_anchorRect.center.dx - x) / childSize.width).clamp(0.0, 1.0)
          : 0.5;
      alignment = Alignment(relX * 2 - 1, placeAbove ? 1.0 : -1.0);
    }
    return (offset: Offset(x, y), alignment: alignment);
  }

  Matrix4 _scaleTransform(Size childSize) {
    final origin = _alignment.alongSize(childSize);
    return Matrix4.translationValues(origin.dx, origin.dy, 0.0)
      ..scaleByDouble(_scale.value, _scale.value, 1.0, 1.0)
      ..translateByDouble(-origin.dx, -origin.dy, 0.0, 1.0);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final childOffset = (child.parentData! as BoxParentData).offset;
    if (_scale.value == 1.0) {
      layer = null;
      context.paintChild(child, offset + childOffset);
      return;
    }
    layer = context.pushTransform(
      needsCompositing,
      offset + childOffset,
      _scaleTransform(child.size),
      (context, offset) => context.paintChild(child, offset),
      oldLayer: layer as TransformLayer?,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final childOffset = (child.parentData! as BoxParentData).offset;
    transform.translateByDouble(childOffset.dx, childOffset.dy, 0.0, 1.0);
    if (_scale.value != 1.0 && child.hasSize) {
      transform.multiply(_scaleTransform(child.size));
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    final childOffset = (child.parentData! as BoxParentData).offset;
    final transform = Matrix4.translationValues(
      childOffset.dx,
      childOffset.dy,
      0.0,
    );
    if (_scale.value != 1.0 && child.hasSize) {
      transform.multiply(_scaleTransform(child.size));
    }
    return result.addWithPaintTransform(
      transform: transform,
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    );
  }
}
