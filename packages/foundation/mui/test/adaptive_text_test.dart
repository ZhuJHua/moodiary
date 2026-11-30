import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

const _long = 'Source Han Serif SC VF Heavy Condensed Display';

Future<void> _pump(WidgetTester tester, MuiDensity density) =>
    tester.pumpWidget(
      MaterialApp(
        theme: buildMuiTheme(brightness: .light, density: density),
        home: const Scaffold(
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
        MaterialApp(
          theme: buildMuiTheme(brightness: .light, density: density),
          home: const Scaffold(body: Center(child: AdaptiveText('Hi'))),
        ),
      );
      expect(find.byType(Marquee), findsNothing);
      expect(find.byType(MTooltip), findsNothing);
    }
  });
}
