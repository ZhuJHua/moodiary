import 'package:flutter/foundation.dart';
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

// Exercise framework dispatch alone. The macOS test keyboard otherwise sends
// cancelOperation: for every unhandled Escape, even during simulated preedit.
Future<bool> _hardwareKey(LogicalKeyboardKey key) async {
  final handled = await KeyEventSimulator.simulateKeyDownEvent(key);
  await KeyEventSimulator.simulateKeyUpEvent(key);
  return handled;
}

void main() {
  for (final overlay in ['sheet', 'popover', 'alert']) {
    testWidgets('$overlay leaves dismissal to the composing editor', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MuiTestApp(home: Center(child: Text('Anchor'))),
      );
      final anchor = tester.element(find.text('Anchor'));
      const field = MField();
      switch (overlay) {
        case 'sheet':
          MSheet.show<void>(anchor, builder: (_) => field);
        case 'popover':
          MPopover.show<void>(
            anchor,
            anchor: .widget(anchor),
            builder: (_) => field,
          );
        case 'alert':
          MAlert.show<void>(
            anchor,
            content: field,
            actions: const [MAction(label: 'Close')],
          );
      }
      await tester.pumpAndSettle();
      await tester.showKeyboard(find.byType(EditableText));
      tester.testTextInput.updateEditingValue(_editing);
      await tester.pump();
      expect(await _hardwareKey(LogicalKeyboardKey.escape), isFalse);
      await tester.pumpAndSettle();
      expect(find.byType(EditableText), findsOneWidget);
      if (overlay == 'alert' && defaultTargetPlatform == TargetPlatform.macOS) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
        expect(await _hardwareKey(LogicalKeyboardKey.period), isTrue);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      } else {
        tester.testTextInput.updateEditingValue(
          _editing.copyWith(composing: TextRange.empty),
        );
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      }
      await tester.pumpAndSettle();
      expect(find.byType(EditableText), findsNothing);
    }, variant: _desktop);
  }

  testWidgets('menu panel leaves candidate keys to the composing editor', (
    tester,
  ) async {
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
      LogicalKeyboardKey.numpadEnter,
      LogicalKeyboardKey.tab,
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.backspace,
      LogicalKeyboardKey.delete,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.home,
      LogicalKeyboardKey.end,
      LogicalKeyboardKey.pageUp,
      LogicalKeyboardKey.pageDown,
    ]) {
      expect(await _hardwareKey(key), isFalse, reason: key.keyLabel);
    }
    expect(menu.isOpen, isTrue);
    expect(
      tester
          .state<EditableTextState>(find.byType(EditableText))
          .textEditingValue,
      _editing,
    );
    tester.testTextInput.updateEditingValue(
      _editing.copyWith(composing: TextRange.empty),
    );
    expect(await _hardwareKey(LogicalKeyboardKey.escape), isTrue);
    expect(menu.isOpen, isFalse);
  }, variant: _desktop);

  testWidgets(
    'custom input scope checks live composition before ancestor shortcuts',
    (tester) async {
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
    },
    variant: _desktop,
  );

  testWidgets(
    'Windows delivers ordinary Escape to a dismissible sheet during composition',
    (tester) async {
      await tester.pumpWidget(const MuiTestApp(home: Text('Anchor')));
      MSheet.show<void>(
        tester.element(find.text('Anchor')),
        builder: (_) => const MField(),
      );
      await tester.pumpAndSettle();
      await tester.showKeyboard(find.byType(EditableText));
      tester.testTextInput.updateEditingValue(_editing);
      expect(await _hardwareKey(LogicalKeyboardKey.escape), isTrue);
      await tester.pumpAndSettle();
      expect(find.byType(MField), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets('MField pastes clipboard text during composition', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') return {'text': ' pasted'};
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MuiTestApp(home: MField(controller: controller)));
    await tester.showKeyboard(find.byType(EditableText));
    tester.testTextInput.updateEditingValue(_editing);
    await tester.pump();
    expect(controller.value.composing, _editing.composing);
    final modifier = defaultTargetPlatform == TargetPlatform.macOS
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(modifier);
    expect(await _hardwareKey(LogicalKeyboardKey.keyV), isTrue);
    await tester.sendKeyUpEvent(modifier);
    await tester.pump();
    expect(controller.text, 'ni pasted');
  }, variant: _desktop);

  testWidgets('Enter reaches the IME before field submission', (tester) async {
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
    expect(await _hardwareKey(LogicalKeyboardKey.enter), isFalse);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(submitted, ['ni']);
  }, variant: _desktop);

  testWidgets('time field commits keyboard edits after composition', (
    tester,
  ) async {
    await tester.pumpWidget(
      MuiTestApp(
        density: const MuiDensity.pointer(),
        home: MTimeWheel(hour: 8, minute: 30, onChanged: (_, _) {}),
      ),
    );
    final field = find.byType(EditableText).first;
    await tester.showKeyboard(field);
    const value = TextEditingValue(
      text: '3',
      selection: TextSelection.collapsed(offset: 1),
      composing: TextRange(start: 0, end: 1),
    );
    tester.testTextInput.updateEditingValue(value);
    await tester.pump();
    expect(await _hardwareKey(LogicalKeyboardKey.enter), isFalse);
    expect(tester.state<EditableTextState>(field).textEditingValue, value);
    tester.testTextInput.updateEditingValue(
      value.copyWith(composing: TextRange.empty),
    );
    await tester.pump();
    expect(await _hardwareKey(LogicalKeyboardKey.enter), isTrue);
    expect(tester.state<EditableTextState>(field).textEditingValue.text, '03');
  }, variant: _desktop);
}
