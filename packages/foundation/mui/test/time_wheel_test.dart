import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets(
    'parent values move idle wheels and wait for an active drag to settle',
    (tester) async {
      var hour = 8;
      var minute = 30;
      var callbacks = 0;
      late StateSetter update;
      await tester.pumpWidget(
        MuiTestApp(
          home: MScaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return MTimeWheel(
                  hour: hour,
                  minute: minute,
                  onChanged: (selectedHour, selectedMinute) => setState(() {
                    callbacks++;
                    hour = selectedHour;
                    minute = selectedMinute;
                  }),
                );
              },
            ),
          ),
        ),
      );
      final wheels = tester
          .widgetList<ListWheelScrollView>(find.byType(ListWheelScrollView))
          .toList();
      final hours = wheels.first.controller! as FixedExtentScrollController;
      final minutes = wheels.last.controller! as FixedExtentScrollController;
      update(() {
        hour = 20;
        minute = 45;
      });
      await tester.pumpAndSettle();
      expect(hours.selectedItem % 24, 20);
      expect(minutes.selectedItem % 60, 45);
      expect(callbacks, 0);

      final bounds = tester.getRect(find.byType(MTimeWheel));
      final gesture = await tester.startGesture(
        Offset(bounds.left + 8, bounds.center.dy),
      );
      await gesture.moveBy(const Offset(0, -60));
      await tester.pump();
      final before = hours.selectedItem;
      update(() {
        hour = 6;
        minute = 10;
      });
      await tester.pump();
      expect(hours.selectedItem, before);
      expect(minutes.selectedItem % 60, 10);
      final beforeCallbacks = callbacks;
      await gesture.moveBy(const Offset(0, -44));
      await tester.pump();
      expect(hour, 6);
      expect(callbacks, beforeCallbacks);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(hours.selectedItem % 24, 6);
      expect(minutes.selectedItem % 60, 10);
    },
  );

  testWidgets('wheel halves respond to drags near both outer edges', (
    tester,
  ) async {
    var hour = 8;
    var minute = 30;
    await tester.pumpWidget(
      MuiTestApp(
        home: MScaffold(
          body: StatefulBuilder(
            builder: (context, setState) => MTimeWheel(
              hour: hour,
              minute: minute,
              onChanged: (selectedHour, selectedMinute) => setState(() {
                hour = selectedHour;
                minute = selectedMinute;
              }),
            ),
          ),
        ),
      ),
    );
    final bounds = tester.getRect(find.byType(MTimeWheel));
    await tester.dragFrom(
      Offset(bounds.left + 8, bounds.center.dy),
      const Offset(0, -88),
    );
    await tester.pumpAndSettle();
    expect(hour, isNot(8));
    expect(minute, 30);
    final selectedHour = hour;
    await tester.dragFrom(
      Offset(bounds.right - 8, bounds.center.dy),
      const Offset(0, -88),
    );
    await tester.pumpAndSettle();
    expect(hour, selectedHour);
    expect(minute, isNot(30));
  });

  testWidgets(
    'pointer time fields step hours by 1 or 3 with Shift and minutes by 1 or 10',
    (tester) async {
      var hour = 22;
      var minute = 15;
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          home: MScaffold(
            body: StatefulBuilder(
              builder: (context, setState) => MTimeWheel(
                hour: hour,
                minute: minute,
                onChanged: (selectedHour, selectedMinute) => setState(() {
                  hour = selectedHour;
                  minute = selectedMinute;
                }),
              ),
            ),
          ),
        ),
      );

      final fields = find.byType(EditableText);
      expect(find.byType(ListWheelScrollView), findsNothing);

      // Focus hour field and step by 1 hour, then 3 hours across midnight.
      await tester.tap(fields.first);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect((hour, minute), (23, 15));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect((hour, minute), (2, 15));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect((hour, minute), (23, 15));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect((hour, minute), (22, 15));

      // Focus minute field and step by 10 minutes with Shift, then 1 minute.
      await tester.tap(fields.last);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect((hour, minute), (22, 25));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect((hour, minute), (22, 24));

      // Disposing in pointer density should succeed cleanly.
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'time fields validate on blur and Enter and step across midnight',
    (tester) async {
      var hour = 23;
      var minute = 55;
      var changes = 0;
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          home: MScaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: StatefulBuilder(
                builder: (_, update) => MTimeWheel(
                  hour: hour,
                  minute: minute,
                  onChanged: (nextHour, nextMinute) => update(() {
                    hour = nextHour;
                    minute = nextMinute;
                    changes++;
                  }),
                ),
              ),
            ),
          ),
        ),
      );
      final fields = find.byType(EditableText);
      await tester.enterText(fields.first, '99');
      await tester.tap(fields.last);
      await tester.pump();
      expect(tester.widget<EditableText>(fields.first).controller.text, '99');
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
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect((hour, minute), (0, 5));
    },
  );

  testWidgets(
    'touch MTimeWheel keeps HH : MM LTR order in RTL directionality',
    (tester) async {
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.touch(),
          builder: (_, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          home: MScaffold(
            body: Center(
              child: MTimeWheel(hour: 8, minute: 30, onChanged: (_, _) {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final wheels = find.byType(ListWheelScrollView);
      expect(wheels, findsNWidgets(2));
      final colonX = tester.getCenter(find.text(':')).dx;
      final hourWheelX = tester.getCenter(wheels.first).dx;
      final minuteWheelX = tester.getCenter(wheels.last).dx;
      expect(hourWheelX, lessThan(colonX));
      expect(minuteWheelX, greaterThan(colonX));
    },
  );

  testWidgets(
    'simultaneous same-frame hour and minute wheel updates preserve both values',
    (tester) async {
      var hour = 8;
      var minute = 30;
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.touch(),
          home: MScaffold(
            body: StatefulBuilder(
              builder: (context, setState) => MTimeWheel(
                hour: hour,
                minute: minute,
                onChanged: (nextHour, nextMinute) => setState(() {
                  hour = nextHour;
                  minute = nextMinute;
                }),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final wheels = tester
          .widgetList<ListWheelScrollView>(find.byType(ListWheelScrollView))
          .toList();
      final hours = wheels.first.controller! as FixedExtentScrollController;
      final minutes = wheels.last.controller! as FixedExtentScrollController;

      // Update both wheels synchronously in the same frame before rebuild.
      hours.jumpToItem(hours.selectedItem + 2);
      minutes.jumpToItem(minutes.selectedItem + 15);
      await tester.pumpAndSettle();

      expect((hour, minute), (10, 45));
    },
  );

  testWidgets(
    'pointer MTimeWheel consecutive minute steps before rebuild do not double-advance hour',
    (tester) async {
      for (final (startHour, startMinute, expectedHour, expectedMinute)
          in const [(9, 59, 10, 1), (23, 59, 0, 1)]) {
        var hour = startHour;
        var minute = startMinute;
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.pointer(),
            home: MScaffold(
              body: StatefulBuilder(
                builder: (context, setState) => MTimeWheel(
                  hour: hour,
                  minute: minute,
                  onChanged: (nextHour, nextMinute) => setState(() {
                    hour = nextHour;
                    minute = nextMinute;
                  }),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final minuteField = find.byType(EditableText).last;
        await tester.tap(minuteField);
        await tester.pump();

        // Dispatch two ArrowUp events without pumping a rebuild in between.
        await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();

        expect((hour, minute), (expectedHour, expectedMinute));
      }
    },
  );
}
