import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Widget _host(
  Widget child, {
  MuiDensity density = const MuiDensity.pointer(),
  bool? disableAnimations,
  TextDirection? direction,
}) => MuiTestApp(
  density: density,
  disableAnimations: disableAnimations,
  builder: direction == null
      ? null
      : (_, child) => Directionality(textDirection: direction, child: child!),
  home: MScaffold(body: Center(child: child)),
);

void main() {
  group('MPinField', () {
    testWidgets(
      'renders 44x52 cells with MuiRadius, active ring, obscured dots, and works in pointer and touch density',
      (tester) async {
        for (final density in const [
          MuiDensity.pointer(),
          MuiDensity.touch(),
        ]) {
          final focus = FocusNode();
          final controller = TextEditingController(text: '12');
          addTearDown(focus.dispose);
          addTearDown(controller.dispose);

          await tester.pumpWidget(
            _host(
              density: density,
              MPinField(
                controller: controller,
                focusNode: focus,
                autofocus: true,
              ),
            ),
          );
          await tester.pumpAndSettle();

          final cells = find.descendant(
            of: find.byType(MPinField),
            matching: find.byType(AnimatedContainer),
          );
          expect(cells, findsNWidgets(MPinField.defaultLength));
          expect(tester.getSize(cells.at(0)), const Size(44, 52));

          final theme = MuiTheme.of(tester.element(find.byType(MPinField)));
          final restDec =
              tester.widget<AnimatedContainer>(cells.at(0)).decoration!
                  as ShapeDecoration;
          final restBorder = restDec.shape as RoundedSuperellipseBorder;
          expect(restDec.color, theme.colors.fill);
          expect(restBorder.side, BorderSide.none);
          expect(
            restBorder.borderRadius,
            BorderRadius.circular(MuiRadius.forHeight(52)),
          );

          // Cell index 2 is active (2 digits entered) with 2px colors.text ring.
          final activeDec =
              tester.widget<AnimatedContainer>(cells.at(2)).decoration!
                  as ShapeDecoration;
          final activeBorder = activeDec.shape as RoundedSuperellipseBorder;
          expect(activeDec.color, theme.colors.background);
          expect(activeBorder.side.width, theme.borders.focusRing);
          expect(activeBorder.side.color, theme.colors.text);

          // Obscured mode hides raw digits from visible Text widgets.
          expect(find.text('1'), findsNothing);
          expect(find.text('2'), findsNothing);
          expect(
            tester.getSemantics(find.byType(EditableText)),
            isSemantics(isObscured: true),
          );
        }
      },
    );

    testWidgets(
      'accepts digits only, supports backspace across cells, and invokes onChanged/onCompleted',
      (tester) async {
        final changes = <String>[];
        final completed = <String>[];
        final controller = TextEditingController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _host(
            MPinField(
              controller: controller,
              autofocus: true,
              onChanged: changes.add,
              onCompleted: completed.add,
            ),
          ),
        );
        await tester.pump();

        final editable = find.byType(EditableText);
        await tester.enterText(editable, '1');
        await tester.pump();
        await tester.enterText(editable, '1a2');
        await tester.pump();
        await tester.enterText(editable, '123');
        await tester.pump();
        expect(controller.text, '123');
        expect(completed, isEmpty);

        await tester.enterText(editable, '1234');
        await tester.pump();
        expect(controller.text, '1234');
        expect(changes, ['1', '12', '123', '1234']);
        expect(completed, ['1234']);

        // Extra single digit at end is ignored without re-firing onCompleted.
        tester.testTextInput.enterText('12345');
        await tester.pump();
        expect(controller.text, '1234');
        expect(completed, ['1234']);

        // Backspace across every cell including clearing the final digit.
        for (final expected in ['123', '12', '1', '']) {
          await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
          await tester.pump();
          expect(controller.text, expected);
        }
        expect(changes.sublist(4), ['123', '12', '1', '']);
      },
    );

    testWidgets('supports pasting a full code and replacing an existing code', (
      tester,
    ) async {
      final completed = <String>[];
      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _host(
          MPinField(
            controller: controller,
            autofocus: true,
            onCompleted: completed.add,
          ),
        ),
      );
      await tester.pump();

      // Paste code with separators/extra digits strips non-digits and clamps to 4.
      await tester.enterText(find.byType(EditableText), ' 48-29 99 ');
      await tester.pump();
      expect(controller.text, '4829');
      expect(completed, ['4829']);

      // Pasting a new full code onto an already-filled field replaces it.
      tester.testTextInput.enterText('48297310');
      await tester.pump();
      expect(controller.text, '7310');
      expect(completed, ['4829', '7310']);
    });

    testWidgets(
      'supports 6-cell visible grouped mode and keeps cells LTR in RTL',
      (tester) async {
        final controller = TextEditingController(text: '123456');
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _host(
            direction: TextDirection.rtl,
            MPinField(
              controller: controller,
              length: 6,
              obscureText: false,
              cellHeight: 56,
              spacing: 8,
              groupSize: 3,
              groupSpacing: 14,
            ),
          ),
        );
        await tester.pump();

        expect(find.text('1'), findsOneWidget);
        expect(find.text('6'), findsOneWidget);
        expect(
          tester.getCenter(find.text('1')).dx,
          lessThan(tester.getCenter(find.text('6')).dx),
        );
        // Gap between cell 2 and cell 3 uses groupSpacing (14) > spacing (8).
        final cells = find.descendant(
          of: find.byType(MPinField),
          matching: find.byType(AnimatedContainer),
        );
        final innerGap =
            tester.getTopLeft(cells.at(1)).dx -
            tester.getTopRight(cells.at(0)).dx;
        final groupGap =
            tester.getTopLeft(cells.at(3)).dx -
            tester.getTopRight(cells.at(2)).dx;
        expect(innerGap, 8);
        expect(groupGap, 14);
      },
    );

    testWidgets(
      'shows errorText live region, shakes on error/reject, and respects reduced motion',
      (tester) async {
        final controller = MPinFieldController(text: '1234');
        addTearDown(controller.dispose);

        Widget build({String? errorText, bool disableAnimations = false}) =>
            _host(
              disableAnimations: disableAnimations,
              MPinField(
                controller: controller,
                autofocus: true,
                errorText: errorText,
              ),
            );

        double shakeDx() => tester
            .widget<Transform>(
              find
                  .descendant(
                    of: find.byType(MPinField),
                    matching: find.byType(Transform),
                  )
                  .first,
            )
            .transform
            .storage[12];

        await tester.pumpWidget(build());
        await tester.pump();
        expect(shakeDx(), 0);

        await tester.pumpWidget(build(errorText: 'Incorrect PIN'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        expect(shakeDx(), isNot(0));
        expect(
          find.semantics.byLabel('Incorrect PIN').evaluate().single,
          isSemantics(isLiveRegion: true),
        );

        await tester.pumpAndSettle();
        expect(shakeDx(), 0);

        // Imperative reject clears digits and shakes again.
        controller.reject();
        await tester.pump();
        expect(controller.text, isEmpty);
        await tester.pump(const Duration(milliseconds: 40));
        expect(shakeDx(), isNot(0));
        await tester.pumpAndSettle();

        // Reduced motion disables shake translation.
        await tester.pumpWidget(
          build(errorText: 'Try again', disableAnimations: true),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        expect(shakeDx(), 0);
      },
    );

    testWidgets(
      'defers completion during IME composition and wraps EditableText in MComposingScope',
      (tester) async {
        final completed = <String>[];
        final controller = TextEditingController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _host(
            MPinField(
              controller: controller,
              autofocus: true,
              obscureText: false,
              onCompleted: completed.add,
            ),
          ),
        );
        await tester.pump();
        expect(
          find.descendant(
            of: find.byType(MPinField),
            matching: find.byType(MComposingScope),
          ),
          findsOneWidget,
        );

        await tester.showKeyboard(find.byType(EditableText));
        // Composing non-digits should not render in cells or trigger completion.
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: '12ni',
            selection: TextSelection.collapsed(offset: 4),
            composing: TextRange(start: 2, end: 4),
          ),
        );
        await tester.pump();
        expect(find.text('1'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
        expect(find.text('n'), findsNothing);
        expect(completed, isEmpty);

        // Ending composition strips non-digits cleanly.
        tester.testTextInput.updateEditingValue(
          controller.value.copyWith(composing: TextRange.empty),
        );
        await tester.pump();
        expect(controller.text, '12');
        expect(completed, isEmpty);

        // Composing digits waits for commit before firing onCompleted.
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: '1234',
            selection: TextSelection.collapsed(offset: 4),
            composing: TextRange(start: 2, end: 4),
          ),
        );
        await tester.pump();
        expect(completed, isEmpty);

        tester.testTextInput.updateEditingValue(
          controller.value.copyWith(composing: TextRange.empty),
        );
        await tester.pump();
        expect(controller.text, '1234');
        expect(completed, ['1234']);
      },
    );

    testWidgets('disabled state blocks focus, taps, and Tab traversal', (
      tester,
    ) async {
      final focus = FocusNode();
      final next = FocusNode();
      addTearDown(focus.dispose);
      addTearDown(next.dispose);

      await tester.pumpWidget(
        _host(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MPinField(focusNode: focus, enabled: false, semanticLabel: 'PIN'),
              MField(focusNode: next),
            ],
          ),
        ),
      );
      await tester.tap(find.byType(MPinField), warnIfMissed: false);
      focus.requestFocus();
      await tester.pump();
      expect(focus.hasFocus, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(next.hasPrimaryFocus, isTrue);
    });
  });
}
