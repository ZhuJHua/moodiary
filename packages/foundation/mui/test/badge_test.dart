import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets('visibility animates only the mark and keeps child semantics', (
    tester,
  ) async {
    final theme = buildMuiTheme(brightness: .light);
    final child = Semantics(
      container: true,
      label: 'Inbox',
      child: const SizedBox.square(dimension: 32),
    );
    Future<void> pump(
      bool visible, {
      bool reduced = false,
      TextDirection direction = TextDirection.ltr,
    }) => tester.pumpWidget(
      MuiTestApp(
        theme: theme,
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: Directionality(
            textDirection: direction,
            child: Center(
              child: MSurface(
                radius: 0,
                color: const Color(0xFFFFC107),
                child: MBadge(
                  count: 100,
                  tone: .neutral,
                  isVisible: visible,
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await pump(false);
    final node = tester.getSemantics(find.byWidget(child)).id;
    await pump(true);
    await tester.pump(const Duration(milliseconds: 110));
    final transform = find
        .ancestor(of: find.text('99+'), matching: find.byType(Transform))
        .first;
    expect(
      tester.widget<Transform>(transform).transform.entry(0, 0),
      closeTo(1.15, .015),
    );
    expect(tester.getSemantics(find.byWidget(child)).id, node);
    await tester.pumpAndSettle();
    final mark = find
        .ancestor(of: find.text('99+'), matching: find.byType(Container))
        .first;
    final decoration =
        tester.widget<Container>(mark).decoration! as ShapeDecoration;
    expect(decoration.color, theme.colors.inverseSurface);
    expect(
      (decoration.shape as StadiumBorder).side.color,
      const Color(0xFFFFC107),
    );
    expect(tester.getSize(mark).height, closeTo(16, 1));
    expect(
      tester.getCenter(mark).dx,
      tester.getTopRight(find.byWidget(child)).dx,
    );
    await pump(true, direction: .rtl);
    expect(
      tester.getCenter(mark).dx,
      tester.getTopLeft(find.byWidget(child)).dx,
    );
    await pump(false);
    await tester.pump(const Duration(milliseconds: 30));
    expect(
      tester.widget<Transform>(transform).transform.entry(0, 0),
      lessThan(1),
    );
    await pump(false, reduced: true);
    expect(find.text('99+'), findsNothing);
    expect(tester.getSemantics(find.byWidget(child)).id, node);
  });
  testWidgets('dot size, error role and unfilled inline count', (tester) async {
    final theme = buildMuiTheme(brightness: .light);
    for (final size in [null, 7.0]) {
      await tester.pumpWidget(
        MuiTestApp(
          theme: theme,
          home: Center(child: MBadge(dotSize: size)),
        ),
      );
      await tester.pumpAndSettle();
      final mark = find.descendant(
        of: find.byType(MBadge),
        matching: find.byType(Container),
      );
      expect(tester.getSize(mark), Size.square(size ?? 8));
      expect(
        (tester.widget<Container>(mark).decoration! as ShapeDecoration).color,
        theme.colors.error,
      );
    }
    await tester.pumpWidget(
      MuiTestApp(
        theme: theme,
        home: const Center(child: MBadge.inline(count: 12)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('12'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(MBadge),
        matching: find.byType(DecoratedBox),
      ),
      findsNothing,
    );
  });

  testWidgets(
    'reversal before first tick and muted ticker settle immediately',
    (tester) async {
      Future<void> pump(bool visible, {bool enabled = true}) =>
          tester.pumpWidget(
            MuiTestApp(
              home: TickerMode(
                enabled: enabled,
                child: Center(child: MBadge(isVisible: visible, count: 3)),
              ),
            ),
          );
      await pump(false);
      await pump(true);
      await pump(false);
      await tester.pumpAndSettle();
      expect(find.text('3'), findsNothing);
      await pump(true);
      await tester.pump(const Duration(milliseconds: 30));
      await pump(true, enabled: false);
      final transform = find
          .ancestor(of: find.text('3'), matching: find.byType(Transform))
          .first;
      expect(tester.widget<Transform>(transform).transform.entry(0, 0), 1);
      await pump(true);
      await pump(false);
      await tester.pump(const Duration(milliseconds: 30));
      expect(
        tester.widget<Transform>(transform).transform.entry(0, 0),
        lessThan(1),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.binding.transientCallbackCount, 0);
    },
  );
}
