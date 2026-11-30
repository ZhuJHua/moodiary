import 'package:mui/mui.dart';

class Bubble extends StatelessWidget {
  final Widget child;

  final Color? backgroundColor;
  final double borderRadius;

  const Bubble({
    super.key,
    required this.child,
    this.backgroundColor,
    this.borderRadius = 8.0,
  });

  @override
  Widget build(BuildContext context) {
    return MPopover(
      backgroundColor: backgroundColor,
      borderRadius: borderRadius,
      child: Padding(padding: const EdgeInsets.all(4), child: child),
    );
  }
}

class BubblePainter extends CustomPainter {
  final Color color;
  final double borderRadius;

  BubblePainter({required this.color, required this.borderRadius});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = .fill;
    const arrowWidth = 16.0;
    const arrowHeight = 8.0;
    final rectWidth = size.width;
    final rectHeight = size.height - arrowHeight;

    final rrect = RRect.fromLTRBR(
      0,
      0,
      rectWidth,
      rectHeight,
      .circular(borderRadius),
    );

    final path = Path()
      ..addRRect(rrect)
      ..moveTo((rectWidth - arrowWidth) / 2, rectHeight)
      ..lineTo(rectWidth / 2, rectHeight + arrowHeight)
      ..lineTo((rectWidth + arrowWidth) / 2, rectHeight);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return false;
  }
}
