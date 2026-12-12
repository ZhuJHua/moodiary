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
                  builder: (context, ids, _) => MReorderableList(
                    padding: EdgeInsets.zero,
                    itemIds: ids,
                    onReorderItem: (from, to) {
                      moves.add((from, to));
                      final next = [...ids];
                      next.insert(to, next.removeAt(from));
                      items.value = next;
                    },
                    itemBuilder: (context, index) => SizedBox(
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
    final start = tester.getCenter(find.text('Row 0'));
    final gesture = await tester.startGesture(start);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 10));
    for (var step = 0; step < 10; step++) {
      await gesture.moveBy(const Offset(0, 11));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    return gesture;
  }

  testWidgets('touch long press commits the final index after drop', (
    tester,
  ) async {
    await pumpList(tester);
    final gesture = await longDrag(tester);
    final proxy = tester.element(find.text('Row 0'));
    expect(
      DefaultTextStyle.of(proxy).style,
      proxy.theme.typography.bodyMedium.text,
    );
    expect(proxy.findAncestorWidgetOfExactType<MScaffold>(), isNull);
    expect(moves, isEmpty);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(moves, [(0, 2)]);
  });

  testWidgets('mouse handle drags immediately and changes cursor', (
    tester,
  ) async {
    await pumpList(tester, pointer: true);
    final start = tester.getCenter(find.byIcon(LucideIcons.gripVertical).first);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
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
    await mouse.removePointer();
  });

  testWidgets('semantics exposes each available localized move once', (
    tester,
  ) async {
    await pumpList(tester);
    final labels = WidgetsLocalizations.of(tester.element(find.text('Row 1')));
    final actions = [
      labels.reorderItemUp,
      labels.reorderItemDown,
      labels.reorderItemToStart,
      labels.reorderItemToEnd,
    ];
    int actionId(String label) => CustomSemanticsAction.getIdentifier(
      CustomSemanticsAction(label: label),
    );
    for (final (label, from, to) in [
      (actions[0], 1, 0),
      (actions[1], 0, 1),
      (actions[3], 1, 2),
      (actions[2], 2, 0),
    ]) {
      final node = tester.getSemantics(find.text('Row 1'));
      expect(
        node.getSemanticsData().customSemanticsActionIds,
        unorderedEquals([
          if (from > 0) ...[actionId(actions[0]), actionId(actions[2])],
          if (from < 2) ...[actionId(actions[1]), actionId(actions[3])],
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

  testWidgets('keyboard moves retain focus on the moved row', (tester) async {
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
  });

  testWidgets('a second key before the rebuild never moves another row', (
    tester,
  ) async {
    await pumpList(tester, pointer: true);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(items.value, [1, 0, 2]);
  });

  testWidgets('a moved row survives a drag cancelled by new data', (
    tester,
  ) async {
    items.value = [1, 0, 2];
    await pumpList(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    moves.clear();
    final gesture = await longDrag(tester);
    items.value = [2, 1, 0];
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(moves, isEmpty);
  });

  for (final action in ['replace', 'unmount', 'cancel']) {
    testWidgets('active drag is discarded on $action', (tester) async {
      await pumpList(tester);
      final gesture = await longDrag(tester);
      switch (action) {
        case 'replace':
          items.value = [1, 0, 3];
        case 'unmount':
          await tester.pumpWidget(const SizedBox());
        case 'cancel':
          await gesture.cancel();
      }
      await tester.pump();
      if (action != 'cancel') await gesture.up();
      await tester.pumpAndSettle();
      expect(moves, isEmpty);
      if (action == 'replace') expect(find.text('Row 3'), findsOneWidget);
    });
  }

  testWidgets(
    'holding the dragged row at the edge scrolls beyond the viewport',
    (tester) async {
      items.value = List.generate(30, (index) => index);
      await pumpList(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Row 0')),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 10));
      await gesture.moveTo(const Offset(60, 199));
      for (var tick = 0; tick < 20; tick++) {
        await tester.pump(const Duration(milliseconds: 80));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(moves.single.$1, 0);
      expect(moves.single.$2, greaterThan(3));
    },
  );

  testWidgets('focus ring shows on keyboard focus and hides on tap', (
    tester,
  ) async {
    await pumpList(tester, pointer: true);
    RoundedSuperellipseBorder ringShape() =>
        (tester
                        .widget<DecoratedBox>(
                          find
                              .ancestor(
                                of: find.text('Row 0'),
                                matching: find.byType(DecoratedBox),
                              )
                              .first,
                        )
                        .decoration
                    as ShapeDecoration)
                .shape
            as RoundedSuperellipseBorder;

    final theme = tester.element(find.text('Row 0')).theme;
    expect(ringShape().side, BorderSide.none);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(
      ringShape().side,
      BorderSide(color: theme.colors.focus, width: theme.borders.focusRing),
    );

    await tester.tap(find.text('Row 0'));
    await tester.pump();
    expect(ringShape().side, BorderSide.none);
  });

  testWidgets('focus ring and drag proxy use theme containerRadius(.group)', (
    tester,
  ) async {
    await tester.pumpWidget(
      MuiTestApp(
        theme: buildMuiTheme(
          brightness: Brightness.light,
          radii: const MuiRadii(lg: 20),
        ),
        home: MScaffold(
          body: SizedBox(
            height: 200,
            width: 240,
            child: MReorderableList(
              padding: EdgeInsets.zero,
              itemIds: const [0, 1],
              onReorderItem: (_, _) {},
              itemBuilder: (_, index) =>
                  SizedBox(height: 56, child: Text('Item $index')),
            ),
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final rowShape =
        (tester
                        .widget<DecoratedBox>(
                          find
                              .ancestor(
                                of: find.text('Item 0'),
                                matching: find.byType(DecoratedBox),
                              )
                              .first,
                        )
                        .decoration
                    as ShapeDecoration)
                .shape
            as RoundedSuperellipseBorder;
    expect(rowShape.borderRadius, BorderRadius.circular(20));

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Item 0')),
    );
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await gesture.moveBy(const Offset(0, 20));
    await tester.pump();
    final proxyShape =
        (tester
                        .widget<DecoratedBox>(
                          find
                              .ancestor(
                                of: find.text('Item 0'),
                                matching: find.byType(DecoratedBox),
                              )
                              .first,
                        )
                        .decoration
                    as ShapeDecoration)
                .shape
            as RoundedSuperellipseBorder;
    expect(proxyShape.borderRadius, BorderRadius.circular(20));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'removing item during pending long-press drag does not crash or drag wrong item',
    (tester) async {
      await pumpList(tester);
      // Start pressing on Row 2 (index 2), wait half of long press timeout
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Row 2')),
      );
      await tester.pump(kLongPressTimeout ~/ 2);
      // Shrink list while long-press is still pending
      items.value = [0];
      await tester.pump();
      // Finish waiting past kLongPressTimeout
      await tester.pump(kLongPressTimeout);
      await gesture.moveBy(const Offset(0, -60));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(moves, isEmpty);
    },
  );

  testWidgets(
    'reordering items during pending long-press drag does not drag wrong item',
    (tester) async {
      await pumpList(tester);
      // Start pressing on Row 0 (index 0)
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Row 0')),
      );
      await tester.pump(kLongPressTimeout ~/ 2);
      // Reorder list while long-press is pending
      items.value = [2, 1, 0];
      await tester.pump();
      // Finish waiting past kLongPressTimeout and drag
      await tester.pump(kLongPressTimeout);
      await gesture.moveBy(const Offset(0, 110));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(moves, isEmpty);
    },
  );
}
