import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as liquid;
import 'package:mui/mui.dart';

import 'glass_platform.dart';

enum _GlassKind { rounded, card, pill, circle }

class MGlassContainer extends StatelessWidget {
  const MGlassContainer({
    super.key,
    required this.child,
    this.borderRadius,
    this.padding = EdgeInsets.zero,
  }) : _kind = _GlassKind.rounded;

  const MGlassContainer.card({
    super.key,
    required this.child,
    this.borderRadius,
    this.padding = const EdgeInsets.all(16),
  }) : _kind = _GlassKind.card;

  const MGlassContainer.pill({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
  }) : borderRadius = 0,
       _kind = _GlassKind.pill;

  const MGlassContainer.circle({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
  }) : borderRadius = 0,
       _kind = _GlassKind.circle;

  final Widget child;
  final double? borderRadius;
  final EdgeInsetsGeometry padding;
  final _GlassKind _kind;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    if (_kind == .card && theme.density.mode == .pointer) {
      return MSurface.floating(
        radius: borderRadius ?? theme.containerRadius(.modal),
        padding: padding,
        child: child,
      );
    }
    final radius = borderRadius ?? theme.containerRadius(.group);
    final content = (_kind == .rounded || _kind == .card)
        ? MuiRadiusScope(radius: BorderRadius.circular(radius), child: child)
        : child;
    if (usesLiquidGlass) {
      return liquid.GlassContainer(
        shape: switch (_kind) {
          _GlassKind.circle => const liquid.LiquidOval(),
          _GlassKind.pill => const liquid.LiquidRoundedRectangle(
            borderRadius: 999,
          ),
          _GlassKind.rounded || _GlassKind.card =>
            liquid.LiquidRoundedSuperellipse(borderRadius: radius),
        },
        useOwnLayer: true,
        padding: padding,
        child: content,
      );
    }

    final colors = theme.colors;
    final tint = colors.raised;
    return _FrostedGlass(
      kind: _kind,
      borderRadius: radius,
      padding: padding,
      blur: 10,
      borderWidth: theme.borders.hairline,
      fillGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [tint.withValues(alpha: 0.66), tint.withValues(alpha: 0.52)],
      ),
      borderGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          colors.divider,
          colors.divider.withValues(alpha: colors.divider.a * 0.45),
        ],
      ),
      child: content,
    );
  }
}

class _FrostedGlass extends StatelessWidget {
  const _FrostedGlass({
    required this.kind,
    required this.borderRadius,
    required this.padding,
    required this.blur,
    required this.borderWidth,
    required this.fillGradient,
    required this.borderGradient,
    required this.child,
  });

  final _GlassKind kind;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final double blur;
  final double borderWidth;
  final LinearGradient fillGradient;
  final LinearGradient borderGradient;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final textDirection = Directionality.maybeOf(context);
    final Decoration decoration = switch (kind) {
      _GlassKind.rounded || _GlassKind.card => MuiShape.decoration(
        gradient: fillGradient,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      _GlassKind.pill => ShapeDecoration(
        gradient: fillGradient,
        shape: const StadiumBorder(),
      ),
      _GlassKind.circle => BoxDecoration(
        gradient: fillGradient,
        shape: BoxShape.circle,
      ),
    };
    Widget background = DecoratedBox(decoration: decoration);
    if (blur > 0) {
      background = BackdropFilter.grouped(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: background,
      );
    }
    background = switch (kind) {
      _GlassKind.rounded || _GlassKind.card => ClipRSuperellipse(
        borderRadius: BorderRadius.circular(borderRadius),
        child: background,
      ),
      _GlassKind.pill => ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: background,
      ),
      _GlassKind.circle => ClipOval(child: background),
    };

    return Stack(
      alignment: textDirection == null
          ? Alignment.topLeft
          : AlignmentDirectional.topStart,
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(child: background),
        if (borderWidth > 0)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _FrostedBorderPainter(
                  kind: kind,
                  borderRadius: borderRadius,
                  strokeWidth: borderWidth,
                  gradient: borderGradient,
                  textDirection: textDirection,
                ),
              ),
            ),
          ),
        Padding(padding: padding, child: child),
      ],
    );
  }
}

class _FrostedBorderPainter extends CustomPainter {
  const _FrostedBorderPainter({
    required this.kind,
    required this.borderRadius,
    required this.strokeWidth,
    required this.gradient,
    required this.textDirection,
  });

  final _GlassKind kind;
  final double borderRadius;
  final double strokeWidth;
  final LinearGradient gradient;
  final TextDirection? textDirection;

  @override
  void paint(Canvas canvas, Size size) {
    if (strokeWidth <= 0 || size.isEmpty) return;
    final rect = Offset.zero & size;
    final stroke = math.min(strokeWidth, size.shortestSide / 2);
    final inset = stroke / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..shader = gradient.createShader(rect, textDirection: textDirection);
    switch (kind) {
      case _GlassKind.circle:
        canvas.drawCircle(
          rect.center,
          math.max(0, rect.shortestSide / 2 - inset),
          paint,
        );
      case _GlassKind.pill:
        final radius = rect.shortestSide / 2;
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(radius)).deflate(inset),
          paint,
        );
      case _GlassKind.card:
      case _GlassKind.rounded:
        final adjusted = MuiShape.adjustRadius(
          BorderRadius.circular(borderRadius),
          -inset,
        );
        canvas.drawRSuperellipse(
          adjusted.toRSuperellipse(rect.deflate(inset)),
          paint,
        );
    }
  }

  @override
  bool shouldRepaint(_FrostedBorderPainter oldDelegate) =>
      oldDelegate.kind != kind ||
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.gradient != gradient ||
      oldDelegate.textDirection != textDirection;
}
