import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/themes/color/radix_scales.dart';
import 'package:mui/testing.dart';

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
        MuiTestApp(
          theme: theme,
          disableAnimations: reduced,
          home: Center(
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
      );
      await pump(false);
      final fab = find.byType(MFab);

      final scale = find.descendant(
        of: fab,
        matching: find.byType(ScaleTransition),
      );
      expect(tester.getSize(fab), Size.square(hit));
      final surface = tester.widget<AnimatedContainer>(
        find.descendant(of: fab, matching: find.byType(AnimatedContainer)),
      );
      final surfaceDecoration = surface.decoration! as ShapeDecoration;
      expect(
        tester
            .widget<MInkWell>(
              find.descendant(of: fab, matching: find.byType(MInkWell)),
            )
            .backgroundColor,
        Color.alphaBlend(radixGray.light.alpha[2], MColors.white),
      );
      expect(
        (surfaceDecoration.shape as RoundedSuperellipseBorder).borderRadius,
        BorderRadius.circular(12),
      );
      expect(surfaceDecoration.shadows, isNotEmpty);
      expect(
        find.descendant(of: fab, matching: find.byType(Hero)),
        findsNothing,
      );
      expect(find.byTooltip('New'), findsOneWidget);
      final gesture = await tester.startGesture(
        tester.getRect(fab).topCenter + const Offset(0, 1),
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

  testWidgets('center press scales the FAB and dragging cancels activation', (
    tester,
  ) async {
    var presses = 0;
    await tester.pumpWidget(
      MuiTestApp(
        home: Center(child: MFab(heroTag: null, onPressed: () => presses++)),
      ),
    );
    final fab = find.byType(MFab);
    final scale = tester
        .widget<ScaleTransition>(
          find.descendant(of: fab, matching: find.byType(ScaleTransition)),
        )
        .scale;
    final gesture = await tester.startGesture(tester.getCenter(fab));
    await tester.pump(const Duration(milliseconds: 110));
    await tester.pumpAndSettle();
    expect(scale.value, MFabMetrics.pressedScale);
    await gesture.moveBy(const Offset(100, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(scale.value, 1);
    expect(presses, 0);
    await tester.tap(fab);
    expect(presses, 1);
  });

  testWidgets('distinct heroes navigate and scaled RTL label fits', (
    tester,
  ) async {
    final theme = buildMuiTheme(brightness: .light);
    await tester.pumpWidget(
      MuiTestApp(
        theme: theme,
        textScaler: const TextScaler.linear(2),
        home: Builder(
          builder: (context) => Directionality(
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
      ),
    );
    final text = find.text('New entry');
    final rect = tester.getRect(find.byType(MFab).first);
    expect(rect.width, greaterThan(MFabMetrics.regular));
    expect(rect.contains(tester.getTopLeft(text)), isTrue);
    expect(rect.contains(tester.getBottomRight(text)), isTrue);
    expect(
      tester.getCenter(text).dx,
      lessThan(tester.getCenter(find.byIcon(LucideIcons.plus)).dx),
    );
    final ink = tester.widget<MInkWell>(
      find.descendant(
        of: find.byType(MFab).first,
        matching: find.byType(MInkWell),
      ),
    );
    expect(ink.backgroundColor, theme.colors.accent);
    expect(ink.hoverColor, theme.colors.accentHover);
    expect(ink.pressedColor, theme.colors.accentPressed);
    final icon = tester.element(find.byIcon(LucideIcons.plus));
    expect(IconTheme.of(icon).color, theme.colors.onAccent);
    expect(tester.getSize(find.byType(MFab).last), const Size.square(56));
    final disabledSurface = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(MFab).last,
        matching: find.byType(AnimatedContainer),
      ),
    );
    final disabledDecoration = disabledSurface.decoration! as ShapeDecoration;
    expect(
      tester
          .widget<MInkWell>(
            find.descendant(
              of: find.byType(MFab).last,
              matching: find.byType(MInkWell),
            ),
          )
          .backgroundColor,
      theme.disabledFill,
    );
    expect(
      (disabledDecoration.shape as RoundedSuperellipseBorder).borderRadius,
      BorderRadius.circular(MFabMetrics.regularRadius),
    );
    expect(disabledDecoration.shadows, isNull);
    expect(find.bySemanticsLabel('New entry'), findsOneWidget);
    expect(tester.widgetList<Hero>(find.byType(Hero)).map((hero) => hero.tag), [
      'new',
      'other',
    ]);
    await tester.tap(text);
    await tester.pumpAndSettle();
    expect(find.text('Entry editor'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('only the attached scroll controller collapses the label', (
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
      tester.getSemantics(
        find.descendant(of: button, matching: find.bySemanticsLabel('New')),
      ),
      isSemantics(label: 'New', isButton: true, hasTapAction: true),
    );
    scroll.jumpTo(0);
    await tester.pump();
    expect(find.text('New'), findsOneWidget);
    expect(tester.getSize(button).width, greaterThan(MFabMetrics.regular));
    expect(
      tester.getSemantics(
        find.descendant(of: button, matching: find.bySemanticsLabel('New')),
      ),
      isSemantics(label: 'New', isButton: true, hasTapAction: true),
    );
    await pump(null);
    scroll.jumpTo(100);
    await tester.pump();
    expect(find.text('New'), findsOneWidget);
  });
}
