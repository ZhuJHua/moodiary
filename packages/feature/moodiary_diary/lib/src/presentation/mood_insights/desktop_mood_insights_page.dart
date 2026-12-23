import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';

import 'desktop_mood_charts.dart';
import 'mood_insights_data.dart';
import 'mood_period_controller.dart';
import 'mood_period_picker.dart';

class DesktopMoodInsightsPage extends ConsumerStatefulWidget {
  const DesktopMoodInsightsPage({
    super.key,
    required this.details,
    required this.showDetails,
    required this.calendar,
    required this.create,
    required this.onOpenDiary,
  });
  final bool details;
  final VoidCallback showDetails;
  final ValueChanged<DateTime> calendar, create;
  final ValueChanged<String> onOpenDiary;
  @override
  ConsumerState<DesktopMoodInsightsPage> createState() =>
      _DesktopInsightsState();
}

class _DesktopInsightsState extends ConsumerState<DesktopMoodInsightsPage> {
  DateTime? selected;
  DiaryMood? filter;
  final _focus = FocusNode(skipTraversal: true);
  MoodInsightsScope get scope => _period.scope;
  DateTime get anchor => _period.anchor;
  late final _period = MoodPeriodController(
    ref.read(moodInsightsRepositoryProvider),
    ref.read(diaryRepositoryProvider).diaryEvents,
    context.firstWeekday,
  )..addListener(_changed);

  void _changed() => setState(() {});

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final first = context.firstWeekday;
    if (first == _period.firstWeekday) return;
    selected = null;
    _period.firstWeekday = first;
  }

  @override
  void dispose() {
    _focus.dispose();
    _period.dispose();
    super.dispose();
  }

  void jump(DateTime date, [MoodInsightsScope? target]) {
    selected = null;
    filter = null;
    _period.jump(date, target);
  }

  void choose({DiaryMood? mood, DateTime? day}) {
    setState(() {
      filter = mood;
      selected = day;
    });
    if (!_focus.hasFocus) _focus.requestFocus();
    if (!widget.details) widget.showDetails();
  }

  Future<void> pick(BuildContext button) async {
    final date = await MPopover.show<DateTime>(
      button,
      anchor: .widget(button),
      builder: (_) => MoodPeriodPicker(
        scope: scope,
        anchor: anchor,
        repository: _period.repository,
        popover: true,
      ),
    );
    if (mounted && date != null) jump(date);
  }

  Widget _toolbar(
    String label,
    MoodInsightsData? data, {
    required bool wide,
    required bool current,
    required DateTime today,
    required ({DateTime start, DateTime end}) bounds,
  }) {
    return Container(
      height: DesktopPaneHeader.height,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        spacing: 4,
        children: [
          Expanded(
            child: Row(
              spacing: 8,
              children: [
                Flexible(
                  child: Builder(
                    builder: (button) => MInkWell(
                      onTap: () => pick(button),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisSize: .min,
                          spacing: 6,
                          children: [
                            Flexible(
                              child: Text(
                                label,
                                style: context
                                    .theme
                                    .typography
                                    .titleMedium
                                    .emphasized
                                    .text,
                                maxLines: 1,
                                overflow: .ellipsis,
                              ),
                            ),
                            const Icon(LucideIcons.chevronDown, size: 14),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (wide && data != null && data.summary.entryCount > 0)
                  Text(
                    context.l10n.diary.timelineMonthCount(
                      count: data.summary.entryCount,
                    ),
                    style: context.theme.typography.bodySmall.textMuted,
                  ),
              ],
            ),
          ),
          MSegmentedControl<MoodInsightsScope>(
            selected: scope,
            options: [
              MSegmentOption(
                value: MoodInsightsScope.week,
                label: context.l10n.insights.week,
              ),
              MSegmentOption(
                value: MoodInsightsScope.month,
                label: context.l10n.insights.month,
              ),
              MSegmentOption(
                value: MoodInsightsScope.year,
                label: context.l10n.insights.year,
              ),
            ],
            onChanged: (value) => jump(selected ?? anchor, value),
          ),
          MIconButton(
            tooltip: context.l10n.insights.previousPeriod,
            icon: const Icon(LucideIcons.chevronLeft),
            onPressed: () => jump(moodDayOffset(bounds.start, -1)),
          ),
          MButton(
            label: context.l10n.insights.today,
            variant: .tonal,
            onPressed: current ? null : () => jump(today),
          ),
          MIconButton(
            tooltip: context.l10n.insights.nextPeriod,
            icon: const Icon(LucideIcons.chevronRight),
            onPressed: current ? null : () => jump(bounds.end),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = moodDayKey(clock.now());
    final bounds = _period.bounds;
    final current = !today.isBefore(bounds.start) && today.isBefore(bounds.end);
    final label = switch (scope) {
      .week => context.l10n.insights.weekTitle(
        start: formatDesktopYearMonthDay(context, bounds.start),
        end: formatDesktopMonthDay(context, moodDayOffset(bounds.end, -1)),
      ),
      .month => formatDesktopMonthGroup(context, anchor),
      .year => context.l10n.insights.pickerYear(year: anchor.year),
    };
    return CallbackShortcuts(
      bindings: {
        if (selected != null || filter != null)
          const SingleActivator(LogicalKeyboardKey.escape): () => choose(),
      },
      child: Focus(
        focusNode: _focus,
        child: FutureBuilder(
          future: _period.future,
          builder: (context, snapshot) {
            final data = snapshot.connectionState == ConnectionState.done
                ? snapshot.data
                : null;
            final hasMood = data?.summary.average != null;
            return LayoutBuilder(
              builder: (context, box) => Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        _toolbar(
                          label,
                          data,
                          wide: box.maxWidth > 940,
                          current: current,
                          today: today,
                          bounds: bounds,
                        ),
                        Expanded(
                          child: data == null
                              ? snapshot.hasError
                                    ? MEmptyState(
                                        title: context.l10n.insights.loadError,
                                        action: MButton(
                                          label: context.l10n.insights.retry,
                                          onPressed: () => jump(anchor),
                                        ),
                                      )
                                    : const Center(child: MSpinner())
                              : !hasMood
                              ? MEmptyState(
                                  icon: LucideIcons.circleDashed,
                                  title: context.l10n.insights.empty,
                                  description: context.l10n.insights
                                      .emptyPeriod(period: label),
                                  action: current
                                      ? null
                                      : MButton(
                                          variant: .tonal,
                                          label: context
                                              .l10n
                                              .diary
                                              .calendarBackToToday,
                                          onPressed: () => jump(today),
                                        ),
                                )
                              : DesktopMoodCharts(
                                  key: ValueKey((scope, bounds.start)),
                                  data: data,
                                  selected: selected,
                                  filter: filter,
                                  onMonth: (date) => jump(date, .month),
                                  onDay: (date) => choose(
                                    day: selected == date ? null : date,
                                  ),
                                  onMood: (mood) => choose(
                                    mood: filter == mood ? null : mood,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                  if (hasMood && widget.details) ...[
                    const MDivider.vertical(),
                    SizedBox(
                      width: (box.maxWidth * .32).clamp(260, 320),
                      child: _PeriodEntries(
                        key: ObjectKey(data),
                        data: data!,
                        filter: filter,
                        selected: selected,
                        host: widget,
                        clear: () => choose(),
                        select: (date) => choose(day: date),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PeriodEntries extends ConsumerStatefulWidget {
  const _PeriodEntries({
    super.key,
    required this.data,
    required this.filter,
    required this.selected,
    required this.host,
    required this.clear,
    required this.select,
  });
  final MoodInsightsData data;
  final DiaryMood? filter;
  final DateTime? selected;
  final DesktopMoodInsightsPage host;
  final VoidCallback clear;
  final ValueChanged<DateTime> select;
  @override
  ConsumerState<_PeriodEntries> createState() => _PeriodEntriesState();
}

class _PeriodEntriesState extends ConsumerState<_PeriodEntries> {
  // Fetch only batches reached by the list, even for a very large year.
  static const _size = 32;
  final batches = <int, Future<Map<String, Diary>>>{};
  late final indices = {
    for (final (i, row) in widget.data.rows.indexed) row.id: i,
  };
  Future<Map<String, Diary>> batch(int index) async {
    final ids = widget.data.rows
        .skip(index * _size)
        .take(_size)
        .map((e) => e.id)
        .toList();
    final diaries = await ref
        .read(diaryRepositoryProvider)
        .getDiariesByIds(ids);
    return {for (final d in diaries) d.id: d};
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data,
        filter = widget.filter,
        selected = widget.selected;
    final typo = context.theme.typography;
    final rows = data.rows
        .where(
          (e) =>
              (filter == null || e.mood == filter) &&
              (selected == null || moodDayKey(e.time) == selected),
        )
        .toList();
    final compact = filter == null && selected == null;
    final title = selected != null
        ? formatDesktopFullDate(context, selected)
        : filter?.label(context) ??
              switch (data.scope) {
                .week => context.l10n.insights.weekDiaries,
                .month => context.l10n.insights.monthDiaries,
                .year => context.l10n.insights.yearDiaries,
              };
    final day =
        selected ?? (rows.isEmpty ? data.start : moodDayKey(rows.first.time));
    return Column(
      children: [
        DesktopPaneHeader(
          title: title,
          secondary: rows.isEmpty
              ? null
              : context.l10n.diary.timelineMonthCount(count: rows.length),
          leading: [if (filter != null) MoodGlyph(mood: filter, size: 16)],
          actions: [
            if (!compact)
              MButton(
                variant: .tonal,
                label: context.l10n.insights.all(count: data.rows.length),
                onPressed: widget.clear,
              )
            else
              MButton(
                variant: .plain,
                icon: const Icon(LucideIcons.calendarDays, size: 14),
                label: context.l10n.insights.calendar,
                onPressed: () => widget.host.calendar(day),
              ),
            if (selected != null)
              MIconButton(
                icon: const Icon(LucideIcons.plus),
                tooltip: context.l10n.diary.writeOnDay,
                onPressed: () => widget.host.create(day),
              ),
          ],
        ),
        if (selected != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: .spaceBetween,
                crossAxisAlignment: .center,
                children: [
                  if (data.summary.days[selected]?.average case final score?)
                    Row(
                      mainAxisSize: .min,
                      children: [
                        MoodGlyph(mood: moodLevel(score), size: 16),
                        Text(
                          '  ${score.toStringAsFixed(1)}',
                          style: typo.bodySmall.emphasized.text,
                        ),
                      ],
                    ),
                  MButton(
                    variant: .link,
                    label: context.l10n.insights.inCalendar,
                    onPressed: () => widget.host.calendar(day),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: rows.isEmpty
              ? MEmptyState(title: context.l10n.diary.calendarEmptyDay)
              : ListView.builder(
                  key: ValueKey((selected, filter)),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  itemCount: rows.length,
                  itemBuilder: (context, i) {
                    final entry = rows[i], date = moodDayKey(entry.time);
                    final index = indices[entry.id]! ~/ _size;
                    final group = data.summary.days[date]!;
                    return Column(
                      crossAxisAlignment: .stretch,
                      children: [
                        if (selected == null &&
                            (i == 0 || moodDayKey(rows[i - 1].time) != date))
                          MInkWell(
                            onTap: () => filter == null
                                ? widget.select(date)
                                : widget.host.calendar(date),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 9,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      formatDesktopMonthDayWeekday(
                                        context,
                                        date,
                                      ),
                                      style: typo.bodySmall.emphasized.text,
                                      maxLines: 1,
                                      overflow: .ellipsis,
                                    ),
                                  ),
                                  Text(
                                    filter != null
                                        ? context.l10n.insights.inCalendar
                                        : [
                                            if (group.average case final avg?)
                                              avg.toStringAsFixed(1),
                                            if (group.entries.length > 1)
                                              context.l10n.diary
                                                  .timelineMonthCount(
                                                    count: group.entries.length,
                                                  ),
                                          ].join(' · '),
                                    style: typo.bodySmall.textMuted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        FutureBuilder(
                          future: batches.putIfAbsent(
                            index,
                            () => batch(index),
                          ),
                          builder: (context, snapshot) {
                            if (snapshot.hasError) {
                              return MButton(
                                label: context.l10n.insights.retry,
                                onPressed: () =>
                                    setState(() => batches.remove(index)),
                              );
                            }
                            final diary = snapshot.data?[entry.id];
                            return diary == null
                                ? const SizedBox(height: 72)
                                : Consumer(
                                    builder: (context, ref, _) =>
                                        DesktopDiaryTile(
                                          row: DiaryListRow.fromDiary(
                                            diary,
                                            ref
                                                .watch(
                                                  placeMapProvider,
                                                )[diary.placeId]
                                                ?.name,
                                          ),
                                          lines: compact ? 2 : 3,
                                          thumbnail: compact ? 48 : null,
                                          coverHeight: compact ? null : 132,
                                          date: formatDesktopClock(diary.time),
                                          onTap: () =>
                                              widget.host.onOpenDiary(diary.id),
                                        ),
                                  );
                          },
                        ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }
}
