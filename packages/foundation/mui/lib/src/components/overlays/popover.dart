import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/rendering.dart';
import 'package:mui/mui.dart';

const double _kMenuScreenPadding = 12;
const double _kMenuAnchorGap = 6;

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
    AnimationStyle? animationStyle,
  }) => showPopoverRoute<T>(
    context,
    anchor: anchor,
    barrierDismissible: barrierDismissible,
    rootNavigator: rootNavigator,
    animationStyle: animationStyle,
    builder: (context) => MPopover(child: Builder(builder: builder)),
  );

  @override
  Widget build(BuildContext context) {
    return MSurface.floating(
      radius: context.theme.containerRadius(.modal),
      child: child,
    );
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
  bool touchMenuAnchor = false,
  AnimationStyle? animationStyle,
}) {
  final navigator = Navigator.of(context, rootNavigator: rootNavigator);
  final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
  final anchorRect = anchor._relativeTo(overlay);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  final style = MediaQuery.disableAnimationsOf(context)
      ? AnimationStyle.noAnimation
      : animationStyle;
  return navigator.push(
    _PopoverRoute<T>(
      style: style,
      barrierDismissible: barrierDismissible,
      onBarrierTap: onBarrierTap,
      barrierLabel: MuiLocalizations.of(
        context,
        allowFallback: true,
      ).modalBarrierDismissLabel,
      pageBuilder: (context, animation, _) => _PopoverHost(
        anchorRect: anchorRect,
        side: side,
        flipHorizontally: !touchMenuAnchor,
        animation: animation,
        style: style,
        child: themes.wrap(Builder(builder: builder)),
      ),
    ),
  );
}

class _PopoverHost extends StatefulWidget {
  const _PopoverHost({
    required this.anchorRect,
    required this.side,
    required this.flipHorizontally,
    required this.animation,
    required this.style,
    required this.child,
  });

  final Rect anchorRect;
  final bool side;
  final bool flipHorizontally;
  final Animation<double> animation;
  final AnimationStyle? style;
  final Widget child;

  @override
  State<_PopoverHost> createState() => _PopoverHostState();
}

class _PopoverHostState extends State<_PopoverHost> {
  Size? _lastMediaSize;
  bool _dismissScheduled = false;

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
    return AnimatedBuilder(
      animation: widget.animation,
      builder: (context, child) {
        final curve = widget.animation.status == AnimationStatus.reverse
            ? widget.style?.reverseCurve ?? Curves.easeInCubic
            : widget.style?.curve ?? Curves.easeOutCubic;
        final progress = curve.transform(widget.animation.value);
        return _AnchoredPopoverLayout(
          anchorRect: widget.anchorRect,
          side: widget.side,
          flipHorizontally: widget.flipHorizontally,
          screenPadding: screenPadding,
          textDirection: textDirection,
          scale: 0.9 + 0.1 * progress,
          child: Opacity(opacity: progress.clamp(0.0, 1.0), child: child),
        );
      },
      child: widget.child,
    );
  }
}

class _PopoverRoute<T> extends RawDialogRoute<T> {
  _PopoverRoute({
    required this.style,
    required this.onBarrierTap,
    required super.barrierDismissible,
    required super.barrierLabel,
    required super.pageBuilder,
  }) : super(
         transitionDuration:
             style?.duration ?? const Duration(milliseconds: 200),
         barrierColor: MColors.transparent,
         requestFocus: true,
         traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
         transitionBuilder: (_, _, _, child) => child,
       );

  final AnimationStyle? style;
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
      style?.reverseDuration ?? transitionDuration;
}

class _AnchoredPopoverLayout extends SingleChildRenderObjectWidget {
  const _AnchoredPopoverLayout({
    required this.anchorRect,
    required this.side,
    required this.flipHorizontally,
    required this.screenPadding,
    required this.textDirection,
    required this.scale,
    required super.child,
  });

  final Rect anchorRect;
  final bool side;
  final bool flipHorizontally;
  final EdgeInsets screenPadding;
  final TextDirection textDirection;
  final double scale;

  @override
  _RenderAnchoredPopoverLayout createRenderObject(BuildContext context) =>
      _RenderAnchoredPopoverLayout(
        anchorRect: anchorRect,
        side: side,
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
    required this._flipHorizontally,
    required this._screenPadding,
    required this._textDirection,
    required this._scale,
  }) : super(null);

  Rect _anchorRect;
  bool _side;
  bool _flipHorizontally;
  EdgeInsets _screenPadding;
  TextDirection _textDirection;
  double _scale;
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

  set scale(double value) {
    if (_scale == value) return;
    _scale = value;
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
    double rawX = _textDirection == .rtl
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
      final flipped = _textDirection == TextDirection.rtl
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
      alignment = placeAbove ? Alignment.bottomCenter : Alignment.topCenter;
    }
    return (offset: Offset(x, y), alignment: alignment);
  }

  Matrix4 _scaleTransform(Size childSize) {
    final origin = _alignment.alongSize(childSize);
    return Matrix4.translationValues(origin.dx, origin.dy, 0.0)
      ..scaleByDouble(_scale, _scale, 1.0, 1.0)
      ..translateByDouble(-origin.dx, -origin.dy, 0.0, 1.0);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final childOffset = (child.parentData! as BoxParentData).offset;
    if (_scale == 1.0) {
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
    if (_scale != 1.0 && child.hasSize) {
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
    if (_scale != 1.0 && child.hasSize) {
      transform.multiply(_scaleTransform(child.size));
    }
    return result.addWithPaintTransform(
      transform: transform,
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    );
  }
}
