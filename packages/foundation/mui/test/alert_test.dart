import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  Widget host(void Function(BuildContext context) onReady) => MuiTestApp(
    locale: const Locale('en'),
    home: MScaffold(
      body: Builder(
        builder: (context) => Center(
          child: MButton(
            variant: .plain,
            onPressed: () => onReady(context),
            label: 'open',
          ),
        ),
      ),
    ),
  );

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  bool isEnabled(WidgetTester tester, String label) =>
      tester.getSemantics(find.text(label)).flagsCollection.isEnabled ==
      .isTrue;

  group('MAlert.confirm and MAlert.notice', () {
    testWidgets(
      'confirm returns true on confirm and false on cancel, barrier tap, or Escape',
      (tester) async {
        bool? result;
        await tester.pumpWidget(
          host((context) async {
            result = await MAlert.confirm(
              context,
              title: 'Empty trash?',
              message: '24 entries will be removed.',
              content: const Text('Details'),
              confirmLabel: 'Empty',
              cancelLabel: 'Cancel',
            );
          }),
        );

        await open(tester);
        expect(find.text('Details'), findsOneWidget);
        expect(find.byIcon(LucideIcons.triangleAlert), findsNothing);
        await tester.tap(find.text('Empty'));
        await tester.pumpAndSettle();
        expect(result, isTrue);

        await open(tester);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(result, isFalse);

        await open(tester);
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        expect(result, isFalse);

        await open(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(result, isFalse);
      },
    );

    testWidgets(
      'destructive confirm adds warning icon, acknowledgeLabel gates confirm, and barrierDismissible: false locks dismissal',
      (tester) async {
        bool? result;
        await tester.pumpWidget(
          host((context) async {
            result = await MAlert.confirm(
              context,
              title: 'Discard data?',
              confirmLabel: 'Discard',
              cancelLabel: 'Cancel',
              isDestructive: true,
              barrierDismissible: false,
              acknowledgeLabel: 'I understand',
            );
          }),
        );

        await open(tester);
        expect(find.byIcon(LucideIcons.triangleAlert), findsOneWidget);
        expect(isEnabled(tester, 'Discard'), isFalse);

        // Barrier tap and Escape do not dismiss.
        await tester.tapAt(const Offset(10, 10));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Discard data?'), findsOneWidget);

        await tester.tap(find.text('I understand'));
        await tester.pumpAndSettle();
        expect(isEnabled(tester, 'Discard'), isTrue);
        await tester.tap(find.text('Discard'));
        await tester.pumpAndSettle();
        expect(result, isTrue);
      },
    );

    testWidgets('notice renders a single close button and dismisses', (
      tester,
    ) async {
      var closed = false;
      await tester.pumpWidget(
        host((context) async {
          await MAlert.notice(context, title: 'Done', closeLabel: 'OK');
          closed = true;
        }),
      );
      await open(tester);
      expect(find.text('Done'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(closed, isTrue);
    });
  });

  group('MAlert.show actions and close button', () {
    testWidgets('enforces at most two actions and supports showCloseButton', (
      tester,
    ) async {
      await tester.pumpWidget(const MuiTestApp(home: Text('Anchor')));
      final anchor = tester.element(find.text('Anchor'));
      expect(
        () => MAlert.show<int>(
          anchor,
          title: 'Too many',
          actions: const [
            MAction(label: 'One', value: 1),
            MAction(label: 'Two', value: 2),
            MAction(label: 'Three', value: 3),
          ],
        ),
        throwsAssertionError,
      );

      String? result = 'sentinel';
      final closed = MAlert.show<String>(
        anchor,
        title: 'Unsaved',
        showCloseButton: true,
        actions: const [
          MAction(label: 'Discard', value: 'discard', isDestructive: true),
          MAction(label: 'Save', value: 'save', isPrimary: true),
        ],
      ).then((v) => result = v);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(LucideIcons.x));
      await tester.pumpAndSettle();
      await closed;
      expect(result, isNull);
    });

    testWidgets('MAction.onIntercept and async onSubmit gate dismissal', (
      tester,
    ) async {
      var intercepts = 0;
      final gate = Completer<bool>();
      String? result;
      await tester.pumpWidget(
        host((context) async {
          result = await MAlert.show<String>(
            context,
            title: 'Save',
            actions: [
              const MAction(label: 'Cancel', value: 'cancel'),
              MAction(
                label: 'Confirm',
                value: 'saved',
                isPrimary: true,
                onIntercept: () => ++intercepts > 1,
                onSubmit: () => gate.future,
              ),
            ],
          );
        }),
      );

      await open(tester);
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(intercepts, 1);
      expect(find.text('Save'), findsOneWidget);

      await tester.tap(find.text('Confirm'));
      await tester.pump();
      expect(find.byType(MSpinner), findsOneWidget);
      expect(isEnabled(tester, 'Cancel'), isFalse);

      gate.complete(true);
      await tester.pumpAndSettle();
      expect(result, 'saved');
    });
  });

  group('MAlert.prompt', () {
    testWidgets('can preselect part of the initial text', (tester) async {
      const range = TextSelection(baseOffset: 0, extentOffset: 4);
      await tester.pumpWidget(
        host((context) {
          unawaited(
            MAlert.prompt(
              context,
              title: 'Rename',
              initialValue: 'file.pdf',
              initialSelection: range,
            ),
          );
        }),
      );
      await open(tester);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .controller
            .selection,
        range,
      );
    });
    testWidgets('validates, trims, and preserves text on async submit error', (
      tester,
    ) async {
      String? result;
      await tester.pumpWidget(
        host((context) async {
          result = await MAlert.prompt(
            context,
            title: 'Unlock backup',
            confirmLabel: 'Unlock',
            cancelLabel: 'Cancel',
            validator: (v) => v.isEmpty ? 'Required' : null,
            onSubmit: (v) async => v == 'right' ? null : 'Wrong password',
          );
        }),
      );

      await open(tester);
      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();
      expect(find.text('Required'), findsOneWidget);

      await tester.enterText(find.byType(EditableText), 'wrong');
      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();
      expect(find.text('Wrong password'), findsOneWidget);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'wrong',
      );

      await tester.enterText(find.byType(EditableText), '  right  ');
      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();
      expect(result, 'right');

      await open(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(result, isNull);
    });
  });

  group('keyboard traversal', () {
    testWidgets('loops Tab across actions and returns focus to trigger', (
      tester,
    ) async {
      final trigger = FocusNode();
      addTearDown(trigger.dispose);
      bool? result;

      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          platform: TargetPlatform.macOS,
          home: MScaffold(
            body: Builder(
              builder: (context) => MInkWell(
                autofocus: true,
                focusNode: trigger,
                onTap: () async {
                  result = await MAlert.confirm(
                    context,
                    title: 'Delete file?',
                    cancelLabel: 'Cancel',
                    confirmLabel: 'Delete',
                    isDestructive: true,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      bool focused(String label) =>
          Focus.of(tester.element(find.text(label))).hasPrimaryFocus;

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(focused('Cancel'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focused('Delete'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focused('Cancel'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(result, isFalse);
      expect(trigger.hasPrimaryFocus, isTrue);
    });
  });
}
