import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

const _long = 'Source Han Serif SC VF Heavy Condensed Display';

Future<void> _pump(WidgetTester tester, MuiDensity density) =>
    tester.pumpWidget(
      MuiTestApp(
        density: density,
        home: const MScaffold(
          body: Center(child: SizedBox(width: 80, child: AdaptiveText(_long))),
        ),
      ),
    );

void main() {
  testWidgets('touch scrolls overflowing text in a marquee', (tester) async {
    await _pump(tester, const MuiDensity.touch());
    expect(find.byType(Marquee), findsOneWidget);
    expect(find.byType(MTooltip), findsNothing);
    // Marquee schedules its next round; unmount and drain it.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets(
    'touch RTL marquee keeps AxisDirection.left without double-reversal',
    (tester) async {
      await tester.pumpWidget(
        const MuiTestApp(
          density: MuiDensity.touch(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: MScaffold(
              body: Center(
                child: SizedBox(width: 80, child: AdaptiveText(_long)),
              ),
            ),
          ),
        ),
      );
      final marquee = tester.widget<Marquee>(find.byType(Marquee));
      expect(marquee.textDirection, TextDirection.rtl);
      final scrollable = tester.widget<Scrollable>(
        find.descendant(
          of: find.byType(Marquee),
          matching: find.byType(Scrollable),
        ),
      );
      expect(scrollable.axisDirection, AxisDirection.left);
      // Marquee schedules its next round; unmount and drain it.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    },
  );

  testWidgets('pointer truncates overflowing text and offers a tooltip', (
    tester,
  ) async {
    await _pump(tester, const MuiDensity.pointer());
    expect(find.byType(Marquee), findsNothing);
    final tooltip = tester.widget<MTooltip>(find.byType(MTooltip));
    expect(tooltip.message, _long);
    final text = tester.widget<Text>(find.text(_long));
    expect(text.overflow, TextOverflow.ellipsis);
    expect(text.maxLines, 1);
  });

  testWidgets('short text renders plainly in both densities', (tester) async {
    for (final density in [
      const MuiDensity.touch(),
      const MuiDensity.pointer(),
    ]) {
      await tester.pumpWidget(
        MuiTestApp(
          density: density,
          home: const MScaffold(body: Center(child: AdaptiveText('Hi'))),
        ),
      );
      expect(find.byType(Marquee), findsNothing);
      expect(find.byType(MTooltip), findsNothing);
    }
  });
}
