import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_diary/src/presentation/calendar/calendar_page.dart';
import 'package:moodiary_diary/src/presentation/widget/today_glyph.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

import 'support/pump.dart';

class _Dashboard extends DashboardController {
  @override
  Future<DashboardStats> build() async => DashboardStats(
    journalDays: 0,
    diaryCount: 0,
    wordCount: 0,
    categoryCount: 0,
    streakDays: 0,
    thisMonthCount: 0,
    tagCount: 0,
    byDay: {
      DateTime(DateTime.now().year, DateTime.now().month, 1): const DayWriting(
        count: 1,
        words: 1,
        level: 1,
        ids: [],
        coverName: null,
        coverIsVideo: false,
        categoryId: 'work',
        preview: 'Entry',
      ),
    },
    lastYearCount: 0,
  );
}

void main() {
  setUpAll(setupPluralResolvers);

  testWidgets('calendar today glyph follows selection and returns to today', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      muiTestApp(
        const CalendarPage(),
        wrapScaffold: false,
        overrides: [dashboardControllerProvider.overrideWith(_Dashboard.new)],
      ),
    );
    await tester.pumpAndSettle();
    final today = DateTime.now();
    final other = today.day == 1 ? 2 : 1;
    expect(tester.widget<TodayGlyph>(find.byType(TodayGlyph)).day, today.day);
    expect(tester.getSize(find.byType(TodayGlyph)), const Size(24, 24));
    await tester.tap(find.text('$other').hitTestable().first);
    await tester.pumpAndSettle();
    expect(tester.widget<TodayGlyph>(find.byType(TodayGlyph)).day, other);
    await tester.tap(find.byTooltip(l10n.diary.calendarBackToToday));
    await tester.pumpAndSettle();
    expect(tester.widget<TodayGlyph>(find.byType(TodayGlyph)).day, today.day);
    await tester.tap(find.byTooltip(l10n.diary.calendarYearView));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(l10n.diary.calendarBackToToday));
    await tester.pumpAndSettle();
    expect(tester.widget<TodayGlyph>(find.byType(TodayGlyph)).day, today.day);
    expect(tester.takeException(), isNull);
  });

  for (final (size, wide) in [
    (const Size(800, 600), true),
    (const Size(800, 375), true),
    (const Size(390, 844), false),
    (const Size(375, 667), false),
  ]) {
    testWidgets(
      'month grid fits a ${size.width.toInt()}x${size.height.toInt()} window',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          muiTestApp(
            const CalendarPage(),
            wrapScaffold: false,
            overrides: [
              dashboardControllerProvider.overrideWith(_Dashboard.new),
            ],
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'no overflow');
        final grid = tester.widget<GridView>(find.byType(GridView).first);
        final delegate =
            grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
        final entryCell = find.ancestor(
          of: find.text('Entry'),
          matching: find.byType(MInkWell),
        );
        expect(
          tester.getSize(entryCell.first).height,
          greaterThanOrEqualTo(44),
        );
        if (wide) {
          expect(
            tester.getSize(find.text('Entry').hitTestable().first).height,
            greaterThan(0),
          );
          if (size.height == 375) {
            final gridFinder = find.byType(GridView).first;
            await tester.drag(gridFinder, const Offset(0, -160));
            await tester.pumpAndSettle();
            final scroll = tester.state<ScrollableState>(
              find
                  .descendant(of: gridFinder, matching: find.byType(Scrollable))
                  .first,
            );
            expect(scroll.position.pixels, greaterThan(0));
          }
          expect(delegate.childAspectRatio, greaterThan(46 / 54));
        } else {
          // Portrait phones keep the default cell shape.
          expect(delegate.childAspectRatio, closeTo(46 / 54, 1e-9));
        }
      },
    );
  }
}
