import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Widget _host(
  Widget field, {
  bool reduceMotion = false,
  double scale = 1,
  MuiDensity density = const MuiDensity.touch(),
}) => MuiTestApp(
  density: density,
  home: MScaffold(
    body: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduceMotion,
          textScaler: TextScaler.linear(scale),
        ),
        child: Center(child: SizedBox(width: 180, child: field)),
      ),
    ),
  ),
);

void main() {
  testWidgets(
    'suffix reserves width even when hidden and stays out of the value',
    (tester) async {
      final focus = FocusNode();
      final controller = TextEditingController();
      addTearDown(focus.dispose);
      addTearDown(controller.dispose);
      Future<void> pump({bool enabled = true, String? suffix = '.jpg'}) async {
        await tester.pumpWidget(
          _host(
            MField(
              controller: controller,
              focusNode: focus,
              enabled: enabled,
              suffixText: suffix,
              showClear: false,
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pump();
      final suffix = find.text('.jpg');
      final input = find.byType(EditableText);
      final width = tester.getSize(input).width;
      expect(suffix.hitTestable(), findsNothing);
      focus.requestFocus();
      await tester.pumpAndSettle();
      expect(suffix.hitTestable(), findsOneWidget);
      expect(tester.getSize(input).width, width);
      await tester.enterText(input, 'photo');
      focus.unfocus();
      await tester.pumpAndSettle();
      expect(suffix.hitTestable(), findsOneWidget);
      expect(controller.text, 'photo');
      await pump(enabled: false);
      expect(find.semantics.byLabel(RegExp(r'\.jpg')), findsOne);
      expect(tester.getSize(input).width, width);
      controller.clear();
      await tester.pumpAndSettle();
      expect(find.semantics.byLabel(RegExp(r'\.jpg')), findsNothing);
      expect(tester.getSize(input).width, width);
      await pump(suffix: null);
      expect(tester.getSize(input).width, greaterThan(width));
    },
  );

  testWidgets(
    'frame padding places the caret and accessory taps keep the selection',
    (tester) async {
      final controller = TextEditingController(text: 'diary');
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      var taps = 0;
      await tester.pumpWidget(
        _host(
          MField(
            controller: controller,
            focusNode: focus,
            leading: GestureDetector(
              onTap: () => taps++,
              child: const Icon(LucideIcons.search),
            ),
            contentPadding: const EdgeInsets.all(12),
            showClear: false,
          ),
        ),
      );
      final rect = tester.getRect(find.byType(MField));
      await tester.tapAt(rect.topRight + const Offset(-2, 2));
      await tester.pump();
      expect(focus.hasPrimaryFocus, isTrue);
      final caret = controller.selection;
      expect(caret.isCollapsed, isTrue);
      expect(caret.extentOffset, 5);
      await tester.tap(find.byIcon(LucideIcons.search));
      await tester.pump();
      expect(taps, 1);
      expect(focus.hasPrimaryFocus, isTrue);
      expect(controller.selection, caret);
      await tester.tapAt(Offset.zero, kind: PointerDeviceKind.mouse);
      await tester.pump();
      expect(focus.hasFocus, isFalse);
    },
  );

  testWidgets('a multiline hint fits inside the field at double text size', (
    tester,
  ) async {
    const hint = 'One\nTwo';
    await tester.pumpWidget(
      _host(const MField(hintText: hint, maxLines: 3), scale: 2),
    );
    final hintRect = tester.getRect(find.text(hint));
    final field = tester.getRect(find.byType(MField));
    final line = tester.getSize(find.byType(EditableText)).height;
    expect(hintRect.height, greaterThan(line));
    expect(field.contains(hintRect.topLeft), isTrue);
    expect(field.contains(hintRect.bottomRight), isTrue);
    await tester.enterText(find.byType(MField), 'A');
    await tester.pump();
    expect(find.text(hint), findsNothing);
  });

  testWidgets(
    'iOS long press keeps the magnifier while the caret follows the finger',
    (tester) async {
      final controller = TextEditingController(text: 'abc def ghi');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(MField(controller: controller, showClear: false)),
      );
      await tester.showKeyboard(find.byType(MField));
      await tester.pumpAndSettle();
      final render = tester
          .state<EditableTextState>(find.byType(EditableText))
          .renderEditable;
      final caret = render.getLocalRectForCaret(const TextPosition(offset: 2));
      final press = await tester.startGesture(
        render.localToGlobal(caret.center),
      );
      await tester.pump(const Duration(milliseconds: 700));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 200));
        final lens = tester.widget<RawMagnifier>(find.byType(RawMagnifier));
        expect(lens.decoration.opacity, 1);
        if (i < 3) await press.moveBy(const Offset(16, 0));
      }
      await press.up();
      await tester.pumpAndSettle();
      expect(find.byType(RawMagnifier), findsNothing);
      expect(controller.selection.baseOffset, greaterThan(2));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'touch selection shows magnifier and menu, handle drags extend the range',
    (tester) async {
      final controller = TextEditingController(text: 'abc def ghi');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(MField(controller: controller, showClear: false)),
      );
      final state = tester.state<EditableTextState>(find.byType(EditableText));
      await tester.showKeyboard(find.byType(MField));
      final render = state.renderEditable;
      final caret = render.getLocalRectForCaret(const TextPosition(offset: 2));
      final press = await tester.startGesture(
        render.localToGlobal(caret.center),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 30));
      await press.moveBy(const Offset(1, 0));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(RawMagnifier), findsOneWidget);
      await press.up();
      await tester.pumpAndSettle();
      expect(find.byType(RawMagnifier), findsNothing);
      expect(find.byType(MTextSelectionMenu), findsOneWidget);
      expect(controller.selection.textInside(controller.text), 'abc');
      final end = render
          .getEndpointsForSelection(controller.selection)
          .last
          .point;
      final drag = await tester.startGesture(
        render.localToGlobal(end + const Offset(0, 6)),
      );
      await drag.moveBy(const Offset(24, 0));
      await drag.moveBy(const Offset(32, 0));
      await drag.up();
      await tester.pumpAndSettle();
      expect(controller.selection.start, 0);
      expect(controller.selection.end, greaterThan(3));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'password toggle preserves input focus and masks clipboard actions',
    (tester) async {
      final focus = FocusNode();
      final controller = TextEditingController(text: 'password');
      addTearDown(focus.dispose);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(
          MField(controller: controller, focusNode: focus, obscureText: true),
        ),
      );
      await tester.showKeyboard(find.byType(MField));
      final state = tester.state<EditableTextState>(find.byType(EditableText));
      final labels = WidgetsLocalizations.of(state.context);
      state.userUpdateTextEditingValue(
        controller.value.copyWith(
          selection: const TextSelection(baseOffset: 0, extentOffset: 4),
        ),
        SelectionChangedCause.longPress,
      );
      state.showToolbar();
      await tester.pumpAndSettle();
      expect(find.byType(MTextSelectionMenu), findsOneWidget);
      expect(find.text(labels.copyButtonLabel), findsNothing);
      expect(find.text(labels.cutButtonLabel), findsNothing);
      await tester.tap(find.text(labels.selectAllButtonLabel));
      await tester.pump();
      expect(controller.selection.textInside(controller.text), 'password');
      await tester.tap(find.byIcon(LucideIcons.eyeOff));
      await tester.pump();
      expect(focus.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(tester.getSemantics(find.byType(EditableText)).value, 'password');
    },
  );

  testWidgets(
    'trailing buttons are reachable by keyboard and keep their own focus',
    (tester) async {
      final controller = TextEditingController(text: 'secret');
      final plain = TextEditingController(text: 'plain');
      addTearDown(controller.dispose);
      addTearDown(plain.dispose);
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              MField(controller: controller, obscureText: true),
              MField(controller: plain),
            ],
          ),
          density: const MuiDensity.pointer(),
        ),
      );
      await tester.showKeyboard(find.byType(MField).first);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(find.byIcon(LucideIcons.eye), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(plain.text, isEmpty);
      await tester.pumpAndSettle();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'another field button closes the open selection menu and still acts',
    (tester) async {
      final name = TextEditingController(text: 'abc def');
      final key = TextEditingController(text: 'secret');
      addTearDown(name.dispose);
      addTearDown(key.dispose);
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              MField(controller: name, showClear: false),
              const SizedBox(height: 160),
              MField(controller: key, obscureText: true),
            ],
          ),
        ),
      );
      await tester.longPress(find.byType(EditableText).first);
      await tester.pumpAndSettle();
      expect(find.byType(MTextSelectionMenu), findsOneWidget);
      await tester.tap(find.byIcon(LucideIcons.eyeOff));
      await tester.pumpAndSettle();
      expect(find.byType(MTextSelectionMenu), findsNothing);
      expect(find.byIcon(LucideIcons.eye), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets('desktop accessibility focus selects existing single-line text', (
    tester,
  ) async {
    final controller = TextEditingController(text: '09');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(MField(controller: controller, label: 'Hour')),
    );
    final node = find.semantics.byLabel('Hour').evaluate().single;
    node.owner!.performAction(node.id, SemanticsAction.focus);
    await tester.pump();
    expect(controller.selection.textInside(controller.text), '09');
    expect(tester.testTextInput.isVisible, isTrue);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('disabled external focus rejects taps, traversal and requests', (
    tester,
  ) async {
    final focus = FocusNode();
    final next = FocusNode();
    addTearDown(focus.dispose);
    addTearDown(next.dispose);
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: .min,
          children: [
            MField(focusNode: focus, enabled: false, label: 'Disabled'),
            MField(focusNode: next),
          ],
        ),
      ),
    );
    await tester.tap(find.byType(MField).first, warnIfMissed: false);
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasFocus, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);
    final node = find.semantics.byLabel('Disabled').evaluate().single;
    expect(
      node,
      isSemantics(
        isTextField: true,
        isEnabled: false,
        hasTapAction: false,
        hasFocusAction: false,
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(next.hasPrimaryFocus, isTrue);
  });

  testWidgets(
    'length limit runs after formatters and respects composing graphemes',
    (tester) async {
      const emoji = '👩‍👧';
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(
          MField(
            controller: controller,
            maxLength: 2,
            inputFormatters: [FilteringTextInputFormatter.deny('#')],
          ),
        ),
      );
      await tester.showKeyboard(find.byType(MField));
      await tester.enterText(find.byType(MField), '#${emoji}aZ');
      expect(controller.text, '${emoji}a');
      await tester.enterText(find.byType(MField), '');
      const composition = TextEditingValue(
        text: '$emoji拼音',
        selection: TextSelection.collapsed(offset: emoji.length + 2),
        composing: TextRange(start: emoji.length, end: emoji.length + 2),
      );
      tester.testTextInput.updateEditingValue(composition);
      await tester.pump();
      expect(
        controller.text,
        defaultTargetPlatform == TargetPlatform.android
            ? '$emoji拼'
            : composition.text,
      );
      tester.testTextInput.updateEditingValue(
        controller.value.copyWith(composing: TextRange.empty),
      );
      await tester.pump();
      expect(controller.text, '$emoji拼');
      expect(controller.value.composing, TextRange.empty);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('an external controller wins and its value survives losing it', (
    tester,
  ) async {
    final first = TextEditingController();
    final second = TextEditingController.fromValue(
      const TextEditingValue(
        text: 'other',
        selection: TextSelection.collapsed(offset: 3),
        composing: TextRange(start: 2, end: 5),
      ),
    );
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    final changes = <String>[];
    Future<void> bind(TextEditingController? controller) => tester.pumpWidget(
      _host(MField(controller: controller, onChanged: changes.add)),
    );
    await bind(null);
    await tester.showKeyboard(find.byType(MField));
    const draft = TextEditingValue(
      text: 'draft',
      selection: TextSelection(baseOffset: 1, extentOffset: 3),
      composing: TextRange(start: 1, end: 5),
    );
    tester.testTextInput.updateEditingValue(draft);
    await tester.pump();
    await bind(first);
    expect(
      tester
          .state<EditableTextState>(find.byType(EditableText))
          .currentTextEditingValue,
      TextEditingValue.empty,
    );
    final other = second.value;
    await bind(second);
    expect(
      tester
          .state<EditableTextState>(find.byType(EditableText))
          .currentTextEditingValue,
      other,
    );
    await bind(null);
    second.text = 'detached';
    first.clear();
    await tester.pump();
    expect(
      tester
          .state<EditableTextState>(find.byType(EditableText))
          .currentTextEditingValue,
      other,
    );
    expect(changes, ['draft']);
  });

  testWidgets(
    'multiline grows to its limit, then scrolls the last line into view',
    (tester) async {
      await tester.pumpWidget(
        _host(const MField(maxLines: 3, minHeight: 200, showClear: false)),
      );
      final input = find.byType(EditableText);
      final line = tester.getSize(input).height;
      await tester.enterText(input, '1\n2');
      await tester.pump();
      expect(tester.getSize(input).height, closeTo(line * 2, 1));
      await tester.enterText(input, '1\n2\n3\n4\n5');
      await tester.pumpAndSettle();
      expect(tester.getSize(input).height, closeTo(line * 3, 1));
      final scroll = tester
          .state<ScrollableState>(
            find.descendant(of: input, matching: find.byType(Scrollable)),
          )
          .position;
      expect(scroll.pixels, greaterThan(0));
      expect(scroll.pixels, scroll.maxScrollExtent);
    },
  );

  testWidgets('error preserves the focused line and baseline at 2x text size', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    Future<void> pump(String? error, double scale) => tester.pumpWidget(
      _host(
        Align(
          alignment: Alignment.topCenter,
          child: MField(
            focusNode: focus,
            label: 'Title',
            hintText: 'Draft',
            errorText: error,
          ),
        ),
        scale: scale,
      ),
    );
    final input = find.byType(EditableText);
    final frame = find.byType(TextSelectionGestureDetector);
    await pump(null, 1);
    final normal = tester.getSize(input).height;
    await pump(null, 2);
    await tester.enterText(input, 'Diary');
    await tester.pump();
    expect(tester.getSize(input).height, greaterThan(normal));
    final rect = tester.getRect(frame);
    final render = tester.state<EditableTextState>(input).renderEditable;
    double baseline() => render
        .localToGlobal(
          Offset(
            0,
            render.getDryBaseline(render.constraints, TextBaseline.alphabetic)!,
          ),
        )
        .dy;
    final before = baseline();
    await pump('Required', 2);
    expect(tester.getRect(frame), rect);
    expect(baseline(), before);
    expect(focus.hasPrimaryFocus, isTrue);
    expect(
      find.semantics.byLabel('Required').evaluate().single,
      isSemantics(isLiveRegion: true),
    );
    final editableNodes = find.semantics.byPredicate(
      (node) => node.flagsCollection.isTextField,
    );
    expect(
      editableNodes.evaluate().single,
      isSemantics(
        label: 'Title',
        value: 'Diary',
        isFocused: true,
        isEnabled: true,
      ),
    );
    expect(find.semantics.byLabel('Title'), findsOne);
  });

  testWidgets(
    'bounded multiline input scrolls and keeps editing when expanded',
    (tester) async {
      final controller = TextEditingController();
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      Future<void> pump(double height, bool expands) => tester.pumpWidget(
        _host(
          SizedBox(
            height: height,
            child: MField(
              controller: controller,
              focusNode: focus,
              maxLines: null,
              expands: expands,
              variant: .plain,
              showClear: false,
            ),
          ),
        ),
      );
      final input = find.byType(EditableText);
      await pump(64, false);
      await tester.enterText(input, '1\n2\n3\n4\n5\n6\n7');
      await tester.pumpAndSettle();
      expect(tester.getSize(input).height, 64);
      final scroll = tester
          .state<EditableTextState>(input)
          .renderEditable
          .offset;
      expect(scroll.pixels, greaterThan(0));
      await pump(300, true);
      await tester.pumpAndSettle();
      expect(tester.getSize(input).height, 300);
      expect(scroll.pixels, 0);
      expect(focus.hasPrimaryFocus, isTrue);
      expect(controller.selection.extentOffset, controller.text.length);
      await tester.testTextInput.receiveAction(TextInputAction.newline);
      tester.testTextInput.enterText('${controller.text}\n8');
      await tester.pump();
      expect(controller.text, '1\n2\n3\n4\n5\n6\n7\n8');
    },
  );

  testWidgets(
    'iOS floating cursor resets and typing resumes at the new caret',
    (tester) async {
      final controller = TextEditingController(text: 'abcdef');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(MField(controller: controller, showClear: false)),
      );
      final input = find.byType(EditableText);
      await tester.showKeyboard(input);
      final state = tester.state<EditableTextState>(input);
      controller.selection = const TextSelection.collapsed(offset: 0);
      await tester.pump();
      state.updateFloatingCursor(
        RawFloatingCursorPoint(
          state: FloatingCursorDragState.Start,
          offset: Offset.zero,
        ),
      );
      state.updateFloatingCursor(
        RawFloatingCursorPoint(
          state: FloatingCursorDragState.Update,
          offset: const Offset(36, 0),
        ),
      );
      await tester.pump();
      expect(state.renderEditable.floatingCursorOn, isTrue);
      state.updateFloatingCursor(
        RawFloatingCursorPoint(state: FloatingCursorDragState.End),
      );
      await tester.pumpAndSettle();
      expect(state.renderEditable.floatingCursorOn, isFalse);
      final offset = controller.selection.extentOffset;
      expect(offset, inInclusiveRange(1, 5));
      tester.testTextInput.updateEditingValue(
        controller.value.replaced(controller.selection, '!'),
      );
      await tester.pump();
      expect(controller.text, 'abcdef'.replaceRange(offset, offset, '!'));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'cursor stops ticking in a muted subtree and disappears on blur',
    (tester) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      Future<void> pump(bool enabled) => tester.pumpWidget(
        _host(
          TickerMode(
            enabled: enabled,
            child: MField(focusNode: focus),
          ),
        ),
      );
      await pump(true);
      await tester.showKeyboard(find.byType(MField));
      await pump(false);
      final render = tester
          .state<EditableTextState>(find.byType(EditableText))
          .renderEditable;
      final opacity = render.cursorColor!.a;
      await tester.pump(const Duration(milliseconds: 580));
      expect(render.cursorColor!.a, opacity);
      await pump(true);
      focus.unfocus();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 580));
      expect(render.showCursor.value, isFalse);
    },
  );

  testWidgets('reduced motion blinks without intermediate cursor opacity', (
    tester,
  ) async {
    for (final reduced in [false, true]) {
      await tester.pumpWidget(
        _host(
          MField(key: ValueKey(reduced), autofocus: true),
          reduceMotion: reduced,
        ),
      );
      await tester.pump();
      final render = tester
          .state<EditableTextState>(find.byType(EditableText))
          .renderEditable;
      await tester.pump(const Duration(milliseconds: 580));
      if (reduced) {
        expect(render.showCursor.value, isFalse);
        await tester.pump(const Duration(milliseconds: 500));
        expect(render.showCursor.value, isTrue);
      } else {
        expect(render.cursorColor!.a, closeTo(.5, .01));
      }
    }
  });

  testWidgets('desktop fields show selection handles only for touch', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'Work');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(MField(controller: controller, autofocus: true, showClear: false)),
    );
    await tester.pumpAndSettle();
    final finder = find.byType(EditableText);
    bool handles() => tester.widget<EditableText>(finder).showSelectionHandles;
    expect(controller.selection.isValid, isTrue);
    expect(handles(), isFalse);

    final render = tester.state<EditableTextState>(finder).renderEditable;
    final word = render.localToGlobal(
      render.getLocalRectForCaret(const TextPosition(offset: 2)).center,
    );
    Future<void> doubleTap(PointerDeviceKind kind) async {
      final gesture = await tester.startGesture(word, kind: kind);
      await tester.pump();
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.down(word);
      await tester.pump();
      await gesture.up();
      await gesture.removePointer();
      await tester.pump(const Duration(seconds: 1));
      expect(controller.selection.isCollapsed, isFalse);
    }

    await doubleTap(PointerDeviceKind.mouse);
    expect(handles(), isFalse);
    controller.selection = const TextSelection.collapsed(offset: 0);
    await tester.pump(const Duration(seconds: 1));
    await doubleTap(PointerDeviceKind.touch);
    expect(handles(), isTrue);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('double tap selects a word under the caret handle', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'abc def');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(MField(controller: controller, showClear: false)),
    );
    final render = tester
        .state<EditableTextState>(find.byType(EditableText))
        .renderEditable;
    final caret = render.getLocalRectForCaret(const TextPosition(offset: 5));
    final word = render.localToGlobal(caret.center);
    await tester.tapAt(word);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(word);
    await tester.pumpAndSettle();
    expect(controller.selection.textInside(controller.text), 'def');
  }, variant: TargetPlatformVariant.mobile());
}
