import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  group('MSwatchRow', () {
    testWidgets(
      'navigates with arrows, selects on Enter, and syncs focus nodes on resize',
      (tester) async {
        final colors = ValueNotifier<List<Color>>(
          kColorSwatches.take(3).toList(),
        );
        addTearDown(colors.dispose);
        Color? picked;
        await tester.pumpWidget(
          MuiTestApp(
            home: MScaffold(
              body: ValueListenableBuilder<List<Color>>(
                valueListenable: colors,
                builder: (_, swatches, _) => MSwatchRow(
                  swatches: swatches,
                  selected: swatches.first,
                  onSelected: (c) => picked = c,
                ),
              ),
            ),
          ),
        );
        List<FocusNode> nodes() => tester
            .widgetList<MInkWell>(find.byType(MInkWell))
            .map((w) => w.focusNode!)
            .toList();

        colors.value = kColorSwatches.take(6).toList();
        await tester.pump();
        expect(nodes(), hasLength(6));

        nodes()[4].requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(nodes()[5].hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        expect(picked, kColorSwatches[5]);

        colors.value = kColorSwatches.take(2).toList();
        await tester.pumpAndSettle();
        expect(nodes(), hasLength(2));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('MSwatchGrid', () {
    testWidgets('selection ring only outlines the selected swatch', (
      tester,
    ) async {
      await tester.pumpWidget(
        MuiTestApp(
          home: Center(
            child: SizedBox(
              width: 98,
              child: MSwatchGrid(
                swatches: kCategoryPalette.take(2).toList(),
                selected: kCategoryPalette.first,
                selectionRing: true,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      final boxes = tester.widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(MSwatchGrid),
          matching: find.byType(DecoratedBox),
        ),
      );
      final sides = [
        for (final box in boxes)
          if (box.decoration
              case ShapeDecoration(
                :final color,
                shape: RoundedSuperellipseBorder(:final side),
              )
              when kCategoryPalette.contains(color))
            side,
      ];
      expect(sides.first.width, 2);
      expect(sides.last, BorderSide.none);
    });
    testWidgets(
      'aligns vertical arrow navigation with rendered columns and scrolls when bounded',
      (tester) async {
        final swatches = List.generate(
          18,
          (i) => Color(0xFF203040 + i * 0x100804),
        );
        await tester.pumpWidget(
          MuiTestApp(
            home: MScaffold(
              body: Center(
                child: SizedBox(
                  width: 264,
                  child: MSwatchGrid(
                    swatches: swatches.take(10).toList(),
                    selected: swatches.first,
                    onSelected: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );

        final tiles = find.byType(MInkWell);
        final firstRect = tester.getRect(tiles.at(0));
        final belowIndex = [for (var i = 1; i < 10; i++) i].firstWhere(
          (i) => (tester.getRect(tiles.at(i)).left - firstRect.left).abs() < .5,
        );
        final nodes = tester
            .widgetList<MInkWell>(tiles)
            .map((w) => w.focusNode!)
            .toList();
        nodes[0].requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        expect(nodes[belowIndex].hasPrimaryFocus, isTrue);

        await tester.pumpWidget(
          MuiTestApp(
            home: MScaffold(
              body: Center(
                child: SizedBox(
                  width: 200,
                  height: 60,
                  child: MSwatchGrid(
                    swatches: swatches,
                    selected: swatches.first,
                    onSelected: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );
        final position = tester
            .state<ScrollableState>(
              find.descendant(
                of: find.byType(MSwatchGrid),
                matching: find.byType(Scrollable),
              ),
            )
            .position;
        expect(position.maxScrollExtent, greaterThan(0));
      },
    );
  });
}
