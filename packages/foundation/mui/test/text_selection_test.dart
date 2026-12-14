import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/components/text/selection_controls.dart';
import 'package:mui/testing.dart';

Widget _host(Widget child, {MuiDensity density = const MuiDensity.touch()}) =>
    MuiTestApp(density: density, home: child);

void main() {
  group('selection handles & area', () {
    testWidgets('dragging a handle extends selection in EditableText', (
      tester,
    ) async {
      final controller = TextEditingController(text: 'abcdefghijklmnop');
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        _host(
          Center(
            child: SizedBox(
              width: 500,
              child: EditableText(
                controller: controller,
                focusNode: focus,
                autofocus: true,
                style: const TextStyle(fontSize: 28),
                cursorColor: MColors.black,
                backgroundCursorColor: MColors.white,
                selectionControls: MTextSelectionControls(),
                showSelectionHandles: true,
              ),
            ),
          ),
        ),
      );
      final state = tester.state<EditableTextState>(find.byType(EditableText));
      const selection = TextSelection(baseOffset: 2, extentOffset: 6);
      state.userUpdateTextEditingValue(
        controller.value.copyWith(selection: selection),
        SelectionChangedCause.longPress,
      );
      await tester.pumpAndSettle();

      final render = state.renderEditable;
      final endpoint = render.getEndpointsForSelection(selection).last.point;
      final drag = await tester.startGesture(
        render.localToGlobal(endpoint + const Offset(0, 6)),
      );
      await drag.moveBy(const Offset(25, 0));
      await drag.moveBy(const Offset(56, 0));
      await drag.up();
      await tester.pump();
      expect(controller.selection.baseOffset, selection.baseOffset);
      expect(
        controller.selection.extentOffset,
        greaterThan(selection.extentOffset),
      );
    });

    testWidgets(
      'desktop MSelectionArea opens menu on right click without handles',
      (tester) async {
        await tester.pumpWidget(
          const MuiTestApp(
            platform: TargetPlatform.macOS,
            home: Center(child: MSelectionArea(child: Text('Alpha Beta'))),
          ),
        );
        await tester.tapAt(
          tester.getTopLeft(find.text('Alpha Beta')) + const Offset(4, 4),
          buttons: kSecondaryButton,
          kind: .mouse,
        );
        await tester.pumpAndSettle();
        expect(find.byType(MTextSelectionMenu), findsOneWidget);
        final region = tester.widget<SelectableRegion>(
          find.byType(SelectableRegion),
        );
        expect(region.selectionControls.getHandleSize(20), Size.zero);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );
  });

  group('MTextSelectionMenu', () {
    testWidgets('buttonItems supplies fallback labels and runs callbacks', (
      tester,
    ) async {
      var calls = 0;
      Future<void> show(List<ContextMenuButtonItem> buttons) =>
          tester.pumpWidget(
            _host(
              Builder(
                builder: (context) => MTextSelectionMenu.buttonItems(
                  context,
                  anchors: const TextSelectionToolbarAnchors(
                    primaryAnchor: Offset(100, 100),
                  ),
                  buttons: buttons,
                  groupId: EditableText,
                  onDismiss: () {},
                ),
              ),
            ),
          );

      await show([]);
      expect(find.byType(MInkWell), findsNothing);
      await show([
        ContextMenuButtonItem(
          kind: .cut,
          label: 'Trim',
          onPressed: () => calls++,
        ),
        const ContextMenuButtonItem(kind: .copy, label: '', onPressed: null),
        const ContextMenuButtonItem(kind: .delete, onPressed: null),
        const ContextMenuButtonItem(label: 'Extension', onPressed: null),
        const ContextMenuButtonItem(onPressed: null),
      ]);
      await tester.pumpAndSettle();

      for (final label in ['Trim', 'Copy', 'Delete', 'Extension']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.byType(MInkWell), findsNWidgets(4));
      await tester.tap(find.text('Trim'));
      expect(calls, 1);
    });

    testWidgets(
      'touch menu flips below near top edge and scrolls to overflowing items',
      (tester) async {
        var selected = -1;
        Future<void> show(double top) async {
          await tester.pumpWidget(
            _host(
              MTextSelectionMenu(
                anchorAbove: Offset(400, top),
                anchorBelow: Offset(400, top + 32),
                onDismiss: () {},
                items: [
                  for (var i = 0; i < 25; i++)
                    (LucideIcons.copy, 'Item $i', () => selected = i),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        await show(200);
        expect(
          tester.getBottomLeft(find.byType(SingleChildScrollView)).dy,
          lessThan(200),
        );
        await show(20);
        expect(
          tester.getTopLeft(find.byType(SingleChildScrollView)).dy,
          greaterThan(52),
        );
        await tester.drag(
          find.byType(SingleChildScrollView),
          const Offset(-1800, 0),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Item 24'));
        expect(selected, 24);
      },
    );

    testWidgets(
      'pointer menu navigates by keyboard, passes outside taps, and keeps field focus',
      (tester) async {
        final controller = TextEditingController(text: 'hello world');
        final focus = FocusNode();
        final visible = ValueNotifier(true);
        addTearDown(controller.dispose);
        addTearDown(focus.dispose);
        addTearDown(visible.dispose);
        final invoked = <String>[];
        var outsideTapped = false;

        await tester.pumpWidget(
          _host(
            Stack(
              children: [
                EditableText(
                  controller: controller,
                  focusNode: focus,
                  autofocus: true,
                  style: const TextStyle(fontSize: 16),
                  cursorColor: MColors.black,
                  backgroundCursorColor: MColors.white,
                ),
                Align(
                  alignment: Alignment.bottomRight,
                  child: GestureDetector(
                    onTap: () => outsideTapped = true,
                    child: const Text('Outside'),
                  ),
                ),
                ValueListenableBuilder(
                  valueListenable: visible,
                  builder: (_, shown, _) => shown
                      ? MTextSelectionMenu(
                          anchorAbove: const Offset(100, 120),
                          items: [
                            (LucideIcons.scissors, 'Cut', null),
                            (
                              LucideIcons.copy,
                              'Copy',
                              () => invoked.add('Copy'),
                            ),
                            (
                              LucideIcons.clipboardPaste,
                              'Paste',
                              () => invoked.add('Paste'),
                            ),
                          ],
                          onDismiss: () => visible.value = false,
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
            density: const MuiDensity.pointer(),
          ),
        );
        await tester.pump();
        expect(focus.hasPrimaryFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(invoked, isEmpty);

        // ArrowDown skips disabled 'Cut'.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(invoked, ['Paste']);
        expect(focus.hasPrimaryFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.home);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(invoked, ['Paste', 'Copy']);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        expect(find.text('Copy'), findsNothing);
        expect(focus.hasPrimaryFocus, isTrue);

        visible.value = true;
        await tester.pump();
        await tester.tap(find.text('Outside'));
        await tester.pump();
        expect(find.text('Copy'), findsNothing);
        expect(outsideTapped, isTrue);
      },
    );
  });
}
