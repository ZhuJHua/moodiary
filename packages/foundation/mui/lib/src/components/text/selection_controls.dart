import 'package:mui/mui.dart';

class MTextSelectionControls extends TextSelectionControls
    with TextSelectionHandleControls {
  @override
  Size getHandleSize(double textLineHeight) => Size(12, textLineHeight + 14);

  @override
  Offset getHandleAnchor(TextSelectionHandleType type, double textLineHeight) =>
      Offset(6, switch (type) {
        .left => textLineHeight + 12,
        .right => textLineHeight,
        .collapsed => textLineHeight,
      });

  @override
  Widget buildHandle(
    BuildContext context,
    TextSelectionHandleType type,
    double textLineHeight, [
    VoidCallback? onTap,
  ]) => _HandleHitTest(
    child: GestureDetector(
      onTap: onTap,
      child: CustomPaint(
        size: getHandleSize(textLineHeight),
        painter: _HandlePainter(
          type,
          textLineHeight,
          context.theme.colors.primary,
        ),
      ),
    ),
  );
}

/// The selection overlay keeps hidden handles mounted at zero opacity, where
/// they would still take the clicks meant for the text underneath.
class _HandleHitTest extends StatelessWidget {
  const _HandleHitTest({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final opacity = context
        .findAncestorWidgetOfExactType<FadeTransition>()
        ?.opacity;
    if (opacity == null) return child;
    return AnimatedBuilder(
      animation: opacity,
      builder: (context, child) =>
          IgnorePointer(ignoring: opacity.value == 0, child: child),
      child: child,
    );
  }
}

class _HandlePainter extends CustomPainter {
  const _HandlePainter(this.type, this.lineHeight, this.color);
  final TextSelectionHandleType type;
  final double lineHeight;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    if (type == TextSelectionHandleType.collapsed) {
      canvas.drawCircle(
        Offset(6, lineHeight + 8),
        5,
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      return;
    }
    final start = type == TextSelectionHandleType.left;
    final center = Offset(6, start ? 6 : lineHeight + 6);
    canvas.drawRect(Rect.fromLTWH(5, start ? 6 : 0, 2, lineHeight + 6), paint);
    canvas.drawCircle(center, 6, paint);
  }

  // The caret line belongs to the field, so a second tap there still counts.
  @override
  bool? hitTest(Offset position) => type == TextSelectionHandleType.collapsed
      ? position.dy >= lineHeight
      : null;

  @override
  bool shouldRepaint(_HandlePainter oldDelegate) =>
      oldDelegate.type != type ||
      oldDelegate.lineHeight != lineHeight ||
      oldDelegate.color != color;
}
