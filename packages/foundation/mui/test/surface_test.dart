import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  for (final (density, radius) in [
    (const MuiDensity.touch(), 16.0),
    (const MuiDensity.pointer(), 8.0),
  ]) {
    testWidgets(
      '${density.mode} action surface reserves its hit target inside the margin',
      (tester) async {
        var taps = 0;
        await tester.pumpWidget(
          MuiTestApp(
            density: density,
            home: Center(
              child: MSurface.floating(
                margin: const EdgeInsets.all(8),
                onTap: () => taps++,
                child: const SizedBox.square(dimension: 4),
              ),
            ),
          ),
        );
        final surface = tester.getRect(find.byType(MSurface));
        expect(surface.size, Size.square(density.hitTarget + 16));
        final paddingEdge = surface.centerLeft + const Offset(4, 0);
        await tester.tapAt(paddingEdge);
        expect(taps, 0);
        await tester.tapAt(paddingEdge + const Offset(5, 0));
        expect(taps, 1);
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'outlined surface at radius $radius supplies defaults and clips',
      (tester) async {
        final theme = buildMuiTheme(brightness: .light, density: density);
        var taps = 0;
        await tester.pumpWidget(
          MuiTestApp(
            theme: theme,
            home: Center(
              child: MSurface.outlined(
                child: MInkWell(
                  onTap: () => taps++,
                  child: const Text('child'),
                ),
              ),
            ),
          ),
        );
        final context = tester.element(find.text('child'));
        expect(MSurface.backgroundColorOf(context), theme.colors.fillSubtle);
        expect(
          MSurface.backgroundColorOf(tester.element(find.byType(MSurface))),
          isNull,
        );
        expect(
          DefaultTextStyle.of(context).style,
          theme.typography.bodyMedium.text,
        );
        expect(IconTheme.of(context).color, theme.colors.text);
        final clip = tester.widget<ClipRSuperellipse>(
          find.descendant(
            of: find.byType(MSurface),
            matching: find.byType(ClipRSuperellipse),
          ),
        );
        expect(clip.borderRadius, BorderRadius.circular(radius));
        expect(clip.clipBehavior, Clip.antiAlias);
        final boxes = tester.widgetList<DecoratedBox>(
          find.descendant(
            of: find.byType(MSurface),
            matching: find.byType(DecoratedBox),
          ),
        );
        final background = boxes.first.decoration as ShapeDecoration;
        expect(background.color, theme.colors.fillSubtle);
        expect(background.shadows, isNull);
        expect(
          (background.shape as RoundedSuperellipseBorder).borderRadius,
          BorderRadius.circular(radius),
        );
        final border =
            ((boxes
                                .singleWhere(
                                  (box) =>
                                      box.position ==
                                      DecorationPosition.foreground,
                                )
                                .decoration
                            as ShapeDecoration)
                        .shape
                    as RoundedSuperellipseBorder)
                .side;
        expect(border.color, theme.colors.divider);
        expect(border.width, 1 / tester.view.devicePixelRatio);
        expect(find.byType(MInkWell), findsOneWidget);
        await tester.tap(find.text('child'));
        await tester.pumpAndSettle();
        expect(taps, 1);
      },
    );
  }

  testWidgets(
    'nested fill and floating corners update without redundant tween builders',
    (tester) async {
      const outer = Color(0xff112233);
      const inner = Color(0xff556677);
      Future<void> pump(double radius, Color color) => tester.pumpWidget(
        MuiTestApp(
          home: Center(
            child: MSurface(
              color: outer,
              clipBehavior: Clip.none,
              child: MSurface.floating(
                radius: radius,
                color: color,
                child: const Text('inside'),
              ),
            ),
          ),
        ),
      );
      final clips = find.descendant(
        of: find.byType(MSurface).last,
        matching: find.byType(ClipRSuperellipse),
      );
      await pump(4, outer);
      expect(
        find.descendant(
          of: find.byType(MSurface),
          matching: find.byType(TweenAnimationBuilder<Decoration>),
        ),
        findsNothing,
      );
      await pump(24, inner);
      final context = tester.element(find.text('inside'));
      expect(MSurface.backgroundColorOf(context), inner);
      expect(
        MSurface.backgroundColorOf(tester.element(find.byType(MSurface).last)),
        outer,
      );
      expect(
        tester.widget<ClipRSuperellipse>(clips).borderRadius,
        BorderRadius.circular(24),
      );
      final fill =
          tester
                  .widget<DecoratedBox>(
                    find.descendant(
                      of: find.byType(MSurface).last,
                      matching: find.byWidgetPredicate(
                        (widget) =>
                            widget is DecoratedBox &&
                            widget.position == DecorationPosition.background,
                      ),
                    ),
                  )
                  .decoration
              as ShapeDecoration;
      expect(fill.shadows, context.theme.elevations.high);
      expect(
        (fill.shape as RoundedSuperellipseBorder).borderRadius,
        BorderRadius.circular(24),
      );
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets('$brightness plain raised surface stays flat', (tester) async {
      final theme = buildMuiTheme(brightness: brightness);
      await tester.pumpWidget(
        MuiTestApp(
          theme: theme,
          home: const Center(
            child: MSurface(level: .raised, child: Text('raised')),
          ),
        ),
      );
      final box = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(MSurface),
          matching: find.byType(DecoratedBox),
        ),
      );
      final background = box.decoration as ShapeDecoration;
      expect(background.color, theme.colors.raised);
      expect(
        (background.shape as RoundedSuperellipseBorder).side,
        BorderSide.none,
      );
      expect(background.shadows, isNull);
    });
  }

  testWidgets('blank space on an elevated surface shields widgets underneath', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MuiTestApp(
        home: Stack(
          alignment: Alignment.center,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => taps++,
              child: const SizedBox.expand(),
            ),
            const MSurface(elevation: 8, child: SizedBox.square(dimension: 80)),
          ],
        ),
      ),
    );
    expect(
      find.descendant(
        of: find.byType(MSurface),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.position == DecorationPosition.foreground,
        ),
      ),
      findsNothing,
    );
    await tester.tapAt(tester.getCenter(find.byType(MSurface)));
    expect(taps, 0);
    await tester.tapAt(const Offset(10, 10));
    expect(taps, 1);
  });

  testWidgets('action surface owns tap and long press', (tester) async {
    var taps = 0;
    var holds = 0;
    await tester.pumpWidget(
      MuiTestApp(
        home: Center(
          child: MSurface.floating(
            onTap: () => taps++,
            onLongPress: () => holds++,
            child: const Text('action'),
          ),
        ),
      ),
    );
    final actionElement = tester.element(find.text('action'));
    expect(
      MSurface.backgroundColorOf(actionElement),
      actionElement.theme.colors.raised,
    );
    final ink = tester.widget<MInkWell>(find.byType(MInkWell));
    final colors = actionElement.theme.colors;
    expect(ink.backgroundColor, colors.raised);
    expect(ink.hoverColor, Color.alphaBlend(colors.fill, colors.raised));
    expect(ink.pressedColor, Color.alphaBlend(colors.fillHover, colors.raised));
    expect(find.byType(MInkWell), findsOneWidget);
    await tester.tap(find.text('action'));
    await tester.longPress(find.text('action'));
    expect((taps, holds), (1, 1));
    await tester.pumpAndSettle();
  });
}
