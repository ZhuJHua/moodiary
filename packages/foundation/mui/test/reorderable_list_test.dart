import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  late ValueNotifier<List<int>> items;
  late List<(int, int)> moves;

  setUp(() {
    items = ValueNotifier([0, 1, 2]);
    moves = [];
    addTearDown(items.dispose);
  });

  Future<void> pumpList(WidgetTester tester, {bool pointer = false}) =>
      tester.pumpWidget(
        MuiTestApp(
          density: pointer
              ? const MuiDensity.pointer()
              : const MuiDensity.touch(),
          home: MScaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                height: 200,
                width: 240,
                child: ValueListenableBuilder(
                  valueListenable: items,
                  builder: (_, ids, _) => MReorderableList(
                    padding: EdgeInsets.zero,
                    itemIds: ids,
                    onReorderItem: (from, to) {
                      moves.add((from, to));
                      final next = [...ids];
                      next.insert(to, next.removeAt(from));
                      items.value = next;
                    },
                    itemBuilder: (_, index) => SizedBox(
                      height: 56,
                      child: Row(
                        children: [
                          Expanded(child: Text('Row ${ids[index]}')),
                          MReorderHandle(
                            index: index,
                            child: const Icon(LucideIcons.gripVertical),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  Future<TestGesture> longDrag(WidgetTester tester) async {
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Row 0')),
    );
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 10));
    for (var step = 0; step < 10; step++) {
      await gesture.moveBy(const Offset(0, 11));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    return gesture;
  }

  group('drag reorder', () {
    testWidgets('touch long-press drag commits the final index after drop', (
      tester,
    ) async {
      await pumpList(tester);
      final gesture = await longDrag(tester);
      expect(moves, isEmpty);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(moves, [(0, 2)]);
      expect(items.value, [1, 2, 0]);
    });

    testWidgets('mouse handle drags immediately and updates grab cursor', (
      tester,
    ) async {
      await pumpList(tester, pointer: true);
      final start = tester.getCenter(
        find.byIcon(LucideIcons.gripVertical).first,
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: start);
      await tester.pump();
      MouseCursor? cursor() =>
          tester.binding.mouseTracker.debugDeviceActiveCursor(1);
      expect(cursor(), SystemMouseCursors.grab);

      await mouse.down(start);
      await mouse.moveBy(const Offset(0, 26));
      await tester.pump();
      for (var step = 0; step < 8; step++) {
        await mouse.moveBy(const Offset(0, 11));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump();
      expect(cursor(), SystemMouseCursors.grabbing);

      await mouse.up();
      await tester.pumpAndSettle();
      expect(moves, [(0, 2)]);
    });

    testWidgets('cancelling an active drag restores order without committing', (
      tester,
    ) async {
      await pumpList(tester);
      final gesture = await longDrag(tester);
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(moves, isEmpty);
      expect(items.value, [0, 1, 2]);

      final drag2 = await longDrag(tester);
      items.value = [1, 0, 3];
      await tester.pump();
      await drag2.up();
      await tester.pumpAndSettle();
      expect(moves, isEmpty);
      expect(find.text('Row 3'), findsOneWidget);
    });
  });

  group('keyboard and semantics', () {
    testWidgets('Alt+arrow keys reorder items and retain focus', (
      tester,
    ) async {
      await pumpList(tester, pointer: true);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pumpAndSettle();
      expect(moves, [(0, 1), (1, 2)]);
      expect(items.value, [1, 2, 0]);
    });

    testWidgets('semantics exposes available localized move actions', (
      tester,
    ) async {
      await pumpList(tester);
      final labels = WidgetsLocalizations.of(
        tester.element(find.text('Row 1')),
      );
      int actionId(String label) => CustomSemanticsAction.getIdentifier(
        CustomSemanticsAction(label: label),
      );
      for (final (label, from, to) in [
        (labels.reorderItemUp, 1, 0),
        (labels.reorderItemDown, 0, 1),
        (labels.reorderItemToEnd, 1, 2),
        (labels.reorderItemToStart, 2, 0),
      ]) {
        final node = tester.getSemantics(find.text('Row 1'));
        expect(
          node.getSemanticsData().customSemanticsActionIds,
          unorderedEquals([
            if (from > 0) ...[
              actionId(labels.reorderItemUp),
              actionId(labels.reorderItemToStart),
            ],
            if (from < 2) ...[
              actionId(labels.reorderItemDown),
              actionId(labels.reorderItemToEnd),
            ],
          ]),
        );
        node.owner!.performAction(
          node.id,
          SemanticsAction.customAction,
          actionId(label),
        );
        await tester.pumpAndSettle();
        expect(moves.last, (from, to));
      }
    });
  });
}
