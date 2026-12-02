import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

void main() {
  for (final (density, hit) in [
    (const MuiDensity.touch(), 48.0),
    (const MuiDensity.pointer(), 40.0),
  ]) {
    testWidgets('small FAB target $hit, colors and reduced motion', (
      tester,
    ) async {
      final theme = buildMuiTheme(brightness: .light, density: density);
      var presses = 0;
      Future<void> pump(bool reduced) => tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: Center(
              child: MFab(
                size: .small,
                tone: .surface,
                icon: const Icon(LucideIcons.plus),
                heroTag: null,
                tooltip: 'New',
                onPressed: () => presses++,
              ),
            ),
          ),
        ),
      );
      await pump(false);
      final fab = find.byType(MFab);
      final raw = find.byType(RawMaterialButton);
      final scale = find.descendant(
        of: fab,
        matching: find.byType(ScaleTransition),
      );
      expect(tester.getSize(raw), Size.square(hit));
      final button = tester.widget<RawMaterialButton>(raw);
      expect(button.fillColor, theme.colorScheme.surfaceContainerHigh);
      expect(
        (button.shape as RoundedRectangleBorder).borderRadius,
        BorderRadius.circular(12),
      );
      expect(
        find.descendant(of: fab, matching: find.byType(Hero)),
        findsNothing,
      );
      expect(find.byTooltip('New'), findsOneWidget);
      final gesture = await tester.startGesture(
        tester.getRect(raw).topCenter + const Offset(0, 1),
      );
      await tester.pump(const Duration(milliseconds: 110));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester.widget<ScaleTransition>(scale).scale.value,
        closeTo(.94, .001),
      );
      await pump(true);
      expect(tester.widget<ScaleTransition>(scale).scale.value, 1);
      await gesture.up();
      expect(presses, 1);
      await tester.pumpAndSettle();
    });
  }

  testWidgets('distinct heroes navigate and scaled RTL label fits', (
    tester,
  ) async {
    final theme = buildMuiTheme(brightness: .light);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Builder(
          builder: (context) => MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MFab(
                      heroTag: 'new',
                      icon: const Icon(LucideIcons.plus),
                      label: const Text('New entry'),
                      onPressed: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(builder: (_) => const Scaffold()),
                      ),
                    ),
                    const MFab(heroTag: 'other', onPressed: null),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final text = find.text('New entry');
    final rect = tester.getRect(find.byType(RawMaterialButton).first);
    expect(rect.contains(tester.getTopLeft(text)), isTrue);
    expect(rect.contains(tester.getBottomRight(text)), isTrue);
    expect(
      tester.getCenter(text).dx,
      lessThan(tester.getCenter(find.byIcon(LucideIcons.plus)).dx),
    );
    expect(
      tester
          .widget<RawMaterialButton>(find.byType(RawMaterialButton).first)
          .fillColor,
      theme.colorScheme.primaryContainer,
    );
    expect(
      tester.getSize(find.byType(RawMaterialButton).last),
      const Size.square(56),
    );
    expect(find.bySemanticsLabel('New entry'), findsOneWidget);
    expect(tester.widgetList<Hero>(find.byType(Hero)).map((hero) => hero.tag), [
      'new',
      'other',
    ]);
    await tester.tap(text);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('only the attached scroll controller collapses the label', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    Future<void> pump(ScrollController? collapseOn) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            controller: scroll,
            children: const [SizedBox(height: 2000)],
          ),
          floatingActionButton: MFab(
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
    final button = find.byType(RawMaterialButton);
    expect(tester.getSize(button).width, MFabMetrics.regular);
    expect(tester.getSemantics(button).label, 'New');
    scroll.jumpTo(0);
    await tester.pump();
    expect(find.text('New'), findsOneWidget);
    expect(tester.getSize(button).width, greaterThan(MFabMetrics.regular));
    expect(tester.getSemantics(button).label, 'New');
    await pump(null);
    scroll.jumpTo(100);
    await tester.pump();
    expect(find.text('New'), findsOneWidget);
  });
}
