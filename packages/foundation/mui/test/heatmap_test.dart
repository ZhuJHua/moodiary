import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

final _grid = find.descendant(
  of: find.byType(MHeatmap),
  matching: find.byType(CustomPaint),
);

List<Paint> _cells(WidgetTester tester) {
  final canvas = TestRecordingCanvas();
  tester
      .widget<CustomPaint>(_grid)
      .painter!
      .paint(canvas, tester.getSize(_grid));
  return [
    for (final call in canvas.invocations)
      if (call.invocation.memberName == #drawRRect)
        call.invocation.positionalArguments.last as Paint,
  ].where((p) => p.style == PaintingStyle.fill).toList();
}

Future<void> _tap(WidgetTester tester, int col, int row) =>
    tester.tapAt(tester.getTopLeft(_grid) + Offset(col * 14 + 7, row * 14 + 7));

Future<void> _pumpHeatmap(
  WidgetTester tester, {
  required DateTime endDate,
  DateTime? startDate,
  int weeks = 26,
  Map<DateTime, int> levels = const {},
  Color? Function(DateTime)? colorOf,
  DateTime? selected,
  ValueChanged<DateTime>? onDaySelected,
  ValueChanged<DateTime>? onMonthSelected,
  String Function(DateTime)? monthLabel,
  TextDirection direction = TextDirection.ltr,
  double? width,
}) => tester.pumpWidget(
  MuiTestApp(
    home: Directionality(
      textDirection: direction,
      child: MScaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: MHeatmap(
              startDate: startDate,
              endDate: endDate,
              weeks: weeks,
              levels: levels,
              colorOf: colorOf,
              selected: selected,
              onDaySelected: onDaySelected,
              onMonthSelected: onMonthSelected,
              monthLabel: monthLabel ?? (m) => 'm${m.month}',
              semanticsLabel: 'heatmap',
            ),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  group('grid and selection', () {
    testWidgets(
      'renders cells through endDate and scrolls to latest on empty data',
      (tester) async {
        final today = DateTime(2026, 8, 17);
        await _pumpHeatmap(
          tester,
          endDate: today,
          weeks: 4,
          levels: {today: 3},
        );
        expect(_cells(tester), hasLength(4 * 7 - 5));

        await tester.pumpWidget(const SizedBox.shrink());
        await _pumpHeatmap(tester, endDate: today, width: 200);
        final scrollable = tester.widget<Scrollable>(
          find.descendant(
            of: find.byType(MHeatmap),
            matching: find.byType(Scrollable),
          ),
        );
        expect(
          scrollable.controller!.position.pixels,
          scrollable.controller!.position.maxScrollExtent,
        );
        expect(scrollable.controller!.position.maxScrollExtent, greaterThan(0));
      },
    );

    testWidgets(
      'supports colorOf overrides, day tap, and month label selection',
      (tester) async {
        final end = DateTime(2026, 8, 17);
        final colored = DateTime(2026, 8, 16);
        DateTime? selectedDay;
        await _pumpHeatmap(
          tester,
          endDate: end,
          weeks: 1,
          levels: {colored: 1, end: 4},
          colorOf: (d) => d == colored ? const Color(0xFF123456) : null,
          selected: colored,
          onDaySelected: (d) => selectedDay = d,
        );
        final cells = _cells(tester);
        expect(cells, hasLength(2));
        expect(cells.first.color, isSameColorAs(const Color(0xFF123456)));
        expect(
          cells.last.color,
          isSameColorAs(MHeatmap.emptyColor(tester.element(_grid))),
        );
        await _tap(tester, 0, 1);
        expect(selectedDay, end);

        DateTime? selectedMonth;
        await _pumpHeatmap(
          tester,
          endDate: DateTime(2026, 3, 31),
          weeks: 10,
          onMonthSelected: (m) => selectedMonth = m,
        );
        expect(find.text('m1'), findsNothing);
        await tester.tap(find.text('m2'));
        expect(selectedMonth, DateTime(2026, 2));
        await tester.tap(find.text('m3'));
        expect(selectedMonth, DateTime(2026, 3));
      },
    );

    testWidgets('bounds cells to startDate..endDate and ignores padding taps', (
      tester,
    ) async {
      final visited = <DateTime>[];
      final start = DateTime(2026);
      final end = DateTime(2026, 1, 10);
      DateTime? selected;
      await _pumpHeatmap(
        tester,
        startDate: start,
        endDate: end,
        weeks: 2,
        colorOf: (d) {
          visited.add(d);
          return null;
        },
        onDaySelected: (d) => selected = d,
      );
      expect(visited, [for (var d = 1; d <= 10; d++) DateTime(2026, 1, d)]);
      expect(find.text('m12'), findsNothing);
      expect(_cells(tester), hasLength(10));

      await _tap(tester, 0, 3);
      expect(selected, isNull);
      await _tap(tester, 0, 4);
      expect(selected, start);
      await _tap(tester, 1, 6);
      expect(selected, end);
    });

    testWidgets('RTL mirrors grid taps and month label order', (tester) async {
      final start = DateTime(2026, 8, 15);
      final end = DateTime(2026, 8, 17);
      final tapped = <DateTime>[];
      await _pumpHeatmap(
        tester,
        startDate: start,
        endDate: end,
        weeks: 2,
        direction: .rtl,
        onDaySelected: tapped.add,
      );
      await _tap(tester, 0, 2);
      await _tap(tester, 1, 5);
      await _tap(tester, 1, 6);
      await _tap(tester, 0, 1);
      expect(tapped, [start, end]);

      await _pumpHeatmap(
        tester,
        endDate: DateTime(2026, 3, 31),
        weeks: 10,
        direction: .rtl,
      );
      expect(
        tester.getCenter(find.text('m2')).dx,
        greaterThan(tester.getCenter(find.text('m3')).dx),
      );
    });
  });

  group('MHeatmapLegend', () {
    testWidgets('renders labels with default and custom swatch colors', (
      tester,
    ) async {
      const custom = [Color(0xFFFF0000), Color(0xFF00FF00), Color(0xFF0000FF)];
      for (final colors in [null, custom]) {
        await tester.pumpWidget(
          MuiTestApp(
            home: MScaffold(
              body: MHeatmapLegend(
                lessLabel: 'Less',
                moreLabel: 'More',
                colors: colors,
              ),
            ),
          ),
        );
        final legend = find.byType(MHeatmapLegend);
        final swatches = find.descendant(
          of: legend,
          matching: find.byType(Container),
        );
        final expected =
            colors ??
            [
              for (var i = 0; i < 5; i++)
                MHeatmap.levelColor(tester.element(legend), i),
            ];
        expect(find.text('Less'), findsOneWidget);
        expect(find.text('More'), findsOneWidget);
        expect(
          tester
              .widgetList<Container>(swatches)
              .map((s) => (s.decoration! as BoxDecoration).color),
          expected,
        );
      }
    });

    testWidgets(
      'fitWidth scales 53 weeks into a 650px desktop container without overflow',
      (tester) async {
        await tester.pumpWidget(
          MuiTestApp(
            home: MScaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 650,
                  child: MHeatmap(
                    startDate: DateTime(2026, 1, 1),
                    endDate: DateTime(2026, 12, 31),
                    weeks: 53,
                    fitWidth: true,
                    monthLabel: (m) => 'm${m.month}',
                    semanticsLabel: 'year',
                  ),
                ),
              ),
            ),
          ),
        );
        final scrollable = tester.widget<Scrollable>(
          find.descendant(
            of: find.byType(MHeatmap),
            matching: find.byType(Scrollable),
          ),
        );
        expect(scrollable.controller!.position.maxScrollExtent, 0);
        expect(tester.getSize(_grid).width, closeTo(650, 0.01));
      },
    );
  });
}
