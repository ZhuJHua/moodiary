import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  group('MFab', () {
    testWidgets('activates on tap, cancels on drag-off, and ignores disabled', (
      tester,
    ) async {
      var presses = 0;
      await tester.pumpWidget(
        MuiTestApp(
          home: Center(
            child: MFab(
              heroTag: null,
              tooltip: 'New',
              onPressed: () => presses++,
            ),
          ),
        ),
      );
      final fab = find.byType(MFab);
      expect(find.byTooltip('New'), findsOneWidget);
      expect(find.byType(Hero), findsNothing);

      final gesture = await tester.startGesture(tester.getCenter(fab));
      await tester.pump(const Duration(milliseconds: 110));
      await gesture.moveBy(const Offset(100, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(presses, 0);

      await tester.tap(fab);
      expect(presses, 1);

      await tester.pumpWidget(
        const MuiTestApp(
          home: Center(child: MFab(heroTag: null, onPressed: null)),
        ),
      );
      await tester.tap(fab);
      expect(presses, 1);
    });

    testWidgets('extended FAB navigates cleanly with distinct hero tags', (
      tester,
    ) async {
      await tester.pumpWidget(
        MuiTestApp(
          home: Builder(
            builder: (context) => Center(
              child: Column(
                mainAxisSize: .min,
                children: [
                  MFab(
                    heroTag: 'new',
                    icon: const Icon(LucideIcons.plus),
                    label: const Text('New entry'),
                    onPressed: () => Navigator.push<void>(
                      context,
                      MPageRoute(
                        builder: (_) =>
                            const MScaffold(body: Text('Entry editor')),
                      ),
                    ),
                  ),
                  const MFab(heroTag: 'other', onPressed: null),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.bySemanticsLabel('New entry'), findsOneWidget);
      expect(
        tester.widgetList<Hero>(find.byType(Hero)).map((hero) => hero.tag),
        ['new', 'other'],
      );
      await tester.tap(find.text('New entry'));
      await tester.pumpAndSettle();
      expect(find.text('Entry editor'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('collapseOn collapses label on scroll and restores at top', (
      tester,
    ) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      Future<void> pump(ScrollController? collapseOn) => tester.pumpWidget(
        MuiTestApp(
          home: MScaffold(
            body: ListView(
              controller: scroll,
              children: const [SizedBox(height: 2000)],
            ),
            fab: MFab(
              collapseOn: collapseOn,
              onPressed: () {},
              icon: const Icon(LucideIcons.plus),
              label: const Text('New'),
            ),
          ),
        ),
      );

      await pump(null);
      scroll.jumpTo(100);
      await tester.pump();
      expect(find.text('New'), findsOneWidget);

      await pump(scroll);
      final button = find.byType(MFab);
      expect(tester.getSize(button).width, MFabMetrics.regular);
      expect(
        find.descendant(of: button, matching: find.bySemanticsLabel('New')),
        findsOneWidget,
      );

      scroll.jumpTo(0);
      await tester.pump();
      expect(tester.getSize(button).width, greaterThan(MFabMetrics.regular));

      await pump(null);
      scroll.jumpTo(100);
      await tester.pump();
      expect(find.text('New'), findsOneWidget);
    });
  });
}
