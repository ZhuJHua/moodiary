import 'package:clock/clock.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';

import 'mood_calendar.dart';
import 'mood_insights_data.dart';

class DesktopMoodCharts extends StatelessWidget {
  const DesktopMoodCharts({
    super.key,
    required this.data,
    required this.selected,
    required this.filter,
    required this.onMonth,
    required this.onDay,
    required this.onMood,
  });
  final MoodInsightsData data;
  final DateTime? selected;
  final DiaryMood? filter;
  final ValueChanged<DateTime> onMonth, onDay;
  final ValueChanged<DiaryMood?> onMood;
  bool matches(DateTime date) =>
      filter == null ||
      data.summary.days[date]?.entries.any((e) => e.mood == filter) == true;
  bool get year => data.scope == .year;
  bool get week => data.scope == .week;
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (dates, values, labels) = data.series(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final scores = values.nonNulls.toList()..sort();
    final hint = filter == null
        ? l10n.insights.extremes(
            low: scores.first.toStringAsFixed(1),
            high: scores.last.toStringAsFixed(1),
          )
        : l10n.insights.match(mood: filter!.label(context));
    Widget section(
      String title,
      Widget child, {
      String? note,
      Widget? trailing,
    }) => Column(
      crossAxisAlignment: .stretch,
      children: [
        Row(
          spacing: 8,
          children: [
            Text(
              title,
              style: context.theme.typography.bodyMedium.emphasized.text,
            ),
            if (note != null)
              Expanded(
                child: Text(
                  note,
                  textAlign: .end,
                  style: context.theme.typography.bodySmall.textMuted,
                  maxLines: 1,
                  overflow: .ellipsis,
                ),
              ),
            if (trailing != null) ...[const Spacer(), trailing],
          ],
        ),
        const SizedBox(height: 10),
        child,
      ],
    );
    final legend = MHeatmapLegend(
      lessLabel: DiaryMood.awful.label(context),
      moreLabel: DiaryMood.great.label(context),
      colors: [for (final mood in DiaryMood.values) mood.colorOf(context)],
    );
    final trend = section(
      year ? l10n.insights.monthlyTrend : l10n.insights.trend,
      note: hint,
      MLineChart(
        height: year
            ? 248
            : week
            ? 260
            : 204,
        values: values,
        connectGaps: true,
        yMin: 1,
        yMax: 5,
        baseline: 3,
        yLabelBuilder: (tick) =>
            MoodGlyph(mood: DiaryMood.fromScore(tick), size: 14),
        xLabels: labels,
        semanticsLabel: l10n.insights.trend,
        ringColor: context.theme.colors.background,
        pointColor: (i, value) => year || matches(dates[i])
            ? moodLevel(value)!.colorOf(context)
            : context.theme.colors.border,
        onPointSelected: (i) => year ? onMonth(dates[i]) : onDay(dates[i]),
        tooltipBuilder: (i, value) {
          final date = dates[i];
          return ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 224),
            child: Column(
              mainAxisSize: .min,
              crossAxisAlignment: .start,
              spacing: 4,
              children: [
                Text(
                  '${year ? formatDesktopMonth(context, date) : formatDesktopFullDate(context, date)}   ${value.toStringAsFixed(1)}  ${moodLevel(value)!.label(context)}',
                  style: context.theme.typography.bodySmall.emphasized.text,
                ),
                if (!year)
                  for (final e in data.summary.days[date]!.entries.take(4))
                    Row(
                      mainAxisSize: .min,
                      spacing: 5,
                      children: [
                        MoodGlyph(mood: e.mood, size: 14),
                        Flexible(
                          child: Text(
                            e.preview.trim().isEmpty
                                ? context.l10n.common.untitled
                                : e.preview,
                            maxLines: 1,
                            overflow: .ellipsis,
                            style: context.theme.typography.bodySmall.text,
                          ),
                        ),
                      ],
                    ),
                Text(
                  year
                      ? l10n.insights.monthDiaries
                      : context.l10n.diary.timelineMonthCount(
                          count: data.summary.days[date]!.entries.length,
                        ),
                  style: context.theme.typography.bodySmall.textMuted,
                ),
              ],
            ),
          );
        },
      ),
    );
    final weekday = section(
      l10n.insights.weekdayPattern,
      note: year ? l10n.insights.yearPixels : l10n.insights.last90,
      _weekday(context),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: 22,
        children: [
          _summary(context),
          if (week) ...[
            section(
              l10n.insights.daily,
              note: l10n.insights.dayHint,
              Row(
                spacing: 6,
                children: [
                  for (final date in dates)
                    Expanded(child: _day(context, date)),
                ],
              ),
            ),
            trend,
          ] else ...[
            if (year)
              section(
                l10n.insights.yearPixels,
                note: l10n.insights.yearHint,
                _year(context),
              )
            else
              trend,
            LayoutBuilder(
              builder: (context, box) {
                final left = year
                    ? trend
                    : section(
                        l10n.insights.calendar,
                        trailing: legend,
                        _month(context, dates),
                      );
                if (box.maxWidth < 560) {
                  return Column(spacing: 24, children: [left, weekday]);
                }
                return Row(
                  crossAxisAlignment: .start,
                  spacing: 36,
                  children: [
                    Expanded(flex: year ? 5 : 4, child: left),
                    Expanded(flex: 4, child: weekday),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _summary(BuildContext context) {
    final theme = context.theme, typo = theme.typography, l10n = context.l10n;
    final summary = data.summary,
        avg = summary.average!,
        level = moodLevel(avg)!;
    final delta = moodPeriodDelta(summary, data.previous);
    final total = summary.distribution.values.fold(0, (a, b) => a + b);
    final moods = DiaryMood.values.reversed;
    final best = summary.days.entries
        .where((e) => e.value.average != null)
        .reduce((a, b) => a.value.average! >= b.value.average! ? a : b);
    Widget stat(String value, String label) => Column(
      crossAxisAlignment: .end,
      children: [
        Text(value, style: typo.titleLarge.emphasized.text),
        Text(label, style: typo.bodySmall.textMuted),
      ],
    );
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Wrap(
          alignment: .spaceBetween,
          crossAxisAlignment: .center,
          spacing: 10,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: .min,
              spacing: 14,
              children: [
                MoodGlyph(mood: level, size: 42),
                Flexible(
                  child: Column(
                    crossAxisAlignment: .start,
                    children: [
                      Row(
                        mainAxisSize: .min,
                        spacing: 10,
                        children: [
                          Text(
                            avg.toStringAsFixed(1),
                            style: typo.headlineSmall.emphasized.text.copyWith(
                              fontSize: 32,
                            ),
                          ),
                          Text(
                            level.label(context),
                            style: typo.titleMedium.emphasized.text,
                          ),
                          if (delta != null) MoodDeltaPill(delta: delta),
                        ],
                      ),
                      if (filter != null)
                        Text(
                          l10n.insights.match(mood: filter!.label(context)),
                          style: typo.bodySmall.textMuted,
                        )
                      else if (data.previous.average case final previous?)
                        Text(
                          l10n.insights.previous(
                            score: previous.toStringAsFixed(1),
                          ),
                          style: typo.bodySmall.textMuted,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 26,
              children: [
                stat(
                  week
                      ? l10n.insights.recordedWeek(count: summary.recordedDays)
                      : l10n.insights.streakDays(count: summary.recordedDays),
                  l10n.insights.recordedDays,
                ),
                stat('${summary.entryCount}', l10n.insights.entries),
                if (week)
                  stat(
                    formatDesktopWeekday(context, best.key),
                    l10n.insights.bestDay,
                  )
                else
                  stat(
                    l10n.insights.streakDays(count: summary.longestGoodStreak),
                    l10n.insights.streak,
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(theme.radii.full),
          child: Row(
            spacing: 2,
            children: [
              for (final mood in moods)
                if (summary.distribution[mood]! > 0)
                  Expanded(
                    flex: summary.distribution[mood]!,
                    child: Container(
                      height: 10,
                      color: mood
                          .colorOf(context)
                          .withValues(
                            alpha: filter == null || filter == mood ? 1 : .24,
                          ),
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: .center,
          children: [
            for (final mood in moods)
              Builder(
                builder: (context) {
                  final n = summary.distribution[mood]!;
                  final amount = n == 0
                      ? '0'
                      : l10n.insights.countPercent(
                          count: n,
                          percent: (100 * n / total).round(),
                        );
                  return MChip(
                    key: ValueKey(mood),
                    leading: MoodGlyph(mood: mood, size: 14),
                    label: '${mood.label(context)}  $amount',
                    selected: filter == mood,
                    trailing: filter == mood
                        ? const Icon(LucideIcons.x, size: 12)
                        : null,
                    onTap: n == 0 ? null : () => onMood(mood),
                  );
                },
              ),
            if (filter == null)
              Text(l10n.insights.filterHint, style: typo.bodySmall.textMuted)
            else
              MButton(
                label: l10n.insights.clearFilter,
                variant: .plain,
                onPressed: () => onMood(null),
              ),
          ],
        ),
      ],
    );
  }

  Widget _year(BuildContext context) {
    final end = DateTime(data.start.year, 12, 31);
    return MHeatmap(
      startDate: data.start,
      endDate: end,
      fitWidth: true,
      selected: selected,
      onDaySelected: (date) {
        if (!date.isAfter(clock.now()) || data.summary.days.containsKey(date)) {
          onDay(date);
        }
      },
      onMonthSelected: (m) {
        if (!m.isAfter(clock.now())) onMonth(m);
      },
      colorOf: (date) => data.summary.days[date]?.level
          ?.colorOf(context)
          .withValues(alpha: matches(date) ? 1 : .2),
      monthLabel: (date) => formatDesktopMonth(context, date),
      semanticsLabel: context.l10n.insights.yearPixels,
    );
  }

  Widget _month(BuildContext context, List<DateTime> dates) {
    final offset = context.weekdayOffset(data.start);
    return Column(
      spacing: 5,
      children: [
        const MoodWeekdayHeader(),
        for (var w = 0; w * 7 < offset + dates.length; w++)
          Row(
            spacing: 5,
            children: [
              for (var i = w * 7 - offset; i < w * 7 - offset + 7; i++)
                Expanded(
                  child: i < 0 || i >= dates.length
                      ? const SizedBox.shrink()
                      : _day(context, dates[i]),
                ),
            ],
          ),
      ],
    );
  }

  Widget _day(BuildContext context, DateTime date) {
    final theme = context.theme, c = theme.colors, typo = theme.typography;
    final day = data.summary.days[date], level = day?.level;
    final active = selected == date;
    final future = date.isAfter(clock.now()) && day == null;
    final highlight =
        active ||
        date == moodDayKey(clock.now()) ||
        filter != null && matches(date);
    final radius = theme.containerBorderRadius(.group);
    return Opacity(
      opacity: future || !matches(date) ? theme.states.disabledOpacity : 1,
      child: Semantics(
        label: formatDesktopFullDate(context, date),
        selected: active,
        child: MInkWell(
          key: ValueKey(date),
          borderRadius: radius,
          onTap: future ? null : () => onDay(date),
          backgroundColor: week
              ? active
                    ? c.selected
                    : c.fillSubtle
              : level?.colorOf(context) ??
                    (future ? MColors.transparent : c.fillSubtle),
          child: Container(
            height: week ? 140 : 38,
            alignment: Alignment.center,
            decoration: MuiShape.decoration(
              borderRadius: radius,
              color: MColors.transparent,
              side: highlight ? BorderSide(color: c.text) : BorderSide.none,
            ),
            child: week
                ? Column(
                    mainAxisAlignment: .center,
                    spacing: 6,
                    children: [
                      Text(
                        formatDesktopWeekday(context, date),
                        style: typo.bodySmall.textMuted,
                      ),
                      Text(
                        '${date.day}',
                        style: typo.bodyMedium.emphasized.text,
                      ),
                      MoodGlyph(mood: level, size: 32),
                      if (day?.average case final avg?)
                        Text(
                          avg.toStringAsFixed(1),
                          style: typo.bodyMedium.emphasized.text,
                        ),
                      Text(
                        day == null
                            ? context.l10n.insights.unrecorded
                            : context.l10n.diary.timelineMonthCount(
                                count: day.entries.length,
                              ),
                        style: typo.bodySmall.textMuted,
                        maxLines: 1,
                        overflow: .ellipsis,
                      ),
                    ],
                  )
                : Text(
                    '${date.day}',
                    style: level == null
                        ? typo.bodySmall.textMuted
                        : typo.bodySmall.emphasized.withColor(
                            level.onColorOf(context),
                          ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _weekday(BuildContext context) {
    final typo = context.theme.typography;
    final fullHalf = year ? 112.0 : 96.0;
    final hasBelow = data.weekdays.any((s) => s != null && s < 3);
    final topHeight = fullHalf;
    final bottomHeight = hasBelow ? fullHalf : 14.0;
    final height = topHeight + bottomHeight;
    return Row(
      crossAxisAlignment: .start,
      children: [
        SizedBox(
          width: 28,
          height: height,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: topHeight - 8,
                child: Text('3.0', style: typo.labelSmall.textMuted),
              ),
            ],
          ),
        ),
        Expanded(
          child: Column(
            children: [
              SizedBox(
                height: height,
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: topHeight - 0.5,
                      child: const MDivider(),
                    ),
                    Row(
                      children: [
                        for (final score in data.weekdays)
                          Expanded(
                            child: Builder(
                              builder: (context) {
                                if (score == null) {
                                  return const SizedBox.shrink();
                                }
                                final above = score >= 3;
                                final rawH =
                                    (fullHalf - 24) * (score - 3).abs() / 2;
                                final h = rawH < 4.0 ? 4.0 : rawH;
                                final level = moodLevel(score)!;
                                final bar = Container(
                                  width: 22,
                                  height: h,
                                  decoration: MuiShape.decoration(
                                    borderRadius: BorderRadius.circular(
                                      MuiRadius.forHeight(22),
                                    ),
                                    color: level.colorOf(context),
                                  ),
                                );
                                return Opacity(
                                  opacity: filter == null || filter == level
                                      ? 1
                                      : context.theme.states.disabledOpacity,
                                  child: SizedBox(
                                    height: height,
                                    child: Column(
                                      children: [
                                        SizedBox(
                                          height: topHeight,
                                          child: Column(
                                            mainAxisAlignment: .end,
                                            children: [
                                              if (above) ...[
                                                Text(
                                                  score.toStringAsFixed(1),
                                                  style: typo.labelSmall.text,
                                                ),
                                                bar,
                                              ],
                                            ],
                                          ),
                                        ),
                                        if (!above)
                                          SizedBox(
                                            height: bottomHeight,
                                            child: Column(
                                              children: [
                                                bar,
                                                Text(
                                                  score.toStringAsFixed(1),
                                                  style: typo.labelSmall.text,
                                                ),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              const MoodWeekdayHeader(),
            ],
          ),
        ),
      ],
    );
  }
}
