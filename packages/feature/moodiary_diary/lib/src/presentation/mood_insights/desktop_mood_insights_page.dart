part of 'mood_insights_page.dart';

class DesktopMoodInsightsPage extends ConsumerStatefulWidget {
  const DesktopMoodInsightsPage({
    super.key,
    required this.details,
    required this.showDetails,
    required this.calendar,
    required this.create,
    required this.diaryRow,
  });
  final bool details;
  final VoidCallback showDetails;
  final ValueChanged<DateTime> calendar, create;
  final Widget Function(Diary diary, bool compact) diaryRow;
  @override
  ConsumerState<DesktopMoodInsightsPage> createState() =>
      _DesktopInsightsState();
}

class _DesktopInsightsState extends ConsumerState<DesktopMoodInsightsPage> {
  MoodInsightsScope scope = .month;
  DateTime anchor = moodDayKey(clock.now());
  DateTime? selected;
  DiaryMood? filter;
  late Future<_InsightsData> future;
  late final StreamSubscription<DiaryEvent> subscription;
  Timer? debounce;
  final _focus = FocusNode(skipTraversal: true);

  @override
  void initState() {
    super.initState();
    future = load();
    subscription = ref.read(diaryRepositoryProvider).diaryEvents.listen((_) {
      debounce?.cancel();
      debounce = Timer(
        const Duration(milliseconds: 200),
        () => setState(() => future = load()),
      );
    });
  }

  @override
  void dispose() {
    debounce?.cancel();
    _focus.dispose();
    unawaited(subscription.cancel());
    super.dispose();
  }

  Future<_InsightsData> load() => _InsightsData.load(
    ref.read(moodInsightsRepositoryProvider),
    anchor,
    scope,
  );

  void jump(DateTime date, [MoodInsightsScope? target]) {
    setState(() {
      scope = target ?? scope;
      anchor = date;
      selected = null;
      filter = null;
      future = load();
    });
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
    final repository = ref.read(moodInsightsRepositoryProvider);
    final date = await MPopover.show<DateTime>(
      button,
      anchor: .widget(button),
      builder: (_) => MoodPeriodPicker(
        scope: scope,
        anchor: anchor,
        repository: repository,
        popover: true,
      ),
    );
    if (mounted && date != null) jump(date);
  }

  Widget _toolbar(
    String label,
    _InsightsData? data, {
    required bool wide,
    required bool current,
    required DateTime today,
    required ({DateTime start, DateTime end}) bounds,
  }) {
    final t = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        spacing: 4,
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Builder(
                    builder: (button) => MInkWell(
                      onTap: () => pick(button),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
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
                if (data != null && wide)
                  Text(
                    t.diary.timelineMonthCount(count: data.summary.entryCount),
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
                label: t.insights.week,
              ),
              MSegmentOption(
                value: MoodInsightsScope.month,
                label: t.insights.month,
              ),
              MSegmentOption(
                value: MoodInsightsScope.year,
                label: t.insights.year,
              ),
            ],
            onChanged: (value) => jump(selected ?? anchor, value),
          ),
          MIconButton(
            tooltip: t.insights.previousPeriod,
            icon: const Icon(LucideIcons.chevronLeft),
            onPressed: () => jump(moodDayOffset(bounds.start, -1)),
          ),
          MButton(
            label: t.insights.today,
            variant: .tonal,
            onPressed: current ? null : () => jump(today),
          ),
          MIconButton(
            tooltip: t.insights.nextPeriod,
            icon: const Icon(LucideIcons.chevronRight),
            onPressed: current ? null : () => jump(bounds.end),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final today = moodDayKey(clock.now());
    final bounds = moodPeriodBounds(anchor, scope);
    final current = !today.isBefore(bounds.start) && today.isBefore(bounds.end);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final label = switch (scope) {
      .week => t.insights.weekTitle(
        start: DateFormat.yMMMd(locale).format(bounds.start),
        end: DateFormat.MMMd(locale).format(moodDayOffset(bounds.end, -1)),
      ),
      .month => DateFormat.yMMMM(locale).format(anchor),
      .year => t.insights.pickerYear(year: anchor.year),
    };
    return CallbackShortcuts(
      bindings: {
        if (selected != null || filter != null)
          const SingleActivator(LogicalKeyboardKey.escape): () => choose(),
      },
      child: Focus(
        focusNode: _focus,
        child: FutureBuilder(
          future: future,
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
                                        title: t.insights.loadError,
                                        action: MButton(
                                          label: t.insights.retry,
                                          onPressed: () => jump(anchor),
                                        ),
                                      )
                                    : const Center(child: MSpinner())
                              : !hasMood
                              ? MEmptyState(
                                  icon: LucideIcons.circleDashed,
                                  title: t.insights.empty,
                                  description: t.insights.emptyPeriod(
                                    period: label,
                                  ),
                                  action: current
                                      ? null
                                      : MButton(
                                          variant: .tonal,
                                          label: t.diary.calendarBackToToday,
                                          onPressed: () => jump(today),
                                        ),
                                )
                              : _MoodCharts(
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
  final _InsightsData data;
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
    final t = context.l10n, typo = context.theme.typography;
    final rows = data.rows
        .where(
          (e) =>
              (filter == null || e.mood == filter) &&
              (selected == null || moodDayKey(e.time) == selected),
        )
        .toList();
    final compact = filter == null && selected == null;
    final title = selected != null
        ? TimeFormat.longDate(selected)
        : filter?.label(context) ??
              switch (data.scope) {
                .week => t.insights.weekDiaries,
                .month => t.insights.monthDiaries,
                .year => t.insights.yearDiaries,
              };
    final day =
        selected ?? (rows.isEmpty ? data.start : moodDayKey(rows.first.time));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            spacing: 6,
            children: [
              if (filter != null) MoodGlyph(mood: filter, size: 16),
              Expanded(
                child: Text(
                  '$title  ${t.diary.timelineMonthCount(count: rows.length)}',
                  style: typo.bodyMedium.emphasized.text,
                  maxLines: 1,
                  overflow: .ellipsis,
                ),
              ),
              if (!compact)
                MButton(
                  variant: .tonal,
                  label: t.insights.all(count: data.rows.length),
                  onPressed: widget.clear,
                )
              else
                MButton(
                  variant: .plain,
                  icon: const Icon(LucideIcons.calendarDays, size: 14),
                  label: t.insights.calendar,
                  onPressed: () => widget.host.calendar(day),
                ),
              if (selected != null)
                MIconButton(
                  icon: const Icon(LucideIcons.plus),
                  tooltip: t.desktop.writeOnDay,
                  onPressed: () => widget.host.create(day),
                ),
            ],
          ),
        ),
        if (selected != null)
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 8),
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
                    variant: .plain,
                    label: t.insights.inCalendar,
                    onPressed: () => widget.host.calendar(day),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: rows.isEmpty
              ? MEmptyState(title: t.diary.calendarEmptyDay)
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
                                      '${TimeFormat.monthDay(date)} · ${TimeFormat.weekdayShort(date)}',
                                      style: typo.bodySmall.emphasized.text,
                                      maxLines: 1,
                                      overflow: .ellipsis,
                                    ),
                                  ),
                                  Text(
                                    filter != null
                                        ? t.insights.inCalendar
                                        : [
                                            if (group.average case final avg?)
                                              avg.toStringAsFixed(1),
                                            if (group.entries.length > 1)
                                              t.diary.timelineMonthCount(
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
                                label: t.insights.retry,
                                onPressed: () =>
                                    setState(() => batches.remove(index)),
                              );
                            }
                            final diary = snapshot.data?[entry.id];
                            return diary == null
                                ? const SizedBox(height: 72)
                                : widget.host.diaryRow(diary, compact);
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
