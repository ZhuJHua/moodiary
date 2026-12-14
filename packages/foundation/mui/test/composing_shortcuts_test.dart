import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

const _editing = TextEditingValue(
  text: 'ni',
  selection: TextSelection.collapsed(offset: 2),
  composing: TextRange(start: 0, end: 2),
);

const _desktop = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.linux,
});

// Exercise framework dispatch alone; the macOS test keyboard otherwise sends
// cancelOperation: for every unhandled Escape, even during simulated preedit.
Future<bool> _hardwareKey(LogicalKeyboardKey key) async {
  final handled = await KeyEventSimulator.simulateKeyDownEvent(key);
  await KeyEventSimulator.simulateKeyUpEvent(key);
  return handled;
}

void main() {
  testWidgets('dismissible overlay leaves Escape to a composing editor', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MuiTestApp(home: Center(child: Text('Anchor'))),
    );
    MSheet.show<void>(
      tester.element(find.text('Anchor')),
      builder: (_) => const MField(),
    );
    await tester.pumpAndSettle();
    await tester.showKeyboard(find.byType(EditableText));
    tester.testTextInput.updateEditingValue(_editing);
    await tester.pump();

    expect(await _hardwareKey(LogicalKeyboardKey.escape), isFalse);
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsOneWidget);

    tester.testTextInput.updateEditingValue(
      _editing.copyWith(composing: TextRange.empty),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsNothing);
  }, variant: _desktop);

  testWidgets(
    'menu panel leaves navigation and confirm keys to the composing editor',
    (tester) async {
      final menu = MMenuPanelController();
      await tester.pumpWidget(
        MuiTestApp(
          home: RawMenuAnchor(
            controller: menu,
            overlayBuilder: (_, _) => Align(
              alignment: Alignment.topRight,
              child: MMenu.panel<int>(
                controller: menu,
                entries: const [MMenuEntry(value: 1, label: 'Choose')],
                selected: 1,
              ),
            ),
            child: Focus(
              canRequestFocus: false,
              onKeyEvent: (_, event) => menu.handleKey(event),
              child: const MField(),
            ),
          ),
        ),
      );
      await tester.showKeyboard(find.byType(EditableText));
      menu.open();
      await tester.pump();
      tester.testTextInput.updateEditingValue(_editing);

      for (final key in [
        LogicalKeyboardKey.escape,
        LogicalKeyboardKey.enter,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.space,
      ]) {
        expect(await _hardwareKey(key), isFalse, reason: key.keyLabel);
      }
      expect(menu.isOpen, isTrue);

      tester.testTextInput.updateEditingValue(
        _editing.copyWith(composing: TextRange.empty),
      );
      expect(await _hardwareKey(LogicalKeyboardKey.escape), isTrue);
      expect(menu.isOpen, isFalse);
    },
    variant: _desktop,
  );

  testWidgets('MComposingScope gates ancestor shortcuts while composing', (
    tester,
  ) async {
    final controller = TextEditingController();
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    var moves = 0;
    await tester.pumpWidget(
      MuiTestApp(
        home: CallbackShortcuts(
          bindings: {
            const SingleActivator(
              LogicalKeyboardKey.arrowDown,
              alt: true,
              shift: true,
            ): () =>
                moves++,
          },
          child: MComposingScope(
            isComposing: () {
              final range = controller.value.composing;
              return range.isValid && !range.isCollapsed;
            },
            child: EditableText(
              controller: controller,
              focusNode: focus,
              style: const TextStyle(),
              cursorColor: const Color(0xff000000),
              backgroundCursorColor: const Color(0xffffffff),
            ),
          ),
        ),
      ),
    );
    await tester.showKeyboard(find.byType(EditableText));
    tester.testTextInput.updateEditingValue(_editing);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    expect(await _hardwareKey(LogicalKeyboardKey.arrowDown), isFalse);
    expect(moves, 0);

    controller.clearComposing();
    expect(await _hardwareKey(LogicalKeyboardKey.arrowDown), isTrue);
    expect(moves, 1);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
  }, variant: _desktop);

  testWidgets(
    'MField submits only via IME action, not raw Enter during composition',
    (tester) async {
      final submitted = <String>[];
      await tester.pumpWidget(
        MuiTestApp(home: MField(onSubmitted: submitted.add)),
      );
      await tester.showKeyboard(find.byType(EditableText));
      tester.testTextInput.updateEditingValue(_editing);
      await tester.pump();
      expect(await _hardwareKey(LogicalKeyboardKey.enter), isFalse);
      expect(submitted, isEmpty);

      tester.testTextInput.updateEditingValue(
        _editing.copyWith(composing: TextRange.empty),
      );
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      expect(submitted, ['ni']);
    },
    variant: _desktop,
  );
}
