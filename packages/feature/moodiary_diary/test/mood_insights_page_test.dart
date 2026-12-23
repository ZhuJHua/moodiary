import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/presentation/mood_insights/desktop_mood_insights_page.dart';
import 'package:moodiary_diary/src/presentation/mood_insights/mobile_mood_insights_page.dart';
import 'package:moodiary_diary/src/presentation/mood_insights/mood_calendar.dart';
import 'package:moodiary_diary/src/presentation/mood_insights/mood_patterns.dart';
import 'package:moodiary_diary/src/presentation/mood_insights/mood_period_controller.dart';
import 'package:moodiary_diary/src/presentation/mood_insights/mood_period_header.dart';
import 'package:moodiary_diary/src/presentation/mood_insights/mood_period_picker.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_entry_tile.dart';
import 'package:moodiary_diary/src/presentation/widget/today_glyph.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart' show Override;

import 'support/pump.dart';

final _clock = Clock.fixed(DateTime(2026, 6, 17, 12));

void _testWidgets(String description, WidgetTesterCallback body) =>
    testWidgets(description, (tester) => withClock(_clock, () => body(tester)));

final _grid = find.descendant(
  of: find.byType(MHeatmap),
  matching: find.byType(CustomPaint),
);

List<Invocation> _gridDraws(WidgetTester tester) {
  final canvas = TestRecordingCanvas();
  tester
      .widget<CustomPaint>(_grid)
      .painter!
      .paint(canvas, tester.getSize(_grid));
  return [for (final call in canvas.invocations) call.invocation];
}

Future<void> _tapEdgeDay(WidgetTester tester, {bool first = false}) async {
  final map = find.byType(MHeatmap);
  await tester.ensureVisible(map);
  final heatmap = tester.widget<MHeatmap>(map);
  final scroll = tester
      .state<ScrollableState>(
        find.descendant(of: map, matching: find.byType(Scrollable)),
      )
      .position;
  scroll.jumpTo(first ? scroll.maxScrollExtent : scroll.minScrollExtent);
  await tester.pumpAndSettle();
  final day = first ? heatmap.startDate! : heatmap.endDate;
  final rect = tester.getRect(_grid);
  final slot = rect.height / 7;
  await tester.tapAt(
    Offset(
      first ? rect.left + slot / 2 : rect.right - slot / 2,
      rect.top + (tester.element(map).weekdayOffset(day) + .5) * slot,
    ),
  );
}

class _Repository implements MoodInsightsRepository {
  Completer<List<MoodInsightEntry>>? pending;
  List<MoodInsightEntry> rows = [];
  final queries = <({DateTime start, DateTime end})>[];
  @override
  Future<List<MoodInsightEntry>> entries(DateTime start, DateTime end) async {
    queries.add((start: start, end: end));
    if (pending case final request?) return request.future;
    return rows
        .where((e) => !e.time.isBefore(start) && e.time.isBefore(end))
        .toList();
  }

  @override
  Future<DateTime?> earliestEntry() async => rows.isEmpty
      ? null
      : rows.map((e) => e.time).reduce((a, b) => a.isBefore(b) ? a : b);

  @override
  Future<List<MoodInsightEntry>> allVisibleEntries() async => rows;

  @override
  Future<bool> hasRecordedMood() async => rows.any((e) => e.mood != null);
}

class _Diaries implements DiaryRepository {
  Completer<List<Diary>>? pending;
  List<Diary> rows = [];
  @override
  Future<List<Diary>> getDiariesByIds(List<String> ids) async =>
      rows.where((d) => ids.contains(d.id)).toList();
  @override
  Future<List<Diary>> getDiariesByDateRange(
    DateTime start,
    DateTime end, {
    bool visibleOnly = true,
  }) async => pending == null ? rows : pending!.future;
  @override
  Stream<DiaryEvent> get diaryEvents => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Diary _textDiary(String text) => Diary.empty(type: .tiptap)
    .copyWith(content: TiptapContent.wrapPlainText(text), contentText: text);

void main() {
  _testWidgets(
    'diary changes refresh the current period once and stop after disposal',
    (tester) async {
      final events = StreamController<DiaryEvent>.broadcast();
      final repo = _Repository();
      final period = MoodPeriodController(repo, events.stream, DateTime.monday);
      expect((await period.future).scope, MoodInsightsScope.month);
      events.add(const DiaryEvent.deleted('one'));
      await tester.pump(const Duration(milliseconds: 100));
      period.jump(DateTime(2025), .year);
      events.add(const DiaryEvent.deleted('two'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(repo.queries, hasLength(2));
      await tester.pump(const Duration(milliseconds: 50));
      expect(repo.queries, hasLength(3));
      expect(repo.queries.last, repo.queries[1]);
      expect((await period.future).scope, MoodInsightsScope.year);
      events.add(const DiaryEvent.deleted('three'));
      await tester.pump();
      period.dispose();
      expect(events.hasListener, isFalse);
      await tester.pump(const Duration(milliseconds: 300));
      expect(repo.queries, hasLength(3));
      await events.close();
    },
  );

  setUpAll(() async {
    setupPluralResolvers();
    // Load deferred translations outside the widget tests' fake async clock.
    await LocaleSettings.setLocale(AppLocale.en);
    await LocaleSettings.setLocale(AppLocale.zh);
  });
  late _Repository repository;
  late _Diaries diaries;
  late List<Override> overrides;
  setUp(() {
    repository = _Repository();
    diaries = _Diaries();
    overrides = [
      moodInsightsRepositoryProvider.overrideWithValue(repository),
      diaryRepositoryProvider.overrideWithValue(diaries),
    ];
  });

  for (final narrow in [false, true]) {
    _testWidgets(
      'desktop filters hydrated entries and drills into days and periods (narrow: $narrow)',
      (tester) async {
        if (narrow) {
          await LocaleSettings.setLocale(AppLocale.en);
          addTearDown(() => LocaleSettings.setLocale(AppLocale.zh));
        }
        tester.view.physicalSize = narrow
            ? const Size(810, 560)
            : const Size(1200, 860);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final today = moodDayKey(clock.now());
        repository.rows = [
          MoodInsightEntry(id: 'a', time: today, mood: .great),
          MoodInsightEntry(
            id: 'b',
            time: moodDayOffset(today, -1),
            mood: .okay,
          ),
        ];
        diaries.rows = [
          _textDiary('First').copyWith(id: 'a'),
          _textDiary('Second').copyWith(id: 'b'),
        ];
        String? opened;
        DateTime? calendar;
        await tester.pumpWidget(
          muiTestApp(
            DesktopMoodInsightsPage(
              details: true,
              showDetails: () {},
              calendar: (date) => calendar = date,
              create: (_) {},
              onOpenDiary: (id) => opened = id,
            ),
            overrides: overrides,
            density: const MuiDensity.pointer(),
            brightness: narrow ? .light : .dark,
            locale: narrow ? const Locale('en') : const Locale('zh'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Second'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey(DiaryMood.great)));
        await tester.pumpAndSettle();
        expect(find.text('Second'), findsNothing);
        await tester.tap(find.text('First'));
        expect(opened, 'a');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Second'), findsOneWidget);
        await tester.tap(find.text(l10n.insights.week));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(today)));
        await tester.pumpAndSettle();
        expect(find.text('Second'), findsNothing);
        await tester.tap(find.text(l10n.insights.inCalendar));
        expect(calendar, today);
        await tester.tap(find.text(l10n.insights.year));
        await tester.pumpAndSettle();
        expect(find.byType(MHeatmap), findsOneWidget);
        await tester.tap(find.byTooltip(l10n.insights.previousPeriod));
        await tester.pumpAndSettle();
        expect(find.text(l10n.insights.empty), findsOneWidget);
        await tester.tap(find.byIcon(LucideIcons.chevronDown).first);
        await tester.pumpAndSettle();
        expect(find.byType(MoodPeriodPicker), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      },
    );
  }

  Future<void> openPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final today = moodDayKey(clock.now());
    repository.rows = [
      for (var year = today.year - 2; year <= today.year; year++)
        for (var month = 1; month <= 12; month++)
          if (!DateTime(year, month).isAfter(today))
            MoodInsightEntry(
              id: '$year-$month',
              time: DateTime(year, month),
              mood: month == 1 ? .awful : .great,
            ),
      MoodInsightEntry(id: 'today', time: today, mood: .good),
    ];
    await tester.pumpWidget(
      muiTestApp(
        const MobileMoodInsightsPage(),
        wrapScaffold: false,
        overrides: overrides,
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final locale in AppLocale.values) {
    for (final brightness in Brightness.values) {
      for (final palette in MoodPalette.values) {
        _testWidgets('$locale $brightness $palette calendar footer scale', (
          tester,
        ) async {
          await LocaleSettings.setLocale(locale);
          addTearDown(() => LocaleSettings.setLocale(AppLocale.zh));
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final today = moodDayKey(clock.now());
          repository.rows = [
            MoodInsightEntry(id: 'today', time: today, mood: .good),
          ];
          final theme = buildMuiTheme(
            brightness: brightness,
            accent: MuiAccent.purple,
          );
          await tester.pumpWidget(
            muiTestApp(
              MuiTheme(
                data: theme,
                child: MoodPaletteScope(
                  palette: palette,
                  child: const MobileMoodInsightsPage(),
                ),
              ),
              wrapScaffold: false,
              locale: locale.flutterLocale,
              overrides: overrides,
            ),
          );
          await tester.pumpAndSettle();
          for (final scope in [
            MoodInsightsScope.month,
            MoodInsightsScope.year,
          ]) {
            if (scope == .year) {
              // The lazy list can dispose the header while viewing the footer.
              await tester.scrollUntilVisible(
                find.text(l10n.insights.year),
                -300,
                scrollable: find.byType(Scrollable).first,
              );
              // Scrolling up can stop with the header under the page's bar.
              await tester.ensureVisible(find.text(l10n.insights.year));
              await tester.pumpAndSettle();
              await tester.tap(find.text(l10n.insights.year));
              await tester.pumpAndSettle();
            }
            final legend = find.byType(MHeatmapLegend);
            expect(legend, findsOneWidget);
            final scale = tester.widget<MHeatmapLegend>(legend);
            expect(scale.lessLabel, l10n.common.moodAwful);
            expect(scale.moreLabel, l10n.common.moodGreat);
            expect(scale.colors, [
              for (final mood in DiaryMood.values)
                palette.color(mood, theme.colors),
            ]);
            Future<void> tapToday() async {
              if (scope == .month) {
                final day = find.descendant(
                  of: find.byType(MoodCalendar),
                  matching: find.text('${today.day}'),
                );
                await tester.ensureVisible(day);
                await tester.pumpAndSettle();
                await tester.tap(day);
              } else {
                await _tapEdgeDay(tester);
              }
            }

            await tapToday();
            await tester.pumpAndSettle();
            final detail = find.text(
              l10n.insights.dayDetail(
                date: TimeFormat.monthDay(today),
                level: l10n.common.moodGood,
              ),
            );
            expect(detail, findsOneWidget);
            final view = find.text(l10n.insights.view);
            expect(view, findsOneWidget);
            await tester.ensureVisible(view);
            await tester.pumpAndSettle();
            expect(
              tester.getCenter(detail).dy,
              closeTo(tester.getCenter(legend).dy, 1),
            );
            expect(
              tester.getCenter(view).dy,
              closeTo(tester.getCenter(legend).dy, 1),
            );
            expect(
              tester.getRect(detail).right,
              lessThanOrEqualTo(tester.getRect(view).left),
            );
            expect(
              tester.getRect(view).right,
              lessThan(tester.getRect(legend).left),
            );
            await tapToday();
            await tester.pumpAndSettle();
            expect(legend, findsOneWidget);
            expect(detail, findsNothing);
            expect(view, findsNothing);
            expect(tester.takeException(), isNull);
          }
        });
      }
    }
  }

  final periodButton = find.byKey(const ValueKey('insights-period-picker'));
  Finder cell(DateTime date) =>
      find.byKey(ValueKey('period-${date.year}-${date.month}'));
  Future<void> openPicker(WidgetTester tester) async {
    await tester.ensureVisible(periodButton);
    await tester.tap(periodButton);
    await tester.pumpAndSettle();
  }

  for (final locale in AppLocale.values) {
    for (final (scope, start, end, zhEyebrow, zhLabel, enEyebrow, enLabel) in [
      (
        MoodInsightsScope.month,
        DateTime(2026, 10),
        DateTime(2026, 11),
        '2026年',
        '10月',
        '2026',
        'Oct',
      ),
      (
        MoodInsightsScope.year,
        DateTime(2026),
        DateTime(2027),
        '',
        '2026年',
        '',
        '2026',
      ),
      (
        MoodInsightsScope.week,
        DateTime(2026, 10, 18),
        DateTime(2026, 10, 25),
        '2026年10月',
        '18 – 24日',
        'Oct 2026',
        '18 – 24',
      ),
      (
        MoodInsightsScope.week,
        DateTime(2026, 9, 28),
        DateTime(2026, 10, 5),
        '2026年',
        '9月28日 – 10月4日',
        '2026',
        'Sep 28 – Oct 4',
      ),
      (
        MoodInsightsScope.week,
        DateTime(2025, 12, 28),
        DateTime(2026, 1, 4),
        '2025 – 2026年',
        '12月28日 – 1月3日',
        '2025 – 2026',
        'Dec 28 – Jan 3',
      ),
    ]) {
      _testWidgets('$locale $scope $start header labels and picker target', (
        tester,
      ) async {
        await LocaleSettings.setLocale(locale);
        addTearDown(() => LocaleSettings.setLocale(AppLocale.zh));
        var picked = false;
        MoodInsightsScope? changed;
        await tester.pumpWidget(
          muiTestApp(
            MoodPeriodHeader(
              scope: scope,
              start: start,
              end: end,
              onPickPeriod: () => picked = true,
              onChanged: (scope) => changed = scope,
            ),
            locale: locale.flutterLocale,
            overrides: overrides,
          ),
        );
        await tester.pumpAndSettle();
        final eyebrow = tester.widget<Text>(
          find.byKey(const ValueKey('insights-period-eyebrow')),
        );
        final label = tester.widget<Text>(
          find.byKey(const ValueKey('insights-period-label')),
        );
        expect(eyebrow.data, locale == AppLocale.zh ? zhEyebrow : enEyebrow);
        expect(label.data, locale == AppLocale.zh ? zhLabel : enLabel);
        expect(
          tester
              .getSize(find.byKey(const ValueKey('insights-period-eyebrow')))
              .height,
          greaterThan(0),
        );
        expect(label.style?.fontFeatures, const [FontFeature.tabularFigures()]);
        await tester.tap(periodButton);
        expect(picked, isTrue);
        await tester.tap(find.text(l10n.insights.week));
        expect(changed, MoodInsightsScope.week);
        expect(tester.takeException(), isNull);
      });
    }

    for (final scale in [1.0, 3.0]) {
      _testWidgets('$locale header fits at text scale $scale', (tester) async {
        await LocaleSettings.setLocale(locale);
        addTearDown(() => LocaleSettings.setLocale(AppLocale.zh));
        await tester.pumpWidget(
          muiTestApp(
            MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Center(
                child: SizedBox(
                  width: 366,
                  child: MoodPeriodHeader(
                    scope: .month,
                    start: DateTime(2026, 10),
                    end: DateTime(2026, 11),
                    onPickPeriod: () {},
                    onChanged: (_) {},
                  ),
                ),
              ),
            ),
            locale: locale.flutterLocale,
            overrides: overrides,
          ),
        );
        await tester.pumpAndSettle();
        final period = tester.getRect(periodButton);
        final control = tester.getRect(
          find.byType(MSegmentedControl<MoodInsightsScope>),
        );
        final header = tester.getRect(find.byType(MoodPeriodHeader));
        if (scale == 1) {
          expect(control.top, lessThan(period.bottom));
        } else {
          expect(control.top, greaterThanOrEqualTo(period.bottom));
        }
        expect(control.right, lessThanOrEqualTo(header.right));
        expect(period.right, lessThanOrEqualTo(header.right));
        expect(tester.takeException(), isNull);
      });
    }

    _testWidgets('$locale empty, error and retry states', (tester) async {
      await LocaleSettings.setLocale(locale);
      addTearDown(() => LocaleSettings.setLocale(AppLocale.zh));
      await tester.pumpWidget(
        muiTestApp(
          const MobileMoodInsightsPage(),
          wrapScaffold: false,
          locale: locale.flutterLocale,
          overrides: overrides,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.insights.empty), findsOneWidget);
      repository.pending = Completer();
      await tester.tap(find.text(l10n.insights.year));
      await tester.pump();
      repository.pending!.completeError(StateError('load failed'));
      await tester.pumpAndSettle();
      expect(find.text(l10n.insights.loadError), findsOneWidget);
      repository.pending = null;
      await tester.tap(find.text(l10n.insights.retry));
      await tester.pumpAndSettle();
      expect(find.text(l10n.insights.empty), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final year in [2000, 2023, 2024]) {
    _testWidgets(
      'year heatmap covers every day of $year with rounded mood colors',
      (tester) async {
        final start = DateTime(year);
        final end = DateTime(year, 12, 31);
        final count = DateTime.utc(year + 1)
            .difference(DateTime.utc(year))
            .inDays;
        final recorded = DateTime(year, 2, 28);
        final colors = buildMuiTheme(
          brightness: .dark,
          accent: MuiAccent.purple,
        );
        DateTime? selected;
        await tester.pumpWidget(
          muiTestApp(
            MuiTheme(
              data: colors,
              child: MoodPaletteScope(
                palette: .blueOrange,
                child: MoodCalendar(
                  scope: .year,
                  start: start,
                  days: moodDays([
                    MoodInsightEntry(id: 'a', time: recorded, mood: .awful),
                    MoodInsightEntry(id: 'b', time: recorded, mood: .great),
                    MoodInsightEntry(id: 'unset', time: DateTime(year, 3)),
                  ]),
                  selected: recorded,
                  onSelected: (day) => selected = day,
                ),
              ),
            ),
            overrides: overrides,
          ),
        );
        final map = find.byType(MHeatmap);
        final heatmap = tester.widget<MHeatmap>(map);
        expect(heatmap.startDate, start);
        expect(heatmap.endDate, end);
        expect(
          tester.getSize(_grid).width / (tester.getSize(_grid).height / 7),
          ((start.weekday - DateTime.monday) % 7 + count - 1) ~/ 7 + 1,
        );
        expect(heatmap.selected, recorded);
        expect(heatmap.emptyCell, MHeatmapEmptyCell.dashed);
        expect(
          heatmap.colorOf!(recorded),
          MoodPalette.blueOrange.color(.okay, colors.colors),
        );
        expect(heatmap.colorOf!(start), isNull);
        expect(heatmap.colorOf!(DateTime(year, 3)), isNull);
        final draws = _gridDraws(tester);
        expect(
          draws.where((call) => call.memberName == #drawPath),
          hasLength(count - 1),
        );
        final fills = draws.where(
          (call) =>
              call.memberName == #drawRRect &&
              (call.positionalArguments.last as Paint).style ==
                  PaintingStyle.fill,
        );
        final fill = fills.single.positionalArguments;
        expect(
          (fill.last as Paint).color,
          isSameColorAs(heatmap.colorOf!(recorded)!),
        );
        final rect = (fill.first as RRect).outerRect;
        final slot = tester.getSize(_grid).height / 7;
        expect(rect.center.dx, greaterThan(slot));
        await _tapEdgeDay(tester, first: true);
        expect(selected, start);
        await _tapEdgeDay(tester);
        expect(selected, end);
        expect(tester.takeException(), isNull);
      },
    );
  }

  _testWidgets('year heatmap selection opens the day footer and diary sheet', (
    tester,
  ) async {
    final today = moodDayKey(clock.now());
    repository.rows = [MoodInsightEntry(id: 'today', time: today, mood: .good)];
    await tester.pumpWidget(
      muiTestApp(
        const MobileMoodInsightsPage(),
        wrapScaffold: false,
        overrides: overrides,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.insights.year));
    await tester.pumpAndSettle();
    expect(find.text(l10n.insights.view), findsNothing);
    expect(l10n.insights.yearPixels, '全年');
    expect(l10n.insights.monthlyTrend, '每月');
    final description = l10n.insights.dayDetail(
      date: TimeFormat.monthDay(today),
      level: DiaryMood.good.labelOf(l10n),
    );
    final heatmap = tester.widget<MHeatmap>(find.byType(MHeatmap));
    expect(heatmap.endDate, today);
    expect(heatmap.startDate, DateTime(today.year));
    expect(
      heatmap.colorOf!(today),
      DiaryMood.good.colorOf(tester.element(find.byType(MHeatmap))),
    );
    await _tapEdgeDay(tester);
    await tester.pumpAndSettle();
    expect(find.text(description), findsOneWidget);
    expect(find.text(l10n.insights.view), findsOneWidget);
    diaries.rows = [_textDiary('Year heatmap diary')];
    await tester.ensureVisible(find.text(l10n.insights.view));
    await tester.tap(find.text(l10n.insights.view));
    await tester.pumpAndSettle();
    expect(find.text('Year heatmap diary'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final scope in MoodInsightsScope.values) {
    _testWidgets('$scope opens its picker and jumps to the selected period', (
      tester,
    ) async {
      await openPage(tester);
      final today = moodDayKey(clock.now());
      final scopeLabel = switch (scope) {
        .week => l10n.insights.week,
        .month => l10n.insights.month,
        .year => l10n.insights.year,
      };
      await tester.tap(find.text(scopeLabel));
      await tester.pumpAndSettle();
      await openPicker(tester);
      expect(
        find.text(switch (scope) {
          .week => l10n.insights.selectWeek,
          .month => l10n.insights.selectMonth,
          .year => l10n.insights.selectYear,
        }),
        findsOneWidget,
      );
      final target = switch (scope) {
        .week => DateTime(today.year, today.month),
        .month => DateTime(today.year, 1),
        .year => DateTime(today.year - 1),
      };
      final choice = scope == .week
          ? find.byKey(ValueKey('week-day-${target.year}-${target.month}-1'))
          : cell(target);
      await tester.tap(choice);
      await tester.pumpAndSettle();
      expect(find.byType(MSheetScaffold<DateTime>), findsNothing);
      expect(
        repository.queries.last.end,
        moodPeriodBounds(target, scope, DateTime.monday).end,
      );
      if (scope != .week) {
        expect(
          tester.widget<MoodCalendar>(find.byType(MoodCalendar)).start,
          target,
        );
      }
      if (scope == .month) {
        expect(
          find.descendant(
            of: periodButton,
            matching: find.text('${target.month}月'),
          ),
          findsOneWidget,
        );
        final calendar = tester.widget<MoodCalendar>(find.byType(MoodCalendar));
        expect(calendar.days[target]!.level, DiaryMood.awful);
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final scope in [MoodInsightsScope.month, MoodInsightsScope.year]) {
    _testWidgets('$scope selected picker label uses onSelected', (
      tester,
    ) async {
      await openPage(tester);
      if (scope == .year) {
        await tester.tap(find.text(l10n.insights.year));
        await tester.pumpAndSettle();
      }
      await openPicker(tester);
      final today = moodDayKey(clock.now());
      final selected = moodPeriodBounds(today, scope, DateTime.monday).start;
      final selectedCell = cell(selected);
      final colorScheme = tester.element(selectedCell).theme.colors;
      final selectedLabel = tester.widget<Text>(
        find.descendant(of: selectedCell, matching: find.byType(Text)),
      );
      expect(selectedLabel.style?.color, colorScheme.onSelected);
      final other = scope == .year
          ? DateTime(today.year - 1)
          : DateTime(today.year, today.month == 1 ? 2 : 1);
      final otherLabel = tester.widget<Text>(
        find.descendant(of: cell(other), matching: find.byType(Text)),
      );
      expect(otherLabel.style?.color, colorScheme.text);
    });
  }

  _testWidgets('week picker highlighted row numbers use onSelected', (
    tester,
  ) async {
    await openPage(tester);
    await tester.tap(find.text(l10n.insights.week));
    await tester.pumpAndSettle();
    await openPicker(tester);
    final today = moodDayKey(clock.now());
    final selectedWeek = moodPeriodBounds(today, .week, DateTime.monday).start;
    Finder dayCell(DateTime day) =>
        find.byKey(ValueKey('week-day-${day.year}-${day.month}-${day.day}'));
    final colorScheme = tester.element(dayCell(today)).theme.colors;
    final month = DateTime(today.year, today.month);
    final firstWeek = moodPeriodBounds(month, .week, DateTime.monday).start;
    final end = DateTime(today.year, today.month + 1);
    for (
      var week = firstWeek;
      week.isBefore(end);
      week = moodDayOffset(week, 7)
    ) {
      for (var i = 0; i < 7; i++) {
        final number = tester.widget<Text>(
          find.descendant(
            of: dayCell(moodDayOffset(week, i)),
            matching: find.byType(Text),
          ),
        );
        expect(
          number.style?.color,
          week == selectedWeek ? colorScheme.onSelected : colorScheme.text,
        );
      }
    }
  });

  _testWidgets('month picker bounds and averages', (tester) async {
    await openPage(tester);
    final today = moodDayKey(clock.now());
    await openPicker(tester);
    for (var month = today.month + 1; month <= 12; month++) {
      final future = cell(DateTime(today.year, month));
      expect(tester.widget<MInkWell>(future).onTap, isNull);
      await tester.tap(future);
      expect(find.byType(MSheetScaffold<DateTime>), findsOneWidget);
    }
    final january = cell(DateTime(today.year));
    expect(
      tester
          .widget<MoodGlyph>(
            find.descendant(of: january, matching: find.byType(MoodGlyph)),
          )
          .mood,
      today.month == 1 ? DiaryMood.okay : DiaryMood.awful,
    );
    MIconButton navigation(String label) => tester.widget<MIconButton>(
      find
          .ancestor(
            of: find.descendant(
              of: find.byType(MSheetScaffold<DateTime>),
              matching: find.byTooltip(label),
            ),
            matching: find.byType(MIconButton),
          )
          .first,
    );
    expect(navigation(l10n.insights.nextPeriod).onPressed, isNull);
    for (var i = 0; i < 2; i++) {
      await tester.tap(
        find.descendant(
          of: find.byType(MSheetScaffold<DateTime>),
          matching: find.byTooltip(l10n.insights.previousPeriod),
        ),
      );
      await tester.pumpAndSettle();
    }
    expect(navigation(l10n.insights.previousPeriod).onPressed, isNull);
    expect(cell(DateTime(today.year - 2)), findsOneWidget);
  });

  _testWidgets('year picker uses the same full-year mean as the summary', (
    tester,
  ) async {
    final today = moodDayKey(clock.now());
    repository.rows = [
      MoodInsightEntry(
        id: 'end-of-year',
        time: DateTime(today.year, 12, 31),
        mood: .awful,
      ),
    ];
    await tester.pumpWidget(
      muiTestApp(
        const MobileMoodInsightsPage(),
        wrapScaffold: false,
        overrides: overrides,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.insights.year));
    await tester.pumpAndSettle();
    await openPicker(tester);
    expect(
      tester
          .widget<MoodGlyph>(
            find.descendant(
              of: cell(DateTime(today.year)),
              matching: find.byType(MoodGlyph),
            ),
          )
          .mood,
      DiaryMood.awful,
    );
  });

  _testWidgets('future-only diaries still allow choosing the current year', (
    tester,
  ) async {
    final today = moodDayKey(clock.now());
    repository.rows = [
      MoodInsightEntry(
        id: 'future',
        time: DateTime(today.year + 1),
        mood: .good,
      ),
    ];
    await tester.pumpWidget(
      muiTestApp(
        const MobileMoodInsightsPage(),
        wrapScaffold: false,
        overrides: overrides,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.insights.year));
    await tester.pumpAndSettle();
    await openPicker(tester);
    final current = cell(DateTime(today.year));
    expect(tester.widget<MInkWell>(current).onTap, isNotNull);
    expect(
      find.descendant(of: current, matching: find.byType(MoodGlyph)),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  for (final column in [0, 3, 6]) {
    _testWidgets('tapping weekday area $column selects the whole week', (
      tester,
    ) async {
      await openPage(tester);
      await tester.tap(find.text(l10n.insights.week));
      await tester.pumpAndSettle();
      await openPicker(tester);
      final today = moodDayKey(clock.now());
      final week = moodPeriodBounds(
        DateTime(today.year, today.month),
        .week,
        DateTime.monday,
      ).start;
      final day = moodDayOffset(week, column);
      final row = find.byKey(
        ValueKey('week-row-${week.year}-${week.month}-${week.day}'),
      );
      final ink = find.descendant(of: row, matching: find.byType(MInkWell));
      expect(ink, findsOneWidget);
      expect(tester.getSize(ink).width, tester.getSize(row).width);
      final dayArea = find.byKey(
        ValueKey('week-day-${day.year}-${day.month}-${day.day}'),
      );
      await tester.tap(dayArea);
      await tester.pumpAndSettle();
      expect(find.byType(MSheetScaffold<DateTime>), findsNothing);
      expect(repository.queries.last.end, moodDayOffset(week, 7));
    });
  }

  _testWidgets(
    'today row stays enabled including its dimmed future day areas',
    (tester) async {
      await openPage(tester);
      await tester.tap(find.text(l10n.insights.week));
      await tester.pumpAndSettle();
      await openPicker(tester);
      final today = moodDayKey(clock.now());
      final week = moodPeriodBounds(today, .week, DateTime.monday).start;
      final row = find.byKey(
        ValueKey('week-row-${week.year}-${week.month}-${week.day}'),
      );
      final ink = tester.widget<MInkWell>(
        find.descendant(of: row, matching: find.byType(MInkWell)),
      );
      expect(ink.enabled, isTrue);
      expect(ink.onTap, isNotNull);
      final highlight = tester.widget<DecoratedBox>(
        find.descendant(of: row, matching: find.byType(DecoratedBox)),
      );
      expect(
        (highlight.decoration as ShapeDecoration).color,
        tester.element(row).theme.colors.selected,
      );
      final tomorrow = moodDayOffset(today, 1);
      final target = tomorrow.isBefore(moodDayOffset(week, 7))
          ? tomorrow
          : today;
      final dayArea = find.byKey(
        ValueKey('week-day-${target.year}-${target.month}-${target.day}'),
      );
      expect(
        tester
            .widget<Opacity>(
              find.descendant(of: dayArea, matching: find.byType(Opacity)),
            )
            .opacity,
        target == today ? 1 : lessThan(1),
      );
      await tester.tap(dayArea);
      await tester.pumpAndSettle();
      expect(find.byType(MSheetScaffold<DateTime>), findsNothing);
      expect(repository.queries.last.end, moodDayOffset(week, 7));
    },
  );

  _testWidgets('future week row is disabled and exposes disabled semantics', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      final today = moodDayKey(clock.now());
      final month = DateTime(today.year, today.month + 1);
      final week = moodPeriodBounds(
        moodDayOffset(month, 6),
        .week,
        DateTime.monday,
      ).start;
      await tester.pumpWidget(
        muiTestApp(
          MoodPeriodPicker(scope: .week, anchor: month, repository: repository),
          overrides: overrides,
        ),
      );
      await tester.pumpAndSettle();
      final row = find.byKey(
        ValueKey('week-row-${week.year}-${week.month}-${week.day}'),
      );
      final ink = tester.widget<MInkWell>(
        find.descendant(of: row, matching: find.byType(MInkWell)),
      );
      expect(ink.enabled, isFalse);
      expect(ink.onTap, isNull);
      final node = tester.getSemantics(row);
      expect(
        node,
        matchesSemantics(
          label: node.label,
          isButton: true,
          hasEnabledState: true,
          hasSelectedState: true,
          isSelected:
              week == moodPeriodBounds(month, .week, DateTime.monday).start,
        ),
      );
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(row, findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });

  for (final (locale, firstWeekday, range) in [
    (const Locale('zh'), DateTime.monday, '10月12日 – 10月18日'),
    (const Locale('en'), DateTime.sunday, 'Oct 11 – Oct 17'),
  ]) {
    _testWidgets('week rows expose one localized button each in $locale', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      try {
        final anchor = DateTime(
          2026,
          10,
          firstWeekday == DateTime.monday ? 12 : 11,
        );
        await tester.pumpWidget(
          muiTestApp(
            MoodPeriodPicker(
              scope: .week,
              anchor: anchor,
              repository: repository,
            ),
            locale: locale,
            overrides: overrides,
          ),
        );
        await tester.pumpAndSettle();
        final start = moodPeriodBounds(
          DateTime(2026, 10),
          .week,
          firstWeekday,
        ).start;
        var rows = 0;
        final ids = <int>{};
        for (
          var week = start;
          week.isBefore(DateTime(2026, 11));
          week = moodDayOffset(week, 7)
        ) {
          final row = find.byKey(
            ValueKey('week-row-${week.year}-${week.month}-${week.day}'),
          );
          final node = tester.getSemantics(row);
          final enabled = !week.isAfter(moodDayKey(clock.now()));
          expect(
            node,
            matchesSemantics(
              label: week == anchor ? range : node.label,
              isButton: true,
              hasSelectedState: true,
              isSelected: week == anchor,
              hasEnabledState: true,
              isEnabled: enabled,
              hasTapAction: enabled,
            ),
          );
          expect(node.childrenCount, 0);
          expect(
            find.descendant(of: row, matching: find.byType(MInkWell)),
            findsOneWidget,
          );
          expect(find.bySemanticsLabel(node.label), findsOneWidget);
          ids.add(node.id);
          rows++;
        }
        expect(rows, 5);
        expect(ids.length, rows);
      } finally {
        semantics.dispose();
      }
    });
  }

  for (final scope in MoodInsightsScope.values) {
    _testWidgets('trend connects recorded points across gaps for $scope', (
      tester,
    ) async {
      await openPage(tester);
      await tester.tap(
        find.text(switch (scope) {
          .week => l10n.insights.week,
          .month => l10n.insights.month,
          .year => l10n.insights.year,
        }),
      );
      await tester.pumpAndSettle();
      final chart = tester.widget<MLineChart>(find.byType(MLineChart));
      expect(chart.connectGaps, isTrue);
    });

    _testWidgets('back to today is conditional and returns to current $scope', (
      tester,
    ) async {
      await openPage(tester);
      await tester.tap(
        find.text(switch (scope) {
          .week => l10n.insights.week,
          .month => l10n.insights.month,
          .year => l10n.insights.year,
        }),
      );
      await tester.pumpAndSettle();
      final todayAction = find.byTooltip(l10n.diary.calendarBackToToday);
      expect(todayAction, findsNothing);
      await tester.fling(periodButton, const Offset(200, 0), 800);
      await tester.pumpAndSettle();
      expect(todayAction, findsOneWidget);
      expect(
        tester.widget<TodayGlyph>(find.byType(TodayGlyph)).day,
        clock.now().day,
      );
      await tester.tap(todayAction);
      await tester.pumpAndSettle();
      expect(todayAction, findsNothing);
      expect(
        repository.queries.last.end,
        moodPeriodBounds(clock.now(), scope, DateTime.monday).end,
      );
    });
  }

  _testWidgets('flings navigate but slow drags do not', (tester) async {
    await openPage(tester);
    final currentEnd = repository.queries.last.end;
    await tester.timedDrag(
      periodButton,
      const Offset(100, 0),
      const Duration(seconds: 2),
    );
    await tester.pumpAndSettle();
    expect(repository.queries.last.end, currentEnd);
    await tester.fling(periodButton, const Offset(200, 0), 800);
    await tester.pumpAndSettle();
    expect(
      repository.queries.last.end,
      DateTime(currentEnd.year, currentEnd.month - 1),
    );
    await tester.fling(periodButton, const Offset(-200, 0), 800);
    await tester.pumpAndSettle();
    expect(repository.queries.last.end, currentEnd);
    final count = repository.queries.length;
    await tester.fling(periodButton, const Offset(-200, 0), 800);
    await tester.pumpAndSettle();
    expect(repository.queries.length, count);
  });

  for (final recorded in [true, false]) {
    _testWidgets('fast initial result recorded=$recorded skips placeholders', (
      tester,
    ) async {
      repository.pending = Completer();
      await tester.pumpWidget(
        muiTestApp(
          const MobileMoodInsightsPage(),
          wrapScaffold: false,
          overrides: overrides,
        ),
      );
      expect(find.byType(MoodPeriodHeader), findsOneWidget);
      expect(find.byType(MSkeleton), findsNothing);
      expect(find.byType(MoodCalendar), findsNothing);
      expect(find.byType(MLineChart), findsNothing);
      expect(find.text(l10n.insights.empty), findsNothing);
      await tester.pump(const Duration(milliseconds: 50));
      repository.pending!.complete([
        if (recorded)
          MoodInsightEntry(id: 'fast', time: clock.now(), mood: .good),
      ]);
      await tester.pump();
      await tester.pump();
      expect(
        find.byWidgetPredicate((w) => w is MSkeleton && w.enabled),
        findsNothing,
      );
      expect(find.byWidgetPredicate((w) => w is Bone), findsNothing);
      expect(find.text(recorded ? '4.0' : l10n.insights.empty), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.byWidgetPredicate((w) => w is MSkeleton && w.enabled),
        findsNothing,
      );
    });
  }

  _testWidgets('scope switch retains the previous period until data arrives', (
    tester,
  ) async {
    await openPage(tester);
    final previous = tester.widget<MoodCalendar>(find.byType(MoodCalendar));
    final chart = tester.widget<MLineChart>(find.byType(MLineChart));
    repository.pending = Completer();
    await tester.tap(find.text(l10n.insights.year));
    await tester.pump();
    expect(
      tester.widget<MoodPeriodHeader>(find.byType(MoodPeriodHeader)).scope,
      MoodInsightsScope.year,
    );
    final retained = tester.widget<MoodCalendar>(find.byType(MoodCalendar));
    expect(retained.scope, previous.scope);
    expect(retained.start, previous.start);
    expect(retained.days, previous.days);
    expect(
      tester.widget<MLineChart>(find.byType(MLineChart)).values,
      chart.values,
    );
    await tester.pump(const Duration(milliseconds: 299));
    expect(tester.widget<MSkeleton>(find.byType(MSkeleton)).enabled, isFalse);
    repository.pending!.complete([
      MoodInsightEntry(id: 'year', time: clock.now(), mood: .awful),
    ]);
    await tester.pump();
    expect(
      tester.widget<MoodCalendar>(find.byType(MoodCalendar)).scope,
      MoodInsightsScope.year,
    );
    expect(find.text('1.0'), findsOneWidget);
    expect(tester.widget<MSkeleton>(find.byType(MSkeleton)).enabled, isFalse);
  });

  _testWidgets(
    'superseding a slow load restarts delay and ignores its result',
    (tester) async {
      await openPage(tester);
      final slow = Completer<List<MoodInsightEntry>>();
      repository.pending = slow;
      await tester.tap(find.text(l10n.insights.year));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.widget<MSkeleton>(find.byType(MSkeleton)).enabled, isTrue);
      final latest = Completer<List<MoodInsightEntry>>();
      repository.pending = latest;
      await tester.tap(find.text(l10n.insights.week));
      await tester.pump();
      expect(tester.widget<MSkeleton>(find.byType(MSkeleton)).enabled, isFalse);
      await tester.pump(const Duration(milliseconds: 50));
      latest.complete([
        MoodInsightEntry(id: 'latest', time: clock.now(), mood: .good),
      ]);
      await tester.pump();
      await tester.pump();
      expect(find.text('4.0'), findsOneWidget);
      slow.complete([
        MoodInsightEntry(id: 'stale', time: clock.now(), mood: .awful),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('4.0'), findsOneWidget);
      expect(find.text('1.0'), findsNothing);
      expect(
        tester.widget<MoodPeriodHeader>(find.byType(MoodPeriodHeader)).scope,
        MoodInsightsScope.week,
      );
      expect(find.byType(MoodCalendar), findsNothing);
      expect(tester.widget<MSkeleton>(find.byType(MSkeleton)).enabled, isFalse);
    },
  );

  _testWidgets(
    'picker jump delays skeleton until new period finishes loading',
    (tester) async {
      await openPage(tester);
      await openPicker(tester);
      final target = DateTime(clock.now().year, 1);
      repository.pending = Completer();
      await tester.tap(cell(target));
      await tester.pump();
      expect(tester.widget<MSkeleton>(find.byType(MSkeleton)).enabled, isFalse);
      expect(
        tester.widget<MoodPeriodHeader>(find.byType(MoodPeriodHeader)).start,
        target,
      );
      expect(
        tester.widget<MoodCalendar>(find.byType(MoodCalendar)).start,
        DateTime(clock.now().year, clock.now().month),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(MSheetScaffold<DateTime>), findsNothing);
      expect(tester.widget<MSkeleton>(find.byType(MSkeleton)).enabled, isTrue);
      expect(
        tester.widget<MoodCalendar>(find.byType(MoodCalendar)).start,
        target,
      );
      repository.pending!.complete([
        MoodInsightEntry(id: 'jumped', time: target, mood: .awful),
      ]);
      await tester.pumpAndSettle();
      expect(tester.widget<MSkeleton>(find.byType(MSkeleton)).enabled, isFalse);
      expect(
        tester
            .widget<MoodCalendar>(find.byType(MoodCalendar))
            .days[target]!
            .level,
        DiaryMood.awful,
      );
    },
  );

  for (final month in [1, 2]) {
    _testWidgets('year heatmap month $month label drills down', (tester) async {
      await openPage(tester);
      await tester.tap(find.text(l10n.insights.year));
      await tester.pumpAndSettle();
      // Use a past year to exercise all months without future dates.
      await tester.fling(periodButton, const Offset(200, 0), 800);
      await tester.pumpAndSettle();
      final label = find.descendant(
        of: find.byType(MHeatmap),
        matching: find.text(
          TimeFormat.monthAbbr(DateTime(clock.now().year - 1, month)),
        ),
      );
      await tester.ensureVisible(label);
      await tester.tap(label);
      await tester.pumpAndSettle();
      final calendar = tester.widget<MoodCalendar>(find.byType(MoodCalendar));
      expect(calendar.scope, MoodInsightsScope.month);
      expect(calendar.start, DateTime(clock.now().year - 1, month));
      await tester.scrollUntilVisible(
        periodButton,
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        tester
            .widget<MSegmentedControl<MoodInsightsScope>>(
              find.byType(MSegmentedControl<MoodInsightsScope>),
            )
            .selected,
        MoodInsightsScope.month,
      );
    });
  }

  for (final scope in MoodInsightsScope.values) {
    _testWidgets('$scope pending period uses the normal layout with bones', (
      tester,
    ) async {
      repository.pending = Completer();
      await tester.pumpWidget(
        muiTestApp(
          const MobileMoodInsightsPage(),
          wrapScaffold: false,
          overrides: overrides,
        ),
      );
      if (scope != .month) {
        await tester.tap(
          find.text(scope == .week ? l10n.insights.week : l10n.insights.year),
        );
        await tester.pump();
      }
      expect(find.byType(MSkeleton), findsNothing);
      expect(find.byType(MLineChart), findsNothing);
      await tester.pump(const Duration(milliseconds: 299));
      expect(find.byType(MSkeleton), findsNothing);
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.byType(MSpinner), findsNothing);
      final skeleton = find.byType(MSkeleton);
      expect(tester.widget<MSkeleton>(skeleton).enabled, isTrue);
      expect(
        find.ancestor(
          of: find.byType(MSegmentedControl<MoodInsightsScope>),
          matching: skeleton,
        ),
        findsNothing,
      );
      expect(
        find.byType(MoodCalendar),
        scope == .week ? findsNothing : findsOneWidget,
      );
      expect(find.byWidgetPredicate((w) => w is Bone), findsWidgets);
      await tester.fling(periodButton, const Offset(200, 0), 800);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final bounds = repository.queries.last;
      final chartSize = tester.getSize(find.byType(MLineChart));
      final calendarSize = scope == .week
          ? null
          : tester.getSize(find.byType(MoodCalendar));
      repository.pending!.complete([
        MoodInsightEntry(
          id: 'loaded',
          time: moodDayOffset(bounds.end, -1),
          mood: .good,
        ),
      ]);
      await tester.pumpAndSettle();
      expect(tester.widget<MSkeleton>(find.byType(MSkeleton)).enabled, isFalse);
      expect(find.byWidgetPredicate((w) => w is Bone), findsNothing);
      expect(find.text('4.0'), findsOneWidget);
      expect(tester.getSize(find.byType(MLineChart)), chartSize);
      if (scope != .week) {
        final calendar = tester.widget<MoodCalendar>(find.byType(MoodCalendar));
        expect(calendar.scope, scope);
        expect(tester.getSize(find.byType(MoodCalendar)), calendarSize);
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final scope in [MoodInsightsScope.month, MoodInsightsScope.year]) {
    _testWidgets('$scope cells replace mood colors with uniform bones', (
      tester,
    ) async {
      final start = DateTime(2025, 10);
      final day = MoodInsightDay([
        MoodInsightEntry(id: 'a', time: start, mood: .great),
      ]);
      await tester.pumpWidget(
        muiTestApp(
          MSkeleton(
            enabled: true,
            child: MoodCalendar(
              scope: scope,
              start: start,
              days: {start: day},
              selected: start,
              onSelected: (_) {},
            ),
          ),
          overrides: overrides,
        ),
      );
      final calendar = find.byType(MoodCalendar);
      expect(
        find.descendant(of: calendar, matching: find.byType(MInkWell)),
        findsNothing,
      );
      if (scope == .month) {
        expect(
          find.descendant(
            of: calendar,
            matching: find.byWidgetPredicate((w) => w is Bone),
          ),
          findsNWidgets(31),
        );
      } else {
        final draws = _gridDraws(tester);
        expect(draws.where((call) => call.memberName == #drawPath), isEmpty);
        final bones = draws.where((call) => call.memberName == #drawRRect);
        expect(bones, hasLength(365));
        final fill = tester.element(_grid).theme.colors.fill;
        for (final bone in bones) {
          expect(
            (bone.positionalArguments.last as Paint).color,
            isSameColorAs(fill),
          );
        }
        final map = find.byType(MHeatmap);
        expect(map, findsOneWidget);
        expect(
          find.descendant(of: map, matching: find.byType(Container)),
          findsNothing,
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  _testWidgets('fast day sheet result skips skeleton entry tiles', (
    tester,
  ) async {
    await openPage(tester);
    final today = moodDayKey(clock.now());
    await tester.tap(
      find.descendant(
        of: find.byType(MoodCalendar),
        matching: find.text('${today.day}'),
      ),
    );
    await tester.pumpAndSettle();
    diaries.pending = Completer();
    await tester.ensureVisible(find.text(l10n.insights.view));
    await tester.tap(find.text(l10n.insights.view));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(DiaryEntryTile), findsNothing);
    diaries.pending!.complete([_textDiary('Fast day diary')]);
    await tester.pump();
    await tester.pump();
    expect(find.text('Fast day diary'), findsOneWidget);
    expect(find.byType(DiaryEntryTile), findsOneWidget);
    expect(
      find.byWidgetPredicate((w) => w is MSkeleton && w.enabled),
      findsNothing,
    );
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate((w) => w is MSkeleton && w.enabled),
      findsNothing,
    );
  });

  _testWidgets(
    'pending day sheet shows two real entry tiles as skeleton rows',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final today = moodDayKey(clock.now());
      repository.rows = [
        MoodInsightEntry(id: 'today', time: today, mood: .good),
      ];
      diaries.pending = Completer();
      await tester.pumpWidget(
        muiTestApp(
          const MobileMoodInsightsPage(),
          wrapScaffold: false,
          overrides: overrides,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(MoodCalendar),
          matching: find.text('${today.day}'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(l10n.insights.view));
      await tester.tap(find.text(l10n.insights.view));
      await tester.pump();
      expect(find.byType(DiaryEntryTile), findsNothing);
      await tester.pump(const Duration(milliseconds: 299));
      expect(find.byType(DiaryEntryTile), findsNothing);
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.byType(MSpinner), findsNothing);
      expect(find.byType(DiaryEntryTile), findsNWidgets(2));
      expect(
        tester.widget<MSkeleton>(find.byType(MSkeleton).last).enabled,
        isTrue,
      );
      diaries.pending!.complete([_textDiary('Loaded day diary')]);
      await tester.pumpAndSettle();
      expect(find.byType(DiaryEntryTile), findsOneWidget);
      expect(find.text('Loaded day diary'), findsOneWidget);
      expect(
        tester.widget<MSkeleton>(find.byType(MSkeleton).last).enabled,
        isFalse,
      );
    },
  );

  _testWidgets(
    'empty state replaces all data cards and scope navigation still works',
    (tester) async {
      await tester.pumpWidget(
        muiTestApp(
          const MobileMoodInsightsPage(),
          wrapScaffold: false,
          overrides: overrides,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.insights.empty), findsOneWidget);
      expect(find.byType(MLineChart), findsNothing);
      expect(find.text(l10n.insights.calendar), findsNothing);
      await tester.tap(find.text(l10n.insights.week));
      await tester.pumpAndSettle();
      expect(find.text(l10n.insights.empty), findsOneWidget);
      final bounds = moodPeriodBounds(clock.now(), .week, DateTime.monday);
      expect(repository.queries.last.end, bounds.end);
      await tester.tap(find.text(l10n.insights.year));
      await tester.pumpAndSettle();
      expect(repository.queries.last.end, DateTime(clock.now().year + 1));
      expect(tester.takeException(), isNull);
    },
  );

  _testWidgets(
    'default month, week and year show their respective data blocks',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final now = clock.now();
      repository.rows = [
        MoodInsightEntry(
          id: 'today',
          time: moodDayKey(now),
          mood: DiaryMood.good,
          preview: 'Today entry',
        ),
      ];
      await tester.pumpWidget(
        muiTestApp(
          const MobileMoodInsightsPage(),
          wrapScaffold: false,
          overrides: overrides,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.insights.calendar), findsOneWidget);
      expect(find.byType(MHeatmapLegend), findsOneWidget);
      expect(find.text(l10n.insights.streakDays(count: 1)), findsOneWidget);
      expect(find.text(l10n.insights.streak), findsOneWidget);
      expect(find.text(l10n.insights.empty), findsNothing);
      await tester.tap(find.text(l10n.insights.week));
      await tester.pumpAndSettle();
      expect(find.text(l10n.insights.calendar), findsNothing);
      await tester.scrollUntilVisible(
        find.text(l10n.insights.weekDiaries),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(l10n.insights.weekDiaries), findsOneWidget);
      expect(
        find.text(
          l10n.insights.dayHeader(
            date: TimeFormat.monthDay(moodDayKey(now)),
            weekday: l10n.insights.today,
          ),
        ),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text(l10n.insights.year),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text(l10n.insights.year));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(l10n.insights.yearPixels),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(l10n.insights.yearPixels), findsOneWidget);
      expect(find.byType(MHeatmapLegend), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final count in [1, 20]) {
    _testWidgets('day sheet wraps $count entries and dismisses by dragging', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final today = moodDayKey(clock.now());
      repository.rows = [
        MoodInsightEntry(id: 'today', time: today, mood: DiaryMood.good),
      ];
      diaries.rows = [
        for (var i = 0; i < count; i++)
          _textDiary('Entry $i')
              .copyWith(id: '$i', time: today, lastModified: today),
      ];
      await tester.pumpWidget(
        muiTestApp(
          const MobileMoodInsightsPage(),
          wrapScaffold: false,
          overrides: overrides,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(MoodCalendar),
          matching: find.text('${today.day}'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(l10n.insights.view));
      await tester.tap(find.text(l10n.insights.view));
      await tester.pumpAndSettle();
      final sheet = find.byType(MSheetScaffold<void>);
      final scrollable = find
          .descendant(of: sheet, matching: find.byType(Scrollable))
          .first;
      final position = tester.state<ScrollableState>(scrollable).position;
      expect(tester.getSize(sheet).height, lessThanOrEqualTo(844 * .75));
      if (count == 1) {
        expect(tester.getSize(sheet).height, lessThan(300));
        expect(position.maxScrollExtent, 0);
        expect(position.physics.shouldAcceptUserOffset(position), isFalse);
        await tester.drag(
          find.byType(DiaryEntryTile).first,
          const Offset(0, 300),
        );
      } else {
        expect(position.maxScrollExtent, greaterThan(0));
        expect(find.text('Entry 19'), findsNothing);
        await tester.scrollUntilVisible(
          find.text('Entry 19'),
          300,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('Entry 19').hitTestable(), findsOneWidget);
        final top = tester.getTopLeft(sheet);
        await tester.dragFrom(Offset(195, top.dy - 24), const Offset(0, 600));
      }
      await tester.pumpAndSettle();
      expect(find.byType(DiaryEntryTile), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  for (final values in [
    [5.0, 2.5],
    [3.5, 2.5],
  ]) {
    _testWidgets(
      'weekday bars scale to $values without covering the baseline label',
      (tester) async {
        await tester.pumpWidget(
          muiTestApp(
            ListView(
              children: [
                MoodWeekdayPattern(
                  averages: [...values, null, null, null, null, null],
                ),
              ],
            ),
            overrides: overrides,
          ),
        );
        await tester.pumpAndSettle();
        final bars = find.byWidgetPredicate(
          (widget) => widget is Container && widget.constraints?.maxWidth == 18,
        );
        expect(bars, findsNWidgets(2));
        final score = values.first.toStringAsFixed(1);
        final weekday = tester.element(bars.first).weekdayLabels().first;
        final day = find.bySemanticsLabel('$weekday: $score');
        expect(tester.getSemantics(day).tooltip, isEmpty);
        await tester.longPress(day);
        await tester.pumpAndSettle();
        expect(find.text(score), findsOneWidget);
        final label = tester.getRect(find.text('3.0'));
        for (var i = 0; i < values.length; i++) {
          final bar = tester.getRect(bars.at(i));
          expect(bar.height, greaterThan(0));
          expect(label.right, lessThan(bar.left));
        }
        final first = tester.getSize(bars.first).height;
        final second = tester.getSize(bars.last).height;
        expect(
          first / second,
          closeTo((values.first - 3).abs() / (values.last - 3).abs(), .001),
        );
      },
    );
  }
}
