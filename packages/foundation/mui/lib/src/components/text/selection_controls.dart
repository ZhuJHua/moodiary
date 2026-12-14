import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:mui/mui.dart';

class MTextSelectionControls extends TextSelectionControls
    with TextSelectionHandleControls {
  MTextSelectionControls({this.groupId = EditableText});

  final Object groupId;

  static const double _size = 44;
  static const double _knobRadius = 6;
  static const double _ringRadius = 5;
  static const double _ringGap = 3;

  @override
  Size getHandleSize(double textLineHeight) =>
      Size(_size, math.max(_size, textLineHeight + 2 * _knobRadius));

  // Keep the knob centered when possible. For taller lines move it toward
  // the outside edge so the entire stem stays inside the hit target.
  static double _stemEnd(double height) => math.min(
    _size / 2 + _knobRadius + height,
    math.max(_size, height + 2 * _knobRadius),
  );

  @override
  Offset getHandleAnchor(TextSelectionHandleType type, double textLineHeight) =>
      switch (type) {
        .left => Offset(_size / 2, _stemEnd(textLineHeight)),
        .right => Offset(
          _size / 2,
          getHandleSize(textLineHeight).height -
              _stemEnd(textLineHeight) +
              textLineHeight,
        ),
        .collapsed => const Offset(_size / 2, 0),
      };

  @override
  Widget buildHandle(
    BuildContext context,
    TextSelectionHandleType type,
    double textLineHeight, [
    VoidCallback? onTap,
  ]) => TextFieldTapRegion(
    groupId: groupId,
    child: _HandleHitTest(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: CustomPaint(
          size: type == .collapsed
              ? const Size(_size, _size)
              : getHandleSize(textLineHeight),
          painter: _HandlePainter(
            type,
            textLineHeight,
            context.theme.colors.accentText,
          ),
        ),
      ),
    ),
  );
}

/// The selection overlay keeps hidden handles mounted at zero opacity, where
/// they would still take the clicks meant for the text underneath.
class _HandleHitTest extends SingleChildRenderObjectWidget {
  const _HandleHitTest({required super.child});

  Animation<double>? _opacity(BuildContext context) =>
      context.findAncestorWidgetOfExactType<FadeTransition>()?.opacity;

  @override
  _RenderHandleHitTest createRenderObject(BuildContext context) =>
      _RenderHandleHitTest(_opacity(context));

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderHandleHitTest renderObject,
  ) {
    renderObject.opacity = _opacity(context);
  }
}

class _RenderHandleHitTest extends RenderProxyBox {
  _RenderHandleHitTest(this.opacity);
  Animation<double>? opacity;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      opacity?.value != 0 && super.hitTest(result, position: position);
}

class _HandlePainter extends CustomPainter {
  const _HandlePainter(this.type, this.lineHeight, this.color);
  final TextSelectionHandleType type;
  final double lineHeight;
  final Color color;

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
      case TextSelectionHandleType.right:
        final left = type == TextSelectionHandleType.left;
        final end = MTextSelectionControls._stemEnd(lineHeight);
        final top = left ? end - lineHeight - knob : size.height - end;
        final x = size.width / 2;
        canvas.drawRect(Rect.fromLTWH(x - 1, top, 2, lineHeight + knob), paint);
        canvas.drawCircle(
          Offset(x, left ? top : top + lineHeight + knob),
          knob,
          paint,
        );
    }
  }

  @override
  bool shouldRepaint(_HandlePainter oldDelegate) =>
      oldDelegate.type != type ||
      oldDelegate.lineHeight != lineHeight ||
      oldDelegate.color != color;
}
