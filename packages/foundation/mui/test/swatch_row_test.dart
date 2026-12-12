import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets(
    'MSwatchRow syncs internal FocusNodes across swatch count changes',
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

      expect(nodes(), hasLength(3));
      // Grow swatch list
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

      // Shrink swatch list while an excess node holds focus — disposal is
      // deferred until after children detach cleanly.
      colors.value = kColorSwatches.take(2).toList();
      await tester.pumpAndSettle();
      expect(nodes(), hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MSwatchRow switches from internal to external focusNodes safely',
    (tester) async {
      final external = ValueNotifier<List<FocusNode>?>(null);
      final customNodes = List.generate(3, (_) => FocusNode());
      addTearDown(() {
        external.dispose();
        for (final node in customNodes) {
          node.dispose();
        }
      });
      await tester.pumpWidget(
        MuiTestApp(
          home: MScaffold(
            body: ValueListenableBuilder<List<FocusNode>?>(
              valueListenable: external,
              builder: (_, nodes, _) => MSwatchRow(
                swatches: kColorSwatches.take(3).toList(),
                selected: kColorSwatches.first,
                focusNodes: nodes,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      tester
          .widget<MInkWell>(find.byType(MInkWell).first)
          .focusNode!
          .requestFocus();
      await tester.pump();

      external.value = customNodes;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      customNodes[1].requestFocus();
      await tester.pumpAndSettle();
      expect(customNodes[1].hasPrimaryFocus, isTrue);
    },
  );

  testWidgets(
    'MSwatchRow supports external focusNodes with handleArrows: false',
    (tester) async {
      final external = List.generate(3, (_) => FocusNode());
      addTearDown(() {
        for (final node in external) {
          node.dispose();
        }
      });
      await tester.pumpWidget(
        MuiTestApp(
          home: MScaffold(
            body: MSwatchRow(
              swatches: kColorSwatches.take(3).toList(),
              selected: kColorSwatches.first,
              focusNodes: external,
              handleArrows: false,
              onSelected: (_) {},
            ),
          ),
        ),
      );
      external.first.requestFocus();
      await tester.pump();
      // With handleArrows: false, row does not swallow arrow keys.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(external.first.hasPrimaryFocus, isTrue);
    },
  );

  testWidgets(
    'MSwatchGrid aligns vertical keyboard navigation with rendered columns at 264px width',
    (tester) async {
      final swatches = List.generate(
        10,
        (i) => Color(0xFF203040 + i * 0x100804),
      );
      await tester.pumpWidget(
        MuiTestApp(
          home: MScaffold(
            body: Center(
              child: SizedBox(
                width: 264,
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

      final tiles = find.byType(MInkWell);
      expect(tiles, findsNWidgets(10));
      final firstRect = tester.getRect(tiles.at(0));
      final belowIndex = [for (var i = 1; i < 10; i++) i].firstWhere(
        (i) => (tester.getRect(tiles.at(i)).left - firstRect.left).abs() < 0.5,
      );
      expect(belowIndex, 5);

      final nodes = tester
          .widgetList<MInkWell>(tiles)
          .map((w) => w.focusNode!)
          .toList();
      nodes[0].requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(nodes[belowIndex].hasPrimaryFocus, isTrue);
    },
  );

  testWidgets(
    'MSwatchGrid lays out under unbounded width and scrolls under bounded height',
    (tester) async {
      final swatches = List.generate(
        18,
        (i) => Color(0xFF102030 + i * 0x0A0804),
      );
      await tester.pumpWidget(
        MuiTestApp(
          home: MScaffold(
            body: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: MSwatchGrid(
                swatches: swatches.take(4).toList(),
                selected: swatches.first,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(MInkWell), findsNWidgets(4));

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
      final grid = tester.widget<GridView>(find.byType(GridView));
      expect(grid.physics, isNull);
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
}
