import 'dart:math' as math;

import 'package:flutter/foundation.dart' show clampDouble, internal;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:mui/src/themes/tokens.dart';

/// G2 continuous-corner (superellipse) shape helpers for mui surfaces, controls,
/// and concentric focus rings.
abstract final class MuiShape {
  /// Returns a G2 continuous-corner border with [borderRadius].
  static RoundedSuperellipseBorder rounded(
    BorderRadiusGeometry borderRadius, {
    BorderSide side = BorderSide.none,
  }) => RoundedSuperellipseBorder(borderRadius: borderRadius, side: side);

  /// Returns a G2 continuous-corner border with uniform [radius].
  static RoundedSuperellipseBorder circular(
    double radius, {
    BorderSide side = BorderSide.none,
  }) => RoundedSuperellipseBorder(
    borderRadius: BorderRadius.circular(radius),
    side: side,
  );

  /// Returns a [ShapeDecoration] backed by [RoundedSuperellipseBorder] so
  /// backgrounds, strokes, and shadows all take Flutter's native superellipse
  /// fast path.
  static ShapeDecoration decoration({
    Color? color,
    Gradient? gradient,
    List<BoxShadow>? shadows,
    BorderRadiusGeometry borderRadius = BorderRadius.zero,
    BorderSide side = BorderSide.none,
  }) => ShapeDecoration(
    color: color,
    gradient: gradient,
    shadows: shadows,
    shape: RoundedSuperellipseBorder(borderRadius: borderRadius, side: side),
  );

  /// Concentrically adjusts each corner of [radius] by [delta].
  ///
  /// Negative values shrink corners clamped at zero (equivalent to
  /// [MuiRadius.inside]). Positive values expand non-zero corners while leaving
  /// [Radius.zero] corners sharp so outward rings do not round square edges.
  static BorderRadius adjustRadius(BorderRadius radius, double delta) {
    if (delta == 0) return radius;
    if (delta < 0) return MuiRadius.inside(radius, -delta);
    Radius expand(Radius corner) {
      if (corner == Radius.zero) return Radius.zero;
      return Radius.elliptical(corner.x + delta, corner.y + delta);
    }

    return BorderRadius.only(
      topLeft: expand(radius.topLeft),
      topRight: expand(radius.topRight),
      bottomLeft: expand(radius.bottomLeft),
      bottomRight: expand(radius.bottomRight),
    );
  }
}

/// Clips [child] to a G2 continuous rounded rectangle ([ClipRSuperellipse]).
class MClip extends StatelessWidget {
  const MClip({
    super.key,
    this.borderRadius = BorderRadius.zero,
    this.clipBehavior = Clip.antiAlias,
    required this.child,
  });

  MClip.circular({
    super.key,
    required double radius,
    this.clipBehavior = Clip.antiAlias,
    required this.child,
  }) : borderRadius = BorderRadius.circular(radius);

  final BorderRadiusGeometry borderRadius;
  final Clip clipBehavior;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (clipBehavior == Clip.none) return child;
    return ClipRSuperellipse(
      borderRadius: borderRadius,
      clipBehavior: clipBehavior,
      child: child,
    );
  }
}

/// Clips a sliver child using a G2 [RSuperellipse], mirroring
/// [SliverClipRRect] for [MSliverSettingGroup].
@internal
class MSliverClipRSuperellipse extends SingleChildRenderObjectWidget {
  const MSliverClipRSuperellipse({
    super.key,
    required this.borderRadius,
    this.clipBehavior = Clip.antiAlias,
    this.clipOverlap = ClipOverlapBehavior.followEdge,
    required Widget sliver,
  }) : super(child: sliver);

  final BorderRadiusGeometry borderRadius;
  final Clip clipBehavior;
  final ClipOverlapBehavior clipOverlap;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSliverClipRSuperellipse(
        borderRadius,
        clipBehavior,
        clipOverlap,
        Directionality.maybeOf(context),
      );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderSliverClipRSuperellipse)
      ..borderRadius = borderRadius
      ..clipBehavior = clipBehavior
      ..clipOverlap = clipOverlap
      ..textDirection = Directionality.maybeOf(context);
  }
}

class _RenderSliverClipRSuperellipse extends RenderProxySliver {
  _RenderSliverClipRSuperellipse(
    this._borderRadius,
    this._clipBehavior,
    this._clipOverlap,
    this._textDirection,
  );

  BorderRadiusGeometry _borderRadius;
  BorderRadiusGeometry get borderRadius => _borderRadius;
  set borderRadius(BorderRadiusGeometry value) {
    if (_borderRadius == value) return;
    _borderRadius = value;
    _markNeedsClip();
  }

  Clip _clipBehavior;
  Clip get clipBehavior => _clipBehavior;
  set clipBehavior(Clip value) {
    if (_clipBehavior == value) return;
    _clipBehavior = value;
    _markNeedsClip();
  }

  ClipOverlapBehavior _clipOverlap;
  ClipOverlapBehavior get clipOverlap => _clipOverlap;
  set clipOverlap(ClipOverlapBehavior value) {
    if (_clipOverlap == value) return;
    _clipOverlap = value;
    _markNeedsClip();
  }

  TextDirection? _textDirection;
  TextDirection? get textDirection => _textDirection;
  set textDirection(TextDirection? value) {
    if (_textDirection == value) return;
    _textDirection = value;
    _markNeedsClip();
  }

  RSuperellipse? _clip;

  void _markNeedsClip() {
    _clip = null;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void performLayout() {
    super.performLayout();
    _clip = null;
  }

  RSuperellipse? _getClip() {
    if (_clipBehavior == Clip.none) {
      _clip = null;
      return null;
    }
    return _clip ??= _buildClip();
  }

  RSuperellipse _buildClip() {
    final maxPaintRect = getMaxPaintRect();
    final resolved = _borderRadius.resolve(_textDirection);
    var newClip = resolved.toRSuperellipse(maxPaintRect);
    if (_clipOverlap != ClipOverlapBehavior.none) {
      final insideClipExtent = switch ((constraints.axis, _clipOverlap)) {
        (Axis.horizontal, ClipOverlapBehavior.preserveShape) =>
          newClip.middleRect.width,
        (Axis.vertical, ClipOverlapBehavior.preserveShape) =>
          newClip.middleRect.height,
        (Axis.horizontal, _) => newClip.width,
        (Axis.vertical, _) => newClip.height,
      };
      final effectiveOverlap = math.max(0.0, constraints.overlap);
      final flexibleClipExtent = math.max(
        0.0,
        insideClipExtent - geometry!.maxScrollObstructionExtent,
      );
      final minClipOrigin = -math.min(
        flexibleClipExtent,
        constraints.scrollOffset,
      );
      final clipOrigin = clampDouble(
        flexibleClipExtent - constraints.scrollOffset,
        minClipOrigin,
        effectiveOverlap,
      );

      RSuperellipse copyWith({
        double? left,
        double? top,
        double? right,
        double? bottom,
      }) => RSuperellipse.fromLTRBAndCorners(
        left ?? newClip.left,
        top ?? newClip.top,
        right ?? newClip.right,
        bottom ?? newClip.bottom,
        topLeft: newClip.tlRadius,
        topRight: newClip.trRadius,
        bottomLeft: newClip.blRadius,
        bottomRight: newClip.brRadius,
      );

      newClip = switch (applyGrowthDirectionToAxisDirection(
        constraints.axisDirection,
        constraints.growthDirection,
      )) {
        AxisDirection.down => copyWith(top: math.max(newClip.top, clipOrigin)),
        AxisDirection.up => copyWith(
          bottom: math.min(newClip.bottom, geometry!.paintExtent - clipOrigin),
        ),
        AxisDirection.right => copyWith(
          left: math.max(newClip.left, clipOrigin),
        ),
        AxisDirection.left => copyWith(
          right: math.min(newClip.right, geometry!.paintExtent - clipOrigin),
        ),
      };
    }
    return newClip;
  }

  @override
  bool hitTest(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) {
    if (_clipBehavior != Clip.none) {
      final hitOffset = switch (applyGrowthDirectionToAxisDirection(
        constraints.axisDirection,
        constraints.growthDirection,
      )) {
        AxisDirection.down => Offset(crossAxisPosition, mainAxisPosition),
        AxisDirection.right => Offset(mainAxisPosition, crossAxisPosition),
        AxisDirection.up => Offset(
          crossAxisPosition,
          geometry!.paintExtent - mainAxisPosition,
        ),
        AxisDirection.left => Offset(
          geometry!.paintExtent - mainAxisPosition,
          crossAxisPosition,
        ),
      };
      final clip = _getClip();
      if (clip != null && !clip.contains(hitOffset)) {
        return false;
      }
    }
    return super.hitTest(
      result,
      mainAxisPosition: mainAxisPosition,
      crossAxisPosition: crossAxisPosition,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null || !child!.geometry!.visible) {
      layer = null;
      return;
    }
    final clip = _getClip();
    if (clip != null) {
      if (!clip.isEmpty) {
        layer = context.pushClipRSuperellipse(
          needsCompositing,
          offset,
          clip.outerRect,
          clip,
          super.paint,
          clipBehavior: _clipBehavior,
          oldLayer: layer as ClipRSuperellipseLayer?,
        );
      } else {
        layer = null;
      }
    } else {
      layer = null;
      context.paintChild(child!, offset);
    }
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _clipBehavior == Clip.none ? null : getMaxPaintRect();
}
