import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets('visibility animates only the mark and keeps child semantics', (
    tester,
  ) async {
    final theme = buildMuiTheme(brightness: .light, accent: .violet);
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
        disableAnimations: reduced,
        home: Directionality(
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
    expect(decoration.color, theme.colors.fill);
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
  testWidgets(
    'notification dot, count and inline count use their Radix tones',
    (tester) async {
      final theme = buildMuiTheme(brightness: .light, accent: .violet);
      await tester.pumpWidget(
        MuiTestApp(
          theme: theme,
          home: const Center(child: MBadge()),
        ),
      );
      await tester.pumpAndSettle();
      final mark = find.descendant(
        of: find.byType(MBadge),
        matching: find.byType(Container),
      );
      expect(tester.getSize(mark), const Size.square(8));
      expect(
        (tester.widget<Container>(mark).decoration! as ShapeDecoration).color,
        theme.colors.danger.solid,
      );
      for (final (badge, fill, ink) in [
        (
          const MBadge(count: 12),
          theme.colors.accentSoft,
          theme.colors.onAccentSoft,
        ),
        (
          const MBadge(count: 12, tone: .error),
          theme.colors.danger.solid,
          theme.colors.danger.onSolid,
        ),
        (
          const MBadge(count: 12, tone: .neutral),
          theme.colors.fill,
          theme.colors.textMuted,
        ),
        (
          const MBadge.inline(count: 12),
          theme.colors.accentSoft,
          theme.colors.onAccentSoft,
        ),
      ]) {
        await tester.pumpWidget(
          MuiTestApp(
            theme: theme,
            home: Center(child: badge),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          (tester.widget<Container>(mark).decoration! as ShapeDecoration).color,
          fill,
        );
        expect(
          DefaultTextStyle.of(tester.element(find.text('12'))).style.color,
          ink,
        );
      }
    },
  );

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
