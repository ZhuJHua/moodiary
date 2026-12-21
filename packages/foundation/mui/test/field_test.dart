import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Widget _host(Widget field, {MuiDensity density = const MuiDensity.touch()}) =>
    MuiTestApp(
      density: density,
      home: MScaffold(
        body: Center(child: SizedBox(width: 180, child: field)),
      ),
    );

void main() {
  group('editing and clear', () {
    testWidgets(
      'enters text, clears while keeping focus/IME, and hides clear when readOnly, disabled, or showClear is false',
      (tester) async {
        final controller = TextEditingController();
        final focus = FocusNode();
        final changes = <String>[];
        addTearDown(controller.dispose);
        addTearDown(focus.dispose);

        await tester.pumpWidget(
          _host(
            MField(
              controller: controller,
              focusNode: focus,
              label: 'Server URL',
              hintText: 'https://...',
              onChanged: changes.add,
            ),
          ),
        );
        expect(find.text('Server URL'), findsOneWidget);
        expect(find.byIcon(LucideIcons.x), findsNothing);

        await tester.enterText(
          find.byType(EditableText),
          'https://dav.example.com',
        );
        await tester.pump();
        expect(find.byIcon(LucideIcons.x), findsOneWidget);

        await tester.tap(find.byIcon(LucideIcons.x));
        await tester.pump();
        expect(controller.text, isEmpty);
        expect(changes, ['https://dav.example.com', '']);
        expect(focus.hasPrimaryFocus, isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
        expect(find.byIcon(LucideIcons.x), findsNothing);
        expect(find.text('https://...'), findsOneWidget);

        controller.text = 'value';
        for (final field in [
          MField(controller: controller, showClear: false),
          MField(controller: controller, enabled: false),
          MField(controller: controller, readOnly: true),
        ]) {
          await tester.pumpWidget(_host(field));
          expect(find.byIcon(LucideIcons.x), findsNothing);
        }
      },
    );

    testWidgets(
      'enforces maxLength after inputFormatters and respects composing graphemes',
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
  });

  group('password', () {
    testWidgets(
      'obscures semantics, masks Copy/Cut, toggles visibility without losing focus, and stays single-line',
      (tester) async {
        final focus = FocusNode();
        final controller = TextEditingController(text: 'password');
        addTearDown(focus.dispose);
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _host(
            SizedBox(
              height: 160,
              child: MField(
                controller: controller,
                focusNode: focus,
                maxLines: null,
                expands: true,
                obscureText: true,
              ),
            ),
          ),
        );
        expect(find.byIcon(LucideIcons.x), findsNothing);
        expect(find.byIcon(LucideIcons.eyeOff), findsOneWidget);
        expect(
          tester.getSemantics(find.byType(EditableText)),
          isSemantics(isMultiline: false, isObscured: true, value: '••••••••'),
        );

        await tester.showKeyboard(find.byType(MField));
        final state = tester.state<EditableTextState>(
          find.byType(EditableText),
        );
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
        expect(
          tester.getSemantics(find.byType(EditableText)),
          isSemantics(isObscured: false, value: 'password'),
        );
      },
    );
  });

  group('validation and accessories', () {
    testWidgets(
      'errorText announces live region while preserving focus and field frame',
      (tester) async {
        final focus = FocusNode();
        addTearDown(focus.dispose);
        Future<void> pump(String? error) => tester.pumpWidget(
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
          ),
        );

        final input = find.byType(EditableText);
        final frame = find.byType(TextSelectionGestureDetector);
        await pump(null);
        await tester.enterText(input, 'Diary');
        await tester.pump();
        final rect = tester.getRect(frame);

        await pump('Required');
        expect(tester.getRect(frame), rect);
        expect(focus.hasPrimaryFocus, isTrue);
        expect(
          find.semantics.byLabel('Required').evaluate().single,
          isSemantics(isLiveRegion: true),
        );
        final editableNode = find.semantics
            .byPredicate((node) => node.flagsCollection.isTextField)
            .evaluate()
            .single;
        expect(
          editableNode,
          isSemantics(
            label: 'Title',
            value: 'Diary',
            isFocused: true,
            isEnabled: true,
          ),
        );
      },
    );

    testWidgets(
      'suffixText appears on focus or non-empty text without entering controller text',
      (tester) async {
        final focus = FocusNode();
        final controller = TextEditingController();
        addTearDown(focus.dispose);
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          _host(
            MField(
              controller: controller,
              focusNode: focus,
              suffixText: '.jpg',
              showClear: false,
            ),
          ),
        );
        final suffix = find.text('.jpg');
        expect(suffix.hitTestable(), findsNothing);

        focus.requestFocus();
        await tester.pumpAndSettle();
        expect(suffix.hitTestable(), findsOneWidget);

        await tester.enterText(find.byType(EditableText), 'photo');
        focus.unfocus();
        await tester.pumpAndSettle();
        expect(suffix.hitTestable(), findsOneWidget);
        expect(controller.text, 'photo');
      },
    );
  });

  group('multiline', () {
    testWidgets(
      'multiline Enter ignores composition, Shift replaces selection, Enter submits once',
      (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        final sent = <String>[];
        final changes = <String>[];
        await tester.pumpWidget(
          _host(
            MField(
              controller: controller,
              maxLines: 5,
              autofocus: true,
              submitOnEnter: true,
              onSubmitted: sent.add,
              onChanged: changes.add,
            ),
            density: const MuiDensity.pointer(),
          ),
        );
        await tester.pumpAndSettle();
        controller.value = const TextEditingValue(
          text: 'ni',
          selection: TextSelection.collapsed(offset: 2),
          composing: TextRange(start: 0, end: 2),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        expect(sent, isEmpty);
        expect(controller.text, 'ni');
        controller.value = const TextEditingValue(
          text: 'A B',
          selection: TextSelection(baseOffset: 1, extentOffset: 2),
        );
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        expect(changes, ['A\nB']);
        expect(controller.selection, const TextSelection.collapsed(offset: 2));
        await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
        expect(sent, ['A\nB']);
        expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .focusNode
              .hasFocus,
          isTrue,
        );
      },
    );

    testWidgets(
      'grows up to maxLines, scrolls overflow, and supports expands',
      (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          _host(
            MField(
              controller: controller,
              maxLines: 3,
              minHeight: 200,
              showClear: false,
            ),
          ),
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

        await tester.pumpWidget(
          _host(
            SizedBox(
              height: 240,
              child: MField(
                controller: controller,
                maxLines: null,
                expands: true,
                variant: .plain,
                showClear: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.getSize(input).height, 240);
        await tester.tap(input);
        await tester.pump();
        await tester.testTextInput.receiveAction(TextInputAction.newline);
        tester.testTextInput.enterText('${controller.text}\n6');
        await tester.pump();
        expect(controller.text, '1\n2\n3\n4\n5\n6');
      },
    );
  });

  group('focus and lifecycle', () {
    testWidgets(
      'disabled field rejects taps, focus requests, and Tab traversal',
      (tester) async {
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
        expect(
          find.semantics.byLabel('Disabled').evaluate().single,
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
      },
    );

    testWidgets(
      'swapping controller preserves value and swapping focusNode closes IME cleanly',
      (tester) async {
        final c1 = TextEditingController(text: 'first');
        final c2 = TextEditingController(text: 'second');
        final f1 = FocusNode();
        final f2 = FocusNode();
        addTearDown(c1.dispose);
        addTearDown(c2.dispose);
        addTearDown(f2.dispose);

        await tester.pumpWidget(
          _host(MField(controller: c1, focusNode: f1, showClear: false)),
        );
        await tester.tap(find.byType(EditableText));
        await tester.pump();
        expect(f1.hasFocus, isTrue);
        expect(tester.testTextInput.isVisible, isTrue);

        await tester.pumpWidget(
          _host(MField(controller: c2, focusNode: f2, showClear: false)),
        );
        f1.dispose();
        await tester.pump();
        expect(f2.hasFocus, isFalse);
        expect(tester.testTextInput.isVisible, isFalse);
        expect(
          tester
              .state<EditableTextState>(find.byType(EditableText))
              .currentTextEditingValue
              .text,
          'second',
        );

        await tester.pumpWidget(_host(const MField(showClear: false)));
        c2.text = 'detached';
        await tester.pump();
        expect(
          tester
              .state<EditableTextState>(find.byType(EditableText))
              .currentTextEditingValue
              .text,
          'second',
        );
      },
    );
  });
}
