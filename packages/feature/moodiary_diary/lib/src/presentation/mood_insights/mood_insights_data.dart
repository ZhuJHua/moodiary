import 'dart:async';

import 'package:intl/intl.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

class MoodInsightsData {
  final MoodInsightsScope scope;
  final DateTime start;
  final DateTime end;
  final List<MoodInsightEntry> rows;
  final MoodInsightsSummary summary;
  final MoodInsightsSummary previous;
  final List<double?> weekdays;
  const MoodInsightsData({
    required this.scope,
    required this.start,
    required this.end,
    required this.rows,
    required this.summary,
    required this.previous,
    required this.weekdays,
  });

  static Future<MoodInsightsData> load(
    MoodInsightsRepository repository,
    DateTime anchor,
    MoodInsightsScope scope,
    int firstWeekday,
  ) async {
    final bounds = moodPeriodBounds(anchor, scope, firstWeekday);
    final previous = moodPeriodBounds(
      moodDayOffset(bounds.start, -1),
      scope,
      firstWeekday,
    );
    final patternStart = scope == .month
        ? moodDayOffset(bounds.end, -90)
        : bounds.start;
    final start = patternStart.isBefore(previous.start)
        ? patternStart
        : previous.start;
    try {
      final rows = await repository.entries(start, bounds.end);
      List<MoodInsightEntry> between(DateTime from, DateTime to) =>
          rows.where((e) {
            final day = moodDayKey(e.time);
            return !day.isBefore(from) && day.isBefore(to);
          }).toList();
      final periodRows = between(bounds.start, bounds.end);
      return MoodInsightsData(
        scope: scope,
        start: bounds.start,
        end: bounds.end,
        rows: periodRows,
        summary: summarizeMood(periodRows),
        previous: summarizeMood(between(previous.start, previous.end)),
        weekdays: moodWeekdayAverages(
          rows,
          firstWeekday: firstWeekday,
          start: patternStart,
          end: bounds.end,
        ),
      );
    } catch (e, s) {
      logger.e('Mood insights load failed', error: e, stackTrace: s);
      rethrow;
    }
  }

  (List<DateTime>, List<double?>, List<(int, String)>) series(String locale) {
    final List<DateTime> dates;
    final List<double?> values;
    final List<(int, String)> labels;
    if (scope == .year) {
      dates = [for (var m = 1; m <= 12; m++) DateTime(start.year, m)];
      final averages = moodMonthAverages(rows);
      values = [for (final date in dates) averages[date]];
      labels = [
        for (final i in [0, 3, 6, 9])
          (i, DateFormat.MMM(locale).format(dates[i])),
      ];
    } else {
      dates = [
        for (
          var date = start;
          date.isBefore(end);
          date = moodDayOffset(date, 1)
        )
          date,
      ];
      values = [for (final date in dates) summary.days[date]?.average];
      labels = scope == .week
          ? [
              for (var i = 0; i < 7; i++)
                (i, TimeFormat.weekdayNarrow(dates[i])),
            ]
          : [
              for (final i in {0, 7, 14, 21, dates.length - 1}) (i, '${i + 1}'),
            ];
    }
    return (dates, values, labels);
  }

  factory MoodInsightsData.placeholder(
    MoodInsightsScope scope,
    int firstWeekday,
    DateTime start,
    DateTime end,
    String preview,
  ) {
    const scores = [4, 3, 5, 2, 4, 1, 3];
    final rows = <MoodInsightEntry>[
      for (var i = 0; moodDayOffset(start, i).isBefore(end); i++)
        if (i % 4 != 3)
          MoodInsightEntry(
            id: 'skeleton-$i',
            time: moodDayOffset(start, i),
            mood: DiaryMood.fromScore(scores[i % scores.length]),
            preview: preview,
          ),
    ];
    final summary = summarizeMood(rows);
    return MoodInsightsData(
      scope: scope,
      start: start,
      end: end,
      rows: rows,
      summary: summary,
      previous: summary,
      weekdays: moodWeekdayAverages(
        rows,
        firstWeekday: firstWeekday,
        start: start,
        end: end,
      ),
    );
  }
}
