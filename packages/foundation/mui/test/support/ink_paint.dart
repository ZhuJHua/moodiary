import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

/// Sample just the ink layer so nested controls and content cannot mask it.
Color inkColor(WidgetTester tester, Finder ink) {
  final layer = find
      .descendant(of: ink, matching: find.byType(CustomPaint))
      .first;
  final widget = tester.widget<CustomPaint>(layer);
  final canvas = TestRecordingCanvas();
  (widget.painter ?? widget.foregroundPainter!).paint(
    canvas,
    tester.getSize(layer),
  );
  if (canvas.invocations.isEmpty) return MColors.transparent;
  final draw = canvas.invocations.single.invocation;
  expect(draw.memberName, #drawRect);
  return (draw.positionalArguments.last as Paint).color;
}

// Canvas stores the channels as float32.
Matcher paintedColor(Color color) =>
    isSameColorAs(color.a == 0 ? MColors.transparent : color, threshold: 1e-6);
