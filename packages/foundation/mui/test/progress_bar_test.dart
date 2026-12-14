import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Widget _host(MProgressBar bar, {bool reduced = false, bool enabled = true}) =>
    MuiTestApp(
      disableAnimations: reduced,
      home: TickerMode(
        enabled: enabled,
        child: Center(child: SizedBox(width: 200, child: bar)),
      ),
    );

void main() {
  final bar = find.byType(MProgressBar);
  final paint = find.descendant(of: bar, matching: find.byType(CustomPaint));

  List<RRect> shapes(WidgetTester tester) {
    final canvas = TestRecordingCanvas();
    tester
        .widget<CustomPaint>(paint)
        .painter!
        .paint(canvas, tester.getSize(paint));
    return [
      for (final call in canvas.invocations)
        if (call.invocation.memberName == #drawRRect)
          call.invocation.positionalArguments.first as RRect,
    ];
  }

  group('MProgressBar', () {
    testWidgets('reports percentage semantics and renders empty track safely', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const MProgressBar(value: 0.42)));
      expect(tester.getSemantics(bar).value, '42%');
      expect(shapes(tester), hasLength(2));
      expect(shapes(tester)[1].outerRect.width, closeTo(84, 0.5));

      // IntrinsicWidth with zero progress produces finite width and track only.
      await tester.pumpWidget(
        MuiTestApp(
          home: Center(
            child: IntrinsicWidth(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 280),
                child: const MProgressBar(value: 0),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(shapes(tester), hasLength(1));
      final track = tester.renderObject<RenderBox>(bar);
      expect(track.getMaxIntrinsicWidth(double.infinity).isFinite, isTrue);
      expect(track.size.width, greaterThan(0));
    });

    testWidgets(
      'transitions smoothly between indeterminate and determinate states',
      (tester) async {
        await tester.pumpWidget(_host(const MProgressBar()));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.binding.transientCallbackCount, greaterThan(0));
        expect(shapes(tester), hasLength(2));

        await tester.pumpWidget(_host(const MProgressBar(value: 0.8)));
        await tester.pumpAndSettle();
        expect(shapes(tester)[1].outerRect.width, closeTo(160, 0.5));
        expect(tester.binding.transientCallbackCount, 0);

        await tester.pumpWidget(_host(const MProgressBar()));
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.binding.transientCallbackCount, greaterThan(0));

        await tester.pumpWidget(const SizedBox.shrink());
        expect(tester.binding.transientCallbackCount, 0);
      },
    );

    testWidgets(
      'pauses indeterminate animation for reduced motion and TickerMode',
      (tester) async {
        await tester.pumpWidget(_host(const MProgressBar()));
        expect(tester.binding.transientCallbackCount, greaterThan(0));

        await tester.pumpWidget(_host(const MProgressBar(), reduced: true));
        expect(tester.binding.transientCallbackCount, 0);

        await tester.pumpWidget(_host(const MProgressBar()));
        expect(tester.binding.transientCallbackCount, greaterThan(0));

        await tester.pumpWidget(_host(const MProgressBar(), enabled: false));
        expect(tester.binding.transientCallbackCount, 0);

        await tester.pumpWidget(_host(const MProgressBar()));
        expect(tester.binding.transientCallbackCount, greaterThan(0));
      },
    );
  });
}
