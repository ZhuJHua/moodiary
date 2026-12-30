import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void _noop() {}

void main() {
  const undoAction = MSnackbarAction(label: 'Undo', onPressed: _noop);
  final countdownRing = find.byKey(const Key('snackbar countdown ring'));

  Future<BuildContext> pumpHosted(
    WidgetTester tester, {
    MuiDensity density = const MuiDensity.touch(),
  }) async {
    await tester.pumpWidget(
      MuiTestApp(
        density: density,
        locale: const Locale('en'),
        home: const MSnackbarHost(child: MScaffold(body: SizedBox.expand())),
      ),
    );
    return tester.element(find.byType(MScaffold));
  }

  group('lifecycle and queueing', () {
    testWidgets('auto-dismisses after duration and supports manual dismiss', (
      tester,
    ) async {
      final ctx = await pumpHosted(tester);
      MSnackbar.show(
        ctx,
        message: 'Archived',
        duration: const Duration(seconds: 1),
      );
      await tester.pump();
      expect(find.text('Archived'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('Archived'), findsNothing);

      final dismiss = MSnackbar.show(ctx, message: 'Sticky', duration: null);
      await tester.pump();
      dismiss();
      await tester.pumpAndSettle();
      expect(find.text('Sticky'), findsNothing);
    });

    testWidgets(
      'action replaces active action while queued messages display in order',
      (tester) async {
        final ctx = await pumpHosted(tester);
        var dismissed = 0;
        final stale = MSnackbar.show(
          ctx,
          message: 'Old action',
          onDismissed: () => dismissed++,
          action: undoAction,
        );
        MSnackbar.show(ctx, message: 'First', duration: null);
        MSnackbar.show(ctx, message: 'Second', duration: null);
        MSnackbar.show(
          ctx,
          message: 'Replacement',
          action: undoAction,
          duration: const Duration(milliseconds: 500),
        );
        stale();
        await tester.pump();
        expect(find.text('Replacement'), findsOneWidget);
        expect(dismissed, 1);

        await tester.pumpAndSettle();
        expect(find.text('First'), findsOneWidget);

        MSnackbar.dismiss(ctx);
        await tester.pumpAndSettle();
        expect(find.text('Second'), findsOneWidget);
      },
    );
  });

  group('actions and keyboard shortcuts', () {
    testWidgets(
      'action callback runs once even on double-tap and close skips it',
      (tester) async {
        final ctx = await pumpHosted(tester);
        var runs = 0;
        MSnackbar.show(
          ctx,
          message: 'Deleted',
          action: MSnackbarAction(label: 'Undo', onPressed: () => runs++),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(countdownRing, findsOneWidget);

        await tester.tap(find.text('Undo'));
        await tester.pump(const Duration(milliseconds: 16));
        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        expect(runs, 1);

        MSnackbar.show(
          ctx,
          message: 'Second',
          action: MSnackbarAction(label: 'Undo', onPressed: () => runs++),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.byIcon(LucideIcons.x));
        await tester.pumpAndSettle();
        expect(runs, 1);
      },
    );

    for (final (platform, modifier) in const [
      (TargetPlatform.macOS, LogicalKeyboardKey.metaLeft),
      (TargetPlatform.windows, LogicalKeyboardKey.controlLeft),
    ]) {
      testWidgets(
        'Undo shortcut on $platform yields to EditableText and obscured hosts',
        (tester) async {
          final obscured = ValueNotifier(false);
          final editor = TextEditingController(text: 'before');
          final field = FocusNode();
          final button = FocusNode();
          addTearDown(() {
            obscured.dispose();
            editor.dispose();
            field.dispose();
            button.dispose();
          });

          var actions = 0;
          await tester.pumpWidget(
            MuiTestApp(
              platform: platform,
              builder: (_, child) => ValueListenableBuilder(
                valueListenable: obscured,
                builder: (_, hidden, _) =>
                    MSnackbarHost(obscured: hidden, child: child!),
              ),
              home: Column(
                children: [
                  MField(focusNode: field, controller: editor),
                  MInkWell(
                    focusNode: button,
                    onTap: () {},
                    child: const Text('Page'),
                  ),
                ],
              ),
            ),
          );
          MSnackbar.show(
            tester.element(find.text('Page')),
            message: 'Deleted',
            duration: null,
            action: MSnackbarAction(label: 'Undo', onPressed: () => actions++),
          );
          await tester.pumpAndSettle();

          Future<bool> undo() async {
            await tester.sendKeyDownEvent(modifier);
            final handled = await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
            await tester.sendKeyUpEvent(modifier);
            return handled;
          }

          field.requestFocus();
          await tester.pumpAndSettle();
          await tester.pump(const Duration(milliseconds: 600));
          await tester.enterText(find.byType(MField), 'after');
          await tester.pump(const Duration(milliseconds: 600));
          await undo();
          await tester.pumpAndSettle();
          expect(editor.text, 'before');
          expect(actions, 0);

          button.requestFocus();
          obscured.value = true;
          await tester.pumpAndSettle();
          await undo();
          expect(actions, 0);

          obscured.value = false;
          await tester.pumpAndSettle();
          expect(await undo(), isTrue);
          await tester.pumpAndSettle();
          expect(actions, 1);
          expect(find.text('Undo'), findsNothing);
        },
        variant: TargetPlatformVariant.only(platform),
      );
    }
  });

  group('pause on hover, hold, and focus', () {
    testWidgets('mouse hover pauses and resumes remaining duration', (
      tester,
    ) async {
      final ctx = await pumpHosted(tester, density: const MuiDensity.pointer());
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);

      MSnackbar.show(
        ctx,
        message: 'Hover me',
        duration: const Duration(seconds: 2),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1200));

      await mouse.moveTo(tester.getCenter(find.text('Hover me')));
      await tester.pump(const Duration(seconds: 3));
      expect(find.byIcon(LucideIcons.x), findsOneWidget);
      expect(find.text('Hover me'), findsOneWidget);

      await mouse.moveTo(Offset.zero);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Hover me'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('Hover me'), findsNothing);
    });

    testWidgets('pointer hold and keyboard focus pause countdown', (
      tester,
    ) async {
      final ctx = await pumpHosted(tester, density: const MuiDensity.pointer());
      var undone = false;
      MSnackbar.show(
        ctx,
        message: 'Held',
        duration: const Duration(seconds: 1),
      );
      await tester.pump();
      final finger = await tester.startGesture(
        tester.getCenter(find.text('Held')),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Held'), findsOneWidget);
      await finger.up();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('Held'), findsNothing);

      MSnackbar.show(
        ctx,
        message: 'Moved to bin',
        duration: const Duration(seconds: 2),
        action: MSnackbarAction(label: 'Undo', onPressed: () => undone = true),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Moved to bin'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(undone, isTrue);
    });
  });
}
