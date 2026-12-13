import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

const _long = 'Source Han Serif SC VF Heavy Condensed Display';

RenderBox _marqueeBox(WidgetTester tester) => tester
    .renderObject<RenderRepaintBoundary>(
      find.descendant(
        of: find.byType(Marquee),
        matching: find.byType(RepaintBoundary),
      ),
    )
    .child!;

List<Offset> _paragraphs(RenderBox box) {
  final canvas = TestRecordingCanvas();
  box.paint(TestRecordingPaintingContext(canvas), Offset.zero);
  return [
    for (final call in canvas.invocations)
      if (call.invocation.memberName == #drawParagraph)
        call.invocation.positionalArguments.last as Offset,
  ];
}

void main() {
  group('AdaptiveText', () {
    testWidgets(
      'scrolls in touch, truncates with tooltip in pointer, and stays plain when short',
      (tester) async {
        var taps = 0;
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.touch(),
            home: Center(
              child: GestureDetector(
                onTap: () => taps++,
                child: const SizedBox(width: 80, child: AdaptiveText(_long)),
              ),
            ),
          ),
        );
        expect(find.byType(Marquee), findsOneWidget);
        expect(find.byType(MTooltip), findsNothing);
        await tester.tap(find.byType(Marquee));
        expect(taps, 1);

        await tester.pumpWidget(
          const MuiTestApp(
            density: MuiDensity.pointer(),
            home: Center(
              child: SizedBox(width: 80, child: AdaptiveText(_long)),
            ),
          ),
        );
        expect(find.byType(Marquee), findsNothing);
        expect(tester.widget<MTooltip>(find.byType(MTooltip)).message, _long);
        final text = tester.widget<Text>(find.text(_long));
        expect((text.overflow, text.maxLines), (TextOverflow.ellipsis, 1));

        for (final d in const [MuiDensity.touch(), MuiDensity.pointer()]) {
          await tester.pumpWidget(
            MuiTestApp(
              density: d,
              home: const Center(child: AdaptiveText('Hi')),
            ),
          );
          expect(find.byType(Marquee), findsNothing);
          expect(find.byType(MTooltip), findsNothing);
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      },
    );

    testWidgets(
      'respects DefaultTextStyle, MediaQuery overrides, and reduced motion',
      (tester) async {
        await tester.pumpWidget(
          const MuiTestApp(
            density: MuiDensity.pointer(),
            home: Center(
              child: DefaultTextStyle(
                style: TextStyle(fontSize: 40),
                child: SizedBox(width: 80, child: AdaptiveText('Hello world')),
              ),
            ),
          ),
        );
        expect(find.byType(MTooltip), findsOneWidget);

        Widget spaced(double? letterSpacing) => MuiTestApp(
          density: const MuiDensity.touch(),
          builder: (_, child) => MediaQuery(
            data: MediaQueryData(letterSpacingOverride: letterSpacing),
            child: child!,
          ),
          home: const Center(
            child: SizedBox(
              width: 80,
              child: AdaptiveText(_long, style: TextStyle(fontSize: 16)),
            ),
          ),
        );
        await tester.pumpWidget(spaced(null));
        final base = _marqueeBox(tester).getMaxIntrinsicWidth(double.infinity);
        await tester.pumpWidget(spaced(8));
        expect(
          _marqueeBox(tester).getMaxIntrinsicWidth(double.infinity),
          greaterThan(base + 50),
        );

        await tester.pumpWidget(
          const MuiTestApp(
            disableAnimations: true,
            home: Center(child: AdaptiveText(_long, maxWidth: 60)),
          ),
        );
        expect(find.byType(Marquee), findsNothing);
        expect(tester.getSize(find.text(_long)).width, 60);
        expect(
          tester.widget<Text>(find.text(_long)).overflow,
          TextOverflow.ellipsis,
        );
        expect(tester.binding.transientCallbackCount, 0);
        expect(find.bySemanticsLabel(_long), findsOneWidget);
      },
    );
  });

  group('Marquee', () {
    testWidgets(
      'RTL starts at right edge, moves right, and exposes semantics',
      (tester) async {
        await tester.pumpWidget(
          const MuiTestApp(
            density: MuiDensity.touch(),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Center(
                child: SizedBox(width: 80, child: AdaptiveText(_long)),
              ),
            ),
          ),
        );
        final box = _marqueeBox(tester);
        final start = _paragraphs(box).first;
        expect(
          start.dx + box.getMaxIntrinsicWidth(double.infinity),
          closeTo(box.size.width, .01),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(_paragraphs(box).first.dx, greaterThan(start.dx));
        expect(find.bySemanticsLabel(_long), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'handles empty text, finite rounds with pause, and unmount cleanup',
      (tester) async {
        await tester.pumpWidget(
          MuiTestApp(
            home: SizedBox(height: 24, width: 100, child: Marquee(text: '')),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        expect(tester.binding.transientCallbackCount, 0);
        expect(tester.takeException(), isNull);

        var done = 0;
        Widget finite({Duration startAfter = Duration.zero}) => MuiTestApp(
          home: SizedBox(
            height: 24,
            width: 60,
            child: Marquee(
              text: 'Hello world marquee test',
              blankSpace: 20,
              velocity: 1000,
              startAfter: startAfter,
              pauseAfterRound: const Duration(milliseconds: 500),
              numberOfRounds: 2,
              onDone: () => done++,
            ),
          ),
        );

        await tester.pumpWidget(
          finite(startAfter: const Duration(milliseconds: 100)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
        expect(done, 0);

        await tester.pumpWidget(finite());
        await tester.pump();
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 300));
        expect(done, 0);
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpAndSettle();
        expect(done, 1);
      },
    );
  });
}
