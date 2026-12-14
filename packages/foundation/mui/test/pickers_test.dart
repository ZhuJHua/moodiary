import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Future<void> _host(
  WidgetTester tester,
  void Function(BuildContext) open, {
  Locale locale = const Locale('en', 'US'),
  MuiDensity density = const MuiDensity.pointer(),
  bool rtl = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1024, 768);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MuiTestApp(
      locale: locale,
      density: density,
      builder: rtl
          ? (_, child) =>
                Directionality(textDirection: TextDirection.rtl, child: child!)
          : null,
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
  group('MDatePicker', () {
    testWidgets(
      'selects a date, enforces min/max bounds, and cancels on Escape',
      (tester) async {
        DateTime? result;
        await _host(tester, (context) async {
          result = await MDatePicker.show(
            context,
            initial: DateTime(2024, 2, 10),
            first: DateTime(2024, 2, 5),
            last: DateTime(2024, 2, 20),
          );
        });

        expect(
          tester.getSemantics(find.text('4')).flagsCollection.isEnabled ==
              .isFalse,
          isTrue,
        );
        expect(
          tester.getSemantics(find.text('21')).flagsCollection.isEnabled ==
              .isFalse,
          isTrue,
        );

        await _tap(tester, '15');
        await _tap(tester, 'OK');
        expect(result, DateTime(2024, 2, 15));

        await _tap(tester, 'Open');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(result, isNull);
      },
    );

    testWidgets('Today button jumps back to current date when allowed', (
      tester,
    ) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      DateTime? result;
      await _host(tester, (context) async {
        result = await MDatePicker.show(
          context,
          initial: DateTime(today.year - 1, 6, 15),
          first: DateTime(today.year - 1, 1, 1),
          last: DateTime(today.year + 1, 12, 31),
        );
      });

      expect(find.text('Today'), findsOneWidget);
      await _tap(tester, 'Today');
      expect(find.text('Today'), findsNothing);
      await _tap(tester, 'OK');
      expect(result, today);
    });

    testWidgets('switches months and years via header panel and swipe', (
      tester,
    ) async {
      DateTime? result;
      await _host(tester, (context) async {
        result = await MDatePicker.show(
          context,
          initial: DateTime(2024, 2, 15),
          first: DateTime(2023, 1, 1),
          last: DateTime(2026, 12, 31),
        );
      }, density: const MuiDensity.touch());

      await _tap(tester, 'February 2024');
      await _tap(tester, '2025');
      await _tap(tester, 'Jun');
      expect(find.text('June 2025'), findsOneWidget);

      await tester.fling(find.text('15'), const Offset(-150, 0), 800);
      await tester.pumpAndSettle();
      expect(find.text('July 2025'), findsOneWidget);

      await _tap(tester, '4');
      await _tap(tester, 'OK');
      expect(result, DateTime(2025, 7, 4));
    });

    testWidgets(
      'keyboard navigation moves cursor across months, years, Home, and RTL',
      (tester) async {
        DateTime? result;
        await _host(tester, (context) async {
          result = await MDatePicker.show(
            context,
            anchor: .widget(context),
            initial: DateTime(2024, 1, 31),
            first: DateTime(2023, 2, 28),
            last: DateTime(2024, 3, 1),
          );
        });

        Future<void> key(LogicalKeyboardKey k) async {
          await tester.sendKeyEvent(k);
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

        // In RTL, ArrowLeft advances +1 day.
        await _host(tester, (context) {
          MDatePicker.show(
            context,
            initial: DateTime(2024, 2, 15),
            first: DateTime(2024, 1, 1),
            last: DateTime(2024, 12, 31),
          );
        }, rtl: true);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump();
        expect(
          tester.getSemantics(find.text('16')).flagsCollection.isFocused ==
              .isTrue,
          isTrue,
        );
      },
    );
  });

  group('MDateRangePicker', () {
    testWidgets(
      'supports reverse-order and same-day range selection and Clear',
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

        expect(canConfirm(), isFalse);
        // Pick later date (20th) then earlier date (1st) -> normalizes.
        await _tap(tester, '20');
        expect(canConfirm(), isFalse);
        await _tap(tester, '1');
        expect(find.text('20 days'), findsOneWidget);
        expect(canConfirm(), isTrue);
        await _tap(tester, 'OK');
        expect(result?.range, (
          start: DateTime(2024, 12, 1),
          end: DateTime(2024, 12, 20),
        ));

        // Same-day range, then Clear resets.
        await _tap(tester, 'Open');
        await _tap(tester, '10');
        await _tap(tester, '10');
        expect(find.text('1 day'), findsOneWidget);
        await _tap(tester, 'Clear');
        expect(canConfirm(), isFalse);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(result, isNull);
      },
    );

    testWidgets('text input mode validates bounds and start/end order', (
      tester,
    ) async {
      MDateRangeResult? result;
      await _host(tester, (context) async {
        result = await MDateRangePicker.show(
          context,
          first: DateTime(2015),
          last: DateTime(2024, 3),
          initial: (start: DateTime(2024, 2, 28), end: DateTime(2024, 3)),
        );
      }, locale: const Locale('en', 'GB'));

      await tester.tap(find.byIcon(LucideIcons.keyboard));
      await tester.pumpAndSettle();
      final fields = find.byType(EditableText);

      await tester.enterText(fields.first, '31/02/2024');
      await tester.pump();
      expect(
        find.text('Enter a date within the allowed range'),
        findsOneWidget,
      );

      await tester.enterText(fields.first, '29/02/2024');
      await tester.enterText(fields.last, '28/02/2024');
      await tester.pump();
      expect(find.text('End precedes start'), findsOneWidget);

      await tester.enterText(fields.last, '29/02/2024');
      await tester.pump();
      await _tap(tester, 'OK');
      expect(result?.range, (
        start: DateTime(2024, 2, 29),
        end: DateTime(2024, 2, 29),
      ));
    });
  });

  group('MTimePicker', () {
    testWidgets('validates 24-hour input and returns confirmed time', (
      tester,
    ) async {
      ({int hour, int minute})? result;
      await _host(tester, (context) async {
        result = await MTimePicker.show(context, hour: 13, minute: 42);
      });

      final fields = find.byType(EditableText);
      await tester.enterText(fields.first, '24');
      await tester.pump();
      expect(find.text('Use 00–23'), findsOneWidget);

      await tester.enterText(fields.first, '23');
      await tester.enterText(fields.last, '59');
      await tester.pump();
      await _tap(tester, 'OK');
      expect(result, (hour: 23, minute: 59));
    });
  });
}
