import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Future<void> _host(
  WidgetTester tester,
  void Function(BuildContext) open, {
  Size size = const Size(1024, 768),
  Locale locale = const Locale('en', 'US'),
  MuiDensity density = const MuiDensity.pointer(),
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MuiTestApp(
      locale: locale,
      density: density,
      textScaler: TextScaler.linear(scale),
      home: MScaffold(
        body: Center(
          child: Builder(
            builder: (context) =>
                MButton(label: 'Open', onPressed: () => open(context)),
          ),
        ),
      ),
    ),
  );
  await _tap(tester, 'Open');
}

Future<void> _tap(WidgetTester tester, String text) async {
  final target = find.text(text);
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'calendar exposes range endpoints, intervening days and one grid tab stop',
    (tester) async {
      final now = DateTime.now();
      final first = DateTime(now.year, now.month, 2),
          last = DateTime(now.year, now.month, 5);
      await _host(tester, (context) {
        MDateRangePicker.show(
          context,
          first: first,
          last: last,
          initial: (start: first, end: last),
        );
      });
      final start = tester.getSemantics(find.text('2'));
      expect(start.label, contains('Start date'));
      expect(start.flagsCollection.isSelected == .isTrue, isTrue);
      expect(start.flagsCollection.isButton, isTrue);
      expect(tester.getSemantics(find.text('5')).label, contains('End date'));
      expect(tester.getSemantics(find.text('3')).label, contains('In range'));
      final day = find.text('3');
      final colors = tester.element(day).theme.colors;
      final cellDecorations = tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.ancestor(of: day, matching: find.byType(Stack)).first,
              matching: find.byType(DecoratedBox),
            ),
          )
          .map((box) => box.decoration)
          .whereType<ShapeDecoration>()
          .toList();
      expect(cellDecorations.any((d) => d.color == colors.accentSoft), isTrue);
      final startStack = find
          .ancestor(of: find.text('2'), matching: find.byType(Stack))
          .first;
      final startAlign = tester.widget<Align>(
        find.descendant(of: startStack, matching: find.byType(Align)).first,
      );
      expect(startAlign.alignment, AlignmentDirectional.centerEnd);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(day));
      await tester.pump();
      final hoveredTile = tester.widget<DecoratedBox>(
        find.ancestor(of: day, matching: find.byType(DecoratedBox)).first,
      );
      final hoveredDecoration = hoveredTile.decoration as ShapeDecoration;
      expect(hoveredDecoration.color, colors.fill);
      expect(hoveredDecoration.shape, isA<RoundedSuperellipseBorder>());
      await mouse.removePointer();
      expect(
        tester.getSemantics(find.text('1')).flagsCollection.isEnabled ==
            .isFalse,
        isTrue,
      );
      expect(
        tester.getSemantics(find.text(now.day.toString())).label,
        contains('Today'),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Open').hitTestable(), findsOneWidget);
    },
  );
  testWidgets(
    'keyboard moves one calendar cursor across months, leap day and bounds',
    (tester) async {
      DateTime? result;
      await _host(tester, (context) async {
        result = await MDatePicker.show(
          context,
          anchor: .widget(context),
          initial: DateTime(2024, 1, 31, 18),
          first: DateTime(2023, 2, 28),
          last: DateTime(2024, 3, 1),
        );
      });
      expect(find.byType(MPopover), findsOneWidget);
      Future<void> key(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }

      await key(LogicalKeyboardKey.pageDown);
      expect(find.text('February 2024'), findsOneWidget);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await key(LogicalKeyboardKey.pageUp);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(find.text('February 2023'), findsOneWidget);
      await key(LogicalKeyboardKey.home);
      await key(LogicalKeyboardKey.enter);
      await _tap(tester, 'OK');
      expect(result, DateTime(2023, 2, 28));
    },
  );

  testWidgets(
    'calendar ignores modified movement and confirms a range once per press',
    (tester) async {
      MDateRangeResult? result;
      final day = DateTime(2024, 2, 5);
      await _host(tester, (context) async {
        result = await MDateRangePicker.show(
          context,
          first: DateTime(2024),
          last: DateTime(2025),
          initial: (start: day, end: day),
        );
      });
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await _tap(tester, 'OK');
      expect(result?.range, (start: day, end: DateTime(2024, 2, 6)));
    },
  );

  testWidgets('open calendar updates its formats when the locale changes', (
    tester,
  ) async {
    await _host(tester, (context) {
      MDatePicker.show(
        context,
        initial: DateTime(2024, 2, 29),
        first: DateTime(2024),
        last: DateTime(2025),
      );
    });
    expect(tester.getSemantics(find.text('29')).label, contains('February 29'));
    await tester.pumpWidget(
      const MuiTestApp(
        locale: Locale('en', 'GB'),
        density: MuiDensity.pointer(),
        home: SizedBox(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSemantics(find.text('29')).label, contains('29 February'));
    await tester.tap(find.byIcon(LucideIcons.keyboard));
    await tester.pumpAndSettle();
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      '29/02/2024',
    );
  });

  testWidgets(
    'localized range input validates both ends and keeps a same-day selection',
    (tester) async {
      MDateRangeResult? result;
      await _host(tester, (context) async {
        result = await MDateRangePicker.show(
          context,
          first: DateTime(2015),
          last: DateTime(2024, 3),
          initial: (start: DateTime(2024, 2, 28), end: DateTime(2024, 3)),
        );
      }, locale: const Locale('en', 'GB'));
      expect(
        tester.getTopLeft(find.text('M')).dx,
        lessThan(tester.getTopLeft(find.text('T').first).dx),
      );
      await tester.tap(find.byIcon(LucideIcons.keyboard));
      await tester.pumpAndSettle();
      final fields = find.byType(EditableText);
      expect(
        tester.widget<EditableText>(fields.first).controller.text,
        '28/02/2024',
      );
      Future<void> input(Finder field, String text) async {
        await tester.enterText(field, text);
        await tester.pump();
      }

      bool canConfirm() =>
          tester.getSemantics(find.text('OK')).flagsCollection.isEnabled ==
          .isTrue;
      await input(fields.first, '31/02/2024');
      expect(
        find.text('Enter a date within the allowed range'),
        findsOneWidget,
      );
      expect(canConfirm(), isFalse);
      await input(fields.first, '29/02/2024');
      await input(fields.last, '28/02/2024');
      expect(find.text('End precedes start'), findsOneWidget);
      expect(canConfirm(), isFalse);
      await input(fields.last, '29/02/2024');
      await tester.tap(find.byIcon(LucideIcons.calendarDays));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp('29 February 2024.*Start date.*End date')),
        findsOneWidget,
      );
      await _tap(tester, 'OK');
      expect(result?.range, (
        start: DateTime(2024, 2, 29),
        end: DateTime(2024, 2, 29),
      ));
      await _tap(tester, 'Open');
      await _tap(tester, 'Clear');
      expect(result, isNotNull);
      expect(result!.range, isNull);
      await _tap(tester, 'Open');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(result, isNull);
    },
  );

  for (final size in const [Size(320, 568), Size(568, 320)]) {
    testWidgets(
      'touch sheet fits large text at $size, scrolls to current year and swipes months',
      (tester) async {
        DateTime? result;
        await _host(
          tester,
          (context) async {
            result = await MDatePicker.show(
              context,
              anchor: .widget(context),
              first: DateTime(1949, 10, 1),
              initial: DateTime(2024, 2, 29),
              last: DateTime(2024, 3, 1),
            );
          },
          size: size,
          scale: 2,
          density: const MuiDensity.touch(),
        );
        expect(
          find.bySemanticsLabel(
            tester.element(find.text('OK')).muiL10n.bottomSheetLabel,
          ),
          findsOneWidget,
        );
        await _tap(tester, 'February 2024');
        expect(find.text('2024'), findsOneWidget);
        await _tap(tester, '2024');
        await tester.ensureVisible(find.text('15'));
        await tester.fling(find.text('15'), const Offset(-150, 0), 800);
        await tester.pumpAndSettle();
        await _tap(tester, '1');
        await _tap(tester, 'OK');
        expect(result, DateTime(2024, 3, 1));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'pointer time entry validates before accepting 24-hour wall time',
    (tester) async {
      ({int hour, int minute})? result;
      await _host(
        tester,
        (context) async {
          result = await MTimePicker.show(context, hour: 13, minute: 42);
        },
        size: const Size(700, 320),
        scale: 2,
      );
      final fields = find.byType(EditableText);
      await tester.enterText(fields.first, '24');
      await tester.pump();
      expect(find.text('Use 00–23'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('OK')).flagsCollection.isEnabled ==
            .isFalse,
        isTrue,
      );
      await tester.enterText(fields.first, '1');
      await tester.enterText(fields.first, '13');
      await tester.pump();
      expect(find.text('13'), findsOneWidget);
      await tester.enterText(fields.first, '23');
      await tester.enterText(fields.last, '59');
      await tester.pump();
      await _tap(tester, 'OK');
      expect(result, (hour: 23, minute: 59));
    },
  );

  testWidgets(
    'calendar splits semantic focus from the keyboard-only painted focus ring',
    (tester) async {
      await _host(tester, (context) {
        MDatePicker.show(
          context,
          anchor: .widget(context),
          initial: DateTime(2024, 2, 15),
          first: DateTime(2024),
          last: DateTime(2025),
        );
      });

      BorderSide sideOf(String day) {
        final box = tester.widget<DecoratedBox>(
          find
              .ancestor(of: find.text(day), matching: find.byType(DecoratedBox))
              .first,
        );
        return ((box.decoration as ShapeDecoration).shape
                as RoundedSuperellipseBorder)
            .side;
      }

      // Opened via tap: cursor day has logical/semantic focus, but no painted focus ring.
      expect(
        tester.getSemantics(find.text('15')).flagsCollection.isFocused ==
            .isTrue,
        isTrue,
      );
      expect(sideOf('15'), BorderSide.none);

      // Keyboard navigation reveals the focus ring on the moved cursor day.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(
        tester.getSemantics(find.text('16')).flagsCollection.isFocused ==
            .isTrue,
        isTrue,
      );
      final theme = tester.element(find.text('16')).theme;
      expect(
        sideOf('16'),
        BorderSide(color: theme.colors.focus, width: theme.borders.focusRing),
      );

      // Selecting with a pointer hides the painted focus ring while keeping semantic focus.
      await _tap(tester, '17');
      expect(
        tester.getSemantics(find.text('17')).flagsCollection.isFocused ==
            .isTrue,
        isTrue,
      );
      expect(sideOf('17'), BorderSide.none);
    },
  );

  testWidgets(
    'anchored pointer picker uses root popover without double top padding and orders Windows actions',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1024, 768);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MuiTestApp(
          locale: const Locale('en', 'US'),
          density: const MuiDensity.pointer(),
          platform: TargetPlatform.windows,
          disableAnimations: true,
          home: MScaffold(
            body: Center(
              child: Builder(
                builder: (context) => MButton(
                  label: 'Open',
                  onPressed: () => MTimePicker.show(
                    context,
                    anchor: .widget(context),
                    hour: 10,
                    minute: 30,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();

      final popover = find.byType(MPopover);
      expect(popover, findsOneWidget);
      final route = ModalRoute.of(tester.element(popover))!;
      expect(route.transitionDuration, Duration.zero);
      expect(
        route.navigator,
        same(Navigator.of(tester.element(popover), rootNavigator: true)),
      );
      expect(tester.getSize(popover).width, 344);
      expect(
        tester.getTopLeft(find.byType(MTimeWheel)).dy -
            tester.getTopLeft(popover).dy,
        16,
      );
      expect(
        tester.getCenter(find.text('OK')).dx,
        lessThan(tester.getCenter(find.text('Cancel')).dx),
      );
    },
  );

  for (final density in const [MuiDensity.touch(), MuiDensity.pointer()]) {
    testWidgets(
      '${density.mode.name} swatch arrows move focus and Enter selects',
      (tester) async {
        final choices = <Color>[];
        await tester.pumpWidget(
          MuiTestApp(
            density: density,
            home: MScaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: MSwatchRow(
                  selected: kColorSwatches.first,
                  onSelected: choices.add,
                ),
              ),
            ),
          ),
        );
        if (density.mode == MuiDensityMode.pointer) {
          expect(
            tester.getSize(find.byType(MInkWell).first),
            const Size.square(32),
          );
        }
        final inks = tester
            .widgetList<MInkWell>(find.byType(MInkWell))
            .toList();
        inks.first.focusNode!.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(inks[1].focusNode!.hasPrimaryFocus, isTrue);
        expect(choices, isEmpty);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        expect(choices, [kColorSwatches[1]]);
      },
    );
  }

  testWidgets(
    'editorial range header displays selected day count and year-month panel jumps directly',
    (tester) async {
      MDateRangeResult? result;
      await _host(tester, (context) async {
        result = await MDateRangePicker.show(
          context,
          first: DateTime(2024, 1, 1),
          last: DateTime(2026, 12, 31),
          initial: (start: DateTime(2025, 3, 5), end: DateTime(2025, 3, 14)),
        );
      });

      expect(find.text('10 days'), findsOneWidget);
      expect(find.text('Clear'), findsOneWidget);

      await _tap(tester, 'March 2025');
      expect(find.text('2025'), findsOneWidget);
      await _tap(tester, '2026');
      await _tap(tester, 'Jun');
      expect(find.text('June 2026'), findsOneWidget);

      await _tap(tester, '10');
      await _tap(tester, '15');
      expect(find.text('6 days'), findsOneWidget);
      await _tap(tester, 'OK');
      expect(result?.range, (
        start: DateTime(2026, 6, 10),
        end: DateTime(2026, 6, 15),
      ));
    },
  );

  testWidgets(
    'range picker supports bidirectional selection, hover preview, single-day header and clear',
    (tester) async {
      MDateRangeResult? result;
      await _host(tester, (context) async {
        result = await MDateRangePicker.show(
          context,
          first: DateTime(2024, 12, 1),
          last: DateTime(2024, 12, 31),
        );
      });

      bool canConfirm() =>
          tester.getSemantics(find.text('OK')).flagsCollection.isEnabled ==
          .isTrue;

      List<ShapeDecoration> cellDecorationsFor(String day) => tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find
                  .ancestor(of: find.text(day), matching: find.byType(Stack))
                  .first,
              matching: find.byType(DecoratedBox),
            ),
          )
          .map((box) => box.decoration)
          .whereType<ShapeDecoration>()
          .toList();

      Align cellBandAlignFor(String day) {
        final stack = find
            .ancestor(of: find.text(day), matching: find.byType(Stack))
            .first;
        return tester.widget<Align>(
          find.descendant(of: stack, matching: find.byType(Align)).first,
        );
      }

      // Empty initial state: title uses primary text color and calendar position stays fixed.
      final titleFinder = find.text('Select date range');
      expect(titleFinder, findsOneWidget);
      expect(
        tester.widget<Text>(titleFinder).style?.color,
        tester.element(titleFinder).theme.colors.text,
      );
      final day15TopEmpty = tester.getTopLeft(find.text('15')).dy;
      expect(find.text('Clear'), findsNothing);
      expect(canConfirm(), isFalse);

      // Pick first date (20th): clean header without ellipsis, zero height jump, OK still disabled.
      await _tap(tester, '20');
      expect(tester.getTopLeft(find.text('15')).dy, day15TopEmpty);
      expect(find.text('Dec 20, 2024'), findsOneWidget);
      expect(find.textContaining('…'), findsNothing);
      expect(find.textContaining('–'), findsNothing);
      expect(find.text('Select another date'), findsOneWidget);
      expect(find.text('Clear'), findsOneWidget);
      expect(canConfirm(), isFalse);

      // Hover an earlier date (15th) on desktop: bidirectional preview band renders.
      final colors = tester.element(find.text('15')).theme.colors;
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(find.text('15')));
      await tester.pump();
      expect(
        cellDecorationsFor('17').any((d) => d.color == colors.accentSoftSubtle),
        isTrue,
      );
      expect(
        cellDecorationsFor('14').any((d) => d.color == colors.accentSoftSubtle),
        isFalse,
      );
      expect(cellBandAlignFor('15').alignment, AlignmentDirectional.centerEnd);
      expect(
        cellBandAlignFor('20').alignment,
        AlignmentDirectional.centerStart,
      );

      // Hover a later date (25th) to verify forward preview band too.
      await mouse.moveTo(tester.getCenter(find.text('25')));
      await tester.pump();
      expect(
        cellDecorationsFor('22').any((d) => d.color == colors.accentSoftSubtle),
        isTrue,
      );
      expect(cellBandAlignFor('20').alignment, AlignmentDirectional.centerEnd);
      expect(
        cellBandAlignFor('25').alignment,
        AlignmentDirectional.centerStart,
      );
      await mouse.removePointer();
      await tester.pump();

      // Pick earlier date (1st): normalizes to [Dec 1, Dec 20], still zero height jump.
      await _tap(tester, '1');
      expect(tester.getTopLeft(find.text('15')).dy, day15TopEmpty);
      expect(find.text('Dec 1, 2024 – Dec 20, 2024'), findsOneWidget);
      expect(find.text('20 days'), findsOneWidget);
      expect(canConfirm(), isTrue);
      await _tap(tester, 'OK');
      expect(result?.range, (
        start: DateTime(2024, 12, 1),
        end: DateTime(2024, 12, 20),
      ));

      // Reopen: pick the same date twice -> single date without dash + '1 day', then Clear resets.
      await _tap(tester, 'Open');
      await _tap(tester, '10');
      await _tap(tester, '10');
      expect(find.text('Dec 10, 2024'), findsOneWidget);
      expect(find.textContaining('–'), findsNothing);
      expect(find.text('1 day'), findsOneWidget);
      expect(canConfirm(), isTrue);

      await _tap(tester, 'Clear');
      expect(find.text('Select date range'), findsOneWidget);
      expect(find.text('Clear'), findsNothing);
      expect(canConfirm(), isFalse);

      // Re-pick same date twice and confirm single-day range.
      await _tap(tester, '10');
      await _tap(tester, '10');
      await _tap(tester, 'OK');
      expect(result?.range, (
        start: DateTime(2024, 12, 10),
        end: DateTime(2024, 12, 10),
      ));
    },
  );

  testWidgets(
    'range picker Clear resets text input fields and edited flags in input mode',
    (tester) async {
      await tester.pumpWidget(
        MuiTestApp(
          home: Builder(
            builder: (context) => MButton(
              label: 'Open',
              onPressed: () {
                MDateRangePicker.show(
                  context,
                  first: DateTime(2020),
                  last: DateTime(2030),
                );
              },
            ),
          ),
        ),
      );

      await _tap(tester, 'Open');
      await tester.tap(find.byIcon(LucideIcons.keyboard));
      await tester.pumpAndSettle();

      final fields = find.byType(EditableText);
      expect(fields, findsNWidgets(2));
      await tester.enterText(fields.at(0), '12/01/2024');
      await tester.enterText(fields.at(1), '12/10/2024');
      await tester.pumpAndSettle();
      expect(find.text('Clear'), findsOneWidget);

      await _tap(tester, 'Clear');
      expect(
        tester.widget<EditableText>(fields.at(0)).controller.text,
        isEmpty,
      );
      expect(
        tester.widget<EditableText>(fields.at(1)).controller.text,
        isEmpty,
      );

      // Re-entering dates succeeds cleanly after Clear.
      await tester.enterText(fields.at(0), '12/02/2024');
      await tester.enterText(fields.at(1), '12/05/2024');
      await tester.pumpAndSettle();
      expect(find.text('Dec 2, 2024 – Dec 5, 2024'), findsOneWidget);
    },
  );

  testWidgets(
    'month picker year stepping jumps cleanly when animations are disabled',
    (tester) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MuiTestApp(
            home: Builder(
              builder: (context) => MButton(
                label: 'Open',
                onPressed: () {
                  MDatePicker.show(
                    context,
                    initial: DateTime(2024, 6, 15),
                    first: DateTime(2010),
                    last: DateTime(2030),
                  );
                },
              ),
            ),
          ),
        ),
      );

      await _tap(tester, 'Open');
      await _tap(tester, 'June 2024');
      await tester.tap(find.byIcon(LucideIcons.chevronRight).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'touch MTimeWheel supports keyboard stepping on hour and minute',
    (tester) async {
      var hour = 9;
      var minute = 30;
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.touch(),
          home: StatefulBuilder(
            builder: (context, setState) => MScaffold(
              body: Center(
                child: MTimeWheel(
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
        ),
      );
      await tester.pumpAndSettle();

      // Tab to hour wheel, ArrowUp increments hour.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(hour, 10);

      // Tab to minute wheel, Shift+ArrowDown decrements by 10.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(minute, 20);
    },
  );

  testWidgets(
    'RTL date picker mirrors keyboard arrows, horizontal swipe and chevrons',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1024, 768);
      addTearDown(tester.view.reset);

      DateTime? result;
      await tester.pumpWidget(
        MuiTestApp(
          locale: const Locale('en', 'US'),
          density: const MuiDensity.pointer(),
          builder: (_, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          home: MScaffold(
            body: Center(
              child: Builder(
                builder: (context) => MButton(
                  label: 'Open',
                  onPressed: () async {
                    result = await MDatePicker.show(
                      context,
                      initial: DateTime(2024, 2, 15),
                      first: DateTime(2023, 1, 1),
                      last: DateTime(2025, 12, 31),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await _tap(tester, 'Open');

      final strings = tester.element(find.text('February 2024')).muiL10n;
      final prevMonthBtn = tester.widget<MIconButton>(
        find.byWidgetPredicate(
          (w) => w is MIconButton && w.tooltip == strings.previousMonth,
        ),
      );
      final nextMonthBtn = tester.widget<MIconButton>(
        find.byWidgetPredicate(
          (w) => w is MIconButton && w.tooltip == strings.nextMonth,
        ),
      );
      expect((prevMonthBtn.icon as Icon).icon, LucideIcons.chevronRight);
      expect((nextMonthBtn.icon as Icon).icon, LucideIcons.chevronLeft);

      // In RTL, ArrowLeft advances to the next day (+1) and ArrowRight moves back (-1).
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(
        tester.getSemantics(find.text('16')).flagsCollection.isFocused ==
            .isTrue,
        isTrue,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(
        tester.getSemantics(find.text('15')).flagsCollection.isFocused ==
            .isTrue,
        isTrue,
      );

      // In RTL, swiping right (dx > 0) goes to next month, swiping left (dx < 0) goes to previous month.
      await tester.fling(find.text('15'), const Offset(150, 0), 800);
      await tester.pumpAndSettle();
      expect(find.text('March 2024'), findsOneWidget);

      await tester.fling(find.text('15'), const Offset(-150, 0), 800);
      await tester.pumpAndSettle();
      expect(find.text('February 2024'), findsOneWidget);

      // Year-month picker mirrors previous/next year chevrons too.
      await _tap(tester, 'February 2024');
      final prevYearBtn = tester.widget<MIconButton>(
        find.byWidgetPredicate(
          (w) => w is MIconButton && w.tooltip == strings.previousYear,
        ),
      );
      final nextYearBtn = tester.widget<MIconButton>(
        find.byWidgetPredicate(
          (w) => w is MIconButton && w.tooltip == strings.nextYear,
        ),
      );
      expect((prevYearBtn.icon as Icon).icon, LucideIcons.chevronRight);
      expect((nextYearBtn.icon as Icon).icon, LucideIcons.chevronLeft);

      await _tap(tester, 'OK');
      expect(result, DateTime(2024, 2, 15));
    },
  );
}
