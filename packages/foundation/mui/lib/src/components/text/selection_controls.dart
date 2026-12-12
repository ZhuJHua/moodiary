import 'package:mui/mui.dart';

class MTextSelectionControls extends TextSelectionControls
    with TextSelectionHandleControls {
  static const double _size = 44;
  static const double _knobRadius = 6;
  static const double _ringRadius = 5;
  static const double _ringGap = 3;

  @override
  Size getHandleSize(double textLineHeight) => const Size(_size, _size);

  @override
  Offset getHandleAnchor(TextSelectionHandleType type, double textLineHeight) =>
      switch (type) {
        .left => Offset(_size / 2, textLineHeight + _knobRadius + _size / 2),
        .right => const Offset(_size / 2, _size / 2 - _knobRadius),
        .collapsed => const Offset(_size / 2, 0),
      };

  @override
  Widget buildHandle(
    BuildContext context,
    TextSelectionHandleType type,
    double textLineHeight, [
    VoidCallback? onTap,
  ]) => _HandleHitTest(
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: CustomPaint(
        size: getHandleSize(textLineHeight),
        painter: _HandlePainter(
          type,
          textLineHeight,
          context.theme.colors.accentText,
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

  static const _center = Offset(
    MTextSelectionControls._size / 2,
    MTextSelectionControls._size / 2,
  );
  static const _ringCenter = Offset(
    MTextSelectionControls._size / 2,
    MTextSelectionControls._ringGap + MTextSelectionControls._ringRadius,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const knob = MTextSelectionControls._knobRadius;
    switch (type) {
      case TextSelectionHandleType.collapsed:
        canvas.drawCircle(
          _ringCenter,
          MTextSelectionControls._ringRadius,
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      case TextSelectionHandleType.left:
        canvas.drawRect(
          Rect.fromLTWH(_center.dx - 1, _center.dy, 2, lineHeight + knob),
          paint,
        );
        canvas.drawCircle(_center, knob, paint);
      case TextSelectionHandleType.right:
        canvas.drawRect(
          Rect.fromLTWH(
            _center.dx - 1,
            _center.dy - knob - lineHeight,
            2,
            lineHeight + knob,
          ),
          paint,
        );
        canvas.drawCircle(_center, knob, paint);
    }
  }

  @override
  bool shouldRepaint(_HandlePainter oldDelegate) =>
      oldDelegate.type != type ||
      oldDelegate.lineHeight != lineHeight ||
      oldDelegate.color != color;
}
