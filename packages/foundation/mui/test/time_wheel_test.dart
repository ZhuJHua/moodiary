import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  group('MTimeWheel touch mode', () {
    testWidgets(
      'displays initial time, updates on drag, and syncs external prop updates',
      (tester) async {
        var hour = 8;
        var minute = 30;
        var callbacks = 0;
        late StateSetter update;
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.touch(),
            home: MScaffold(
              body: StatefulBuilder(
                builder: (_, setState) {
                  update = setState;
                  return MTimeWheel(
                    hour: hour,
                    minute: minute,
                    onChanged: (h, m) => setState(() {
                      callbacks++;
                      hour = h;
                      minute = m;
                    }),
                  );
                },
              ),
            ),
          ),
        );

        final l10n = tester.element(find.byType(MTimeWheel)).muiL10n;
        expect(find.semantics.byLabel(l10n.hour).evaluate().single.value, '08');
        expect(
          find.semantics.byLabel(l10n.minute).evaluate().single.value,
          '30',
        );

        // Dragging hour and minute halves updates each independently.
        final bounds = tester.getRect(find.byType(MTimeWheel));
        await tester.dragFrom(
          Offset(bounds.left + 8, bounds.center.dy),
          const Offset(0, -88),
        );
        await tester.pumpAndSettle();
        expect(hour, isNot(8));
        expect(minute, 30);

        final updatedHour = hour;
        await tester.dragFrom(
          Offset(bounds.right - 8, bounds.center.dy),
          const Offset(0, -88),
        );
        await tester.pumpAndSettle();
        expect(hour, updatedHour);
        expect(minute, isNot(30));

        // External prop updates move idle wheels without firing onChanged.
        final callbacksBefore = callbacks;
        final wheels = tester
            .widgetList<ListWheelScrollView>(find.byType(ListWheelScrollView))
            .map((w) => w.controller! as FixedExtentScrollController)
            .toList();
        update(() {
          hour = 20;
          minute = 45;
        });
        await tester.pumpAndSettle();
        expect(wheels.first.selectedItem % 24, 20);
        expect(wheels.last.selectedItem % 60, 45);
        expect(callbacks, callbacksBefore);
      },
    );

    testWidgets('wraps around midnight with drag, keyboard, and semantics', (
      tester,
    ) async {
      var hour = 0;
      var minute = 30;
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.touch(),
          home: Center(
            child: StatefulBuilder(
              builder: (_, setState) => MTimeWheel(
                hour: hour,
                minute: minute,
                onChanged: (h, m) => setState(() {
                  hour = h;
                  minute = m;
                }),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final wheels = find.byType(ListWheelScrollView);
      final hourController =
          tester.widget<ListWheelScrollView>(wheels.first).controller!
              as FixedExtentScrollController;
      hourController.jumpToItem(-1);
      await tester.pumpAndSettle();
      expect(hour, 23);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(hour, 0);

      final l10n = tester.element(wheels.first).muiL10n;
      final hourNode = find.semantics.byLabel(l10n.hour).evaluate().single;
      hourNode.owner!.performAction(hourNode.id, SemanticsAction.decrease);
      await tester.pumpAndSettle();
      expect(hour, 23);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(minute, 20);
    });
  });

  group('MTimeWheel pointer mode', () {
    testWidgets(
      'validates 24-hour input and steps across midnight with Shift',
      (tester) async {
        var hour = 23;
        var minute = 55;
        var changes = 0;
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.pointer(),
            home: MScaffold(
              body: StatefulBuilder(
                builder: (_, setState) => MTimeWheel(
                  hour: hour,
                  minute: minute,
                  onChanged: (h, m) => setState(() {
                    hour = h;
                    minute = m;
                    changes++;
                  }),
                ),
              ),
            ),
          ),
        );

        final fields = find.byType(EditableText);
        await tester.enterText(fields.first, '99');
        await tester.tap(fields.last);
        await tester.pump();
        expect(find.text('Use 00–23'), findsOneWidget);
        expect(changes, 0);

        await tester.enterText(fields.first, '23');
        await tester.enterText(fields.last, '56');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect((hour, minute, changes), (23, 56, 1));

        await tester.tap(fields.last);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
        expect((hour, minute), (0, 6));
      },
    );
  });
}
