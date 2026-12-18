import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';

import 'desktop_dates.dart';
import 'diary_workspace.dart';
import 'editor_pane.dart';
import 'navigation.dart';

DateTime _day(DateTime date) => DateTime(date.year, date.month, date.day);

class DesktopCalendarPage extends ConsumerStatefulWidget {
  const DesktopCalendarPage({super.key, this.initialDay});
  final DateTime? initialDay;
  @override
  ConsumerState<DesktopCalendarPage> createState() => _CalendarState();
}

class _CalendarState extends ConsumerState<DesktopCalendarPage> {
  late DateTime selected = _day(widget.initialDay ?? DateTime.now());
  bool year = false;
  late Future<List<Diary>> month;
  late final StreamSubscription<DiaryEvent> subscription;
  Timer? debounce;

  @override
  void initState() {
    super.initState();
    month = _load();
    subscription = ref.read(diaryRepositoryProvider).diaryEvents.listen((_) {
      debounce?.cancel();
      debounce = Timer(const Duration(milliseconds: 200), () {
        setState(() => month = _load());
        if (year) {
          unawaited(
            ref.read(dashboardControllerProvider.notifier).refreshIfStale(),
          );
        }
      });
    });
  }

  DesktopNavigation? _nav;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _nav = DesktopScope.maybeOf(context);
    _nav?.calendarToday = _today;
  }

  void _today() {
    year = false;
    _select(DateTime.now());
  }

  @override
  void dispose() {
    if (_nav?.calendarToday == _today) _nav?.calendarToday = null;
    debounce?.cancel();
    unawaited(subscription.cancel());
    super.dispose();
  }

  Future<List<Diary>> _load() => ref
      .read(diaryRepositoryProvider)
      .getDiariesByDateRange(
        DateTime(selected.year, selected.month),
        DateTime(
          selected.year,
          selected.month + 1,
        ).subtract(const Duration(microseconds: 1)),
      );
  void _select(DateTime date) {
    final changed = date.year != selected.year || date.month != selected.month;
    setState(() {
      selected = _day(date);
      if (changed) month = _load();
    });
  }

  void _step(int delta) {
    final next = DateTime(
      selected.year,
      selected.month + (year ? 12 : 1) * delta,
    );
    _select(
      DateTime(
        next.year,
        next.month,
        selected.day.clamp(1, DateTime(next.year, next.month + 1, 0).day),
      ),
    );
  }

  void _write(DateTime date) => DesktopScope.of(context).create(date);
  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final days = year
        ? ref.watch(dashboardControllerProvider).value?.byDay
        : null;
    final places = ref.watch(placeMapProvider);
    final categories = {
      for (final c
          in ref.watch(orderedCategoriesProvider).value ?? const <Category>[])
        c.id: c,
    };
    final today = _day(DateTime.now());
    return FutureBuilder(
      future: month,
      builder: (context, snapshot) {
        final data = snapshot.connectionState == ConnectionState.done
            ? snapshot.data
            : null;
        final entries = <DateTime, List<DiaryListRow>>{};
        for (final d in data ?? const <Diary>[]) {
          (entries[_day(d.time.toLocal())] ??= []).add(
            DiaryListRow.fromDiary(d, places[d.placeId]?.name),
          );
        }
        for (final list in entries.values) {
          list.sort((a, b) => a.time.compareTo(b.time));
        }
        final current = entries[selected] ?? const <DiaryListRow>[];
        final total = year
            ? days?.entries
                  .where((e) => e.key.year == selected.year)
                  .fold<int>(0, (sum, e) => sum + e.value.count)
            : data?.length;
        return Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  _toolbar(total),
                  if (year)
                    Expanded(
                      child: _Year(
                        year: selected.year,
                        days: days ?? const {},
                        onTap: (date) {
                          year = false;
                          _select(date);
                        },
                      ),
                    )
                  else if (snapshot.hasError)
                    Expanded(child: MEmptyState(title: t.common.loadFailed))
                  else
                    _grid(entries, categories, today),
                ],
              ),
            ),
            if (!year) ...[
              const MDivider.vertical(),
              _dayPane(
                current,
                today,
                loading: data == null,
                failed: snapshot.hasError,
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _toolbar(int? total) {
    final t = context.l10n, typo = context.theme.typography;
    return SizedBox(
      height: 48,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 16, 0),
        child: Row(
          spacing: 4,
          children: [
            Flexible(
              flex: 5,
              child: Builder(
                builder: (anchor) => MInkWell(
                  onTap: () async {
                    final picked = await MDatePicker.show(
                      context,
                      anchor: .widget(anchor),
                      initial: selected,
                      first: DateTime(1),
                      last: DateTime(9999, 12, 31),
                    );
                    if (picked != null && mounted) {
                      year = false;
                      _select(picked);
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: .min,
                      children: [
                        Flexible(
                          child: Text(
                            year
                                ? t.insights.pickerYear(year: selected.year)
                                : formatDesktopMonthGroup(context, selected),
                            style: typo.titleMedium.emphasized.text,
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
            if (total != null)
              Flexible(
                flex: 2,
                child: Text(
                  t.diary.timelineMonthCount(count: total),
                  style: typo.bodySmall.textMuted,
                  maxLines: 1,
                  overflow: .ellipsis,
                ),
              ),
            const Spacer(),
            MSegmentedControl<bool>(
              selected: year,
              options: [
                MSegmentOption(value: false, label: t.insights.month),
                MSegmentOption(value: true, label: t.insights.year),
              ],
              onChanged: (v) {
                setState(() => year = v);
                if (v) {
                  unawaited(
                    ref
                        .read(dashboardControllerProvider.notifier)
                        .refreshIfStale(),
                  );
                }
              },
            ),
            MIconButton(
              tooltip: t.insights.previousPeriod,
              icon: const Icon(LucideIcons.chevronLeft),
              onPressed: () => _step(-1),
            ),
            MButton(
              label: t.insights.today,
              variant: .tonal,
              onPressed: _today,
            ),
            MIconButton(
              tooltip: t.insights.nextPeriod,
              icon: const Icon(LucideIcons.chevronRight),
              onPressed: () => _step(1),
            ),
          ],
        ),
      ),
    );
  }

  Widget _grid(
    Map<DateTime, List<DiaryListRow>> entries,
    Map<String, Category> categories,
    DateTime today,
  ) {
    final typo = context.theme.typography;
    final first = DateTime(selected.year, selected.month);
    final offset = first.weekday % 7;
    final weeks =
        (offset + DateTime(first.year, first.month + 1, 0).day + 6) ~/ 7;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          spacing: 6,
          children: [
            SizedBox(
              height: 22,
              child: Row(
                spacing: 6,
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Text(
                          formatDesktopWeekday(
                            context,
                            DateTime(first.year, first.month, 1 - offset + i),
                          ),
                          style: typo.bodySmall.textMuted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            for (var w = 0; w < weeks; w++)
              Expanded(
                child: Row(
                  spacing: 6,
                  children: [
                    for (var i = 0; i < 7; i++)
                      Expanded(
                        child: Builder(
                          builder: (context) {
                            final date = DateTime(
                              first.year,
                              first.month,
                              1 - offset + w * 7 + i,
                            );
                            return _cell(
                              context,
                              date,
                              entries[date] ?? const [],
                              categories,
                              today,
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _dayPane(
    List<DiaryListRow> current,
    DateTime today, {
    required bool loading,
    required bool failed,
  }) {
    final t = context.l10n, typo = context.theme.typography;
    return SizedBox(
      width: MediaQuery.sizeOf(context).width < 920 ? 236 : 300,
      child: Column(
        children: [
          SizedBox(
            height: 48,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Text(
                      formatDesktopMonthDayWeekday(context, selected),
                      style: typo.bodyMedium.emphasized.text,
                      maxLines: 1,
                      overflow: .ellipsis,
                    ),
                  ),
                  if (current.isNotEmpty)
                    Text(
                      t.diary.timelineMonthCount(count: current.length),
                      style: typo.bodySmall.textMuted,
                    ),
                  if (current.isNotEmpty)
                    MIconButton(
                      icon: const Icon(LucideIcons.plus),
                      tooltip: t.desktop.writeOnDay,
                      onPressed: () => _write(selected),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: loading
                ? Center(
                    child: failed
                        ? Text(t.common.loadFailed)
                        : const MSpinner(),
                  )
                : current.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: .min,
                      spacing: 12,
                      children: [
                        Text(
                          selected == today
                              ? t.desktop.noDiaryToday
                              : t.diary.calendarEmptyDay,
                          style: typo.bodyMedium.text,
                        ),
                        MButton(
                          label: t.desktop.writeOnDay,
                          variant: .tonal,
                          icon: const Icon(LucideIcons.plus),
                          onPressed: () => _write(selected),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    key: PageStorageKey(selected),
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
                    itemCount: current.length,
                    itemBuilder: (_, i) {
                      final row = current[i];
                      return DesktopDiaryTile(
                        row: row,
                        lines: 3,
                        spacing: 8,
                        coverHeight: 140,
                        date: formatDesktopClock(row.time),
                        onTap: () {
                          ref.read(homeDiaryFilterProvider.notifier).reset();
                          DesktopScope.of(context).open(row.id);
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _cell(
    BuildContext context,
    DateTime date,
    List<DiaryListRow> rows,
    Map<String, Category> categories,
    DateTime today,
  ) {
    final theme = context.theme, c = theme.colors, typo = theme.typography;
    final active = date == selected, inMonth = date.month == selected.month;
    final cover = rows.firstOrNull?.cover;
    return Semantics(
      selected: active,
      label: formatDesktopMonthDayWeekday(context, date),
      child: MInkWell(
        key: ValueKey(date),
        borderRadius: theme.containerBorderRadius(.group),
        backgroundColor: active
            ? c.selected
            : inMonth
            ? c.fillSubtle
            : MColors.transparent,
        hoverColor: active ? c.selected : c.fill,
        pressedColor: c.fillHover,
        onTap: () => _select(date),
        onSecondaryTapAt: (position) {
          _select(date);
          unawaited(
            MMenu.showAt<String>(
              context,
              position,
              entries: [
                MMenuEntry(
                  value: 'write',
                  label: context.l10n.desktop.writeOnDay,
                  icon: LucideIcons.plus,
                  onSelected: () => _write(date),
                ),
              ],
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: LayoutBuilder(
            builder: (context, box) {
              final limit = cover != null
                  ? 1
                  : ((box.maxHeight - 26) ~/ 20).clamp(0, 2);
              return Column(
                crossAxisAlignment: .stretch,
                children: [
                  SizedBox(
                    height: 22,
                    child: Row(
                      children: [
                        Flexible(
                          child: Container(
                            padding: date == today
                                ? EdgeInsets.zero
                                : const EdgeInsets.symmetric(horizontal: 4),
                            alignment: date == today
                                ? Alignment.center
                                : Alignment.centerLeft,
                            width: date == today ? 22 : null,
                            decoration: date == today
                                ? BoxDecoration(shape: .circle, color: c.accent)
                                : null,
                            child: Text(
                              date != today &&
                                      date.day == 1 &&
                                      box.maxWidth > 72
                                  ? formatDesktopMonthDay(context, date)
                                  : '${date.day}',
                              maxLines: 1,
                              style: typo.bodySmall.emphasized.withColor(
                                date == today
                                    ? c.onAccent
                                    : inMonth
                                    ? c.text
                                    : c.textMuted,
                              ),
                            ),
                          ),
                        ),
                        if (rows.length > 1 && box.maxWidth > 60)
                          Text(
                            context.l10n.diary.timelineMonthCount(
                              count: rows.length,
                            ),
                            style: typo.bodySmall.textMuted,
                          ),
                      ],
                    ),
                  ),
                  if (cover != null && box.maxHeight > 48)
                    Expanded(
                      child: DesktopDiaryCover(
                        cover,
                        radius: MuiRadius.inside(
                          theme.containerBorderRadius(.group),
                          6,
                        ),
                        cacheWidth: 280,
                      ),
                    ),
                  if (box.maxHeight >= 42)
                    for (final row in rows.take(limit))
                      SizedBox(
                        height: 20,
                        child: Row(
                          spacing: 5,
                          children: [
                            if (categories[row.categoryId] case final category?)
                              DesktopCategoryMark(category, size: 6),
                            Expanded(
                              child: Text(
                                row.title.isEmpty
                                    ? context.l10n.common.untitled
                                    : row.title,
                                style: typo.bodySmall.text,
                                maxLines: 1,
                                overflow: .ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                  if (cover == null &&
                      rows.length > limit &&
                      box.maxHeight >= 42 + 20 * limit)
                    Text(
                      '+${context.l10n.diary.timelineMonthCount(count: rows.length - limit)}',
                      style: typo.bodySmall.textMuted,
                      maxLines: 1,
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Year extends StatelessWidget {
  const _Year({required this.year, required this.days, required this.onTap});
  final int year;
  final Map<DateTime, DayWriting> days;
  final ValueChanged<DateTime> onTap;
  @override
  Widget build(BuildContext context) {
    final today = _day(DateTime.now());
    final theme = context.theme, c = theme.colors, typo = theme.typography;
    final totals = List.filled(13, 0);
    for (final entry in days.entries) {
      if (entry.key.year == year) totals[entry.key.month] += entry.value.count;
    }
    return LayoutBuilder(
      builder: (context, box) => GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        itemCount: 12,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: (box.maxWidth ~/ 236).clamp(1, 4),
          mainAxisExtent: 222,
          crossAxisSpacing: 14,
          mainAxisSpacing: 10,
        ),
        itemBuilder: (context, index) {
          final first = DateTime(year, index + 1),
              count = DateTime(year, index + 2, 0).day,
              offset = first.weekday % 7;
          final current = today.year == year && today.month == first.month;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: MuiShape.decoration(
              borderRadius: theme.containerBorderRadius(.group),
              color: current ? c.fillSubtle : MColors.transparent,
            ),
            child: Column(
              children: [
                MInkWell(
                  onTap: () => onTap(first),
                  child: SizedBox(
                    height: 24,
                    child: Row(
                      spacing: 6,
                      children: [
                        Text(
                          DateFormat.MMM(
                            Localizations.localeOf(context).toLanguageTag(),
                          ).format(first),
                          style: typo.bodyMedium.emphasized.text,
                        ),
                        Text(
                          context.l10n.diary.timelineMonthCount(
                            count: totals[first.month],
                          ),
                          style: typo.bodySmall.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  height: 20,
                  child: Row(
                    children: [
                      for (var i = 0; i < 7; i++)
                        Expanded(
                          child: Center(
                            child: Text(
                              DateFormat(
                                'EEEEE',
                                Localizations.localeOf(context).toLanguageTag(),
                              ).format(moodDayOffset(first, i - offset)),
                              style: typo.labelSmall.textMuted,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                for (var w = 0; w < 6; w++)
                  Expanded(
                    child: Row(
                      children: [
                        for (var i = 0; i < 7; i++)
                          Expanded(
                            child: _yearDay(
                              context,
                              first,
                              w * 7 + i - offset + 1,
                              count,
                              today,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _yearDay(
    BuildContext context,
    DateTime first,
    int n,
    int count,
    DateTime today,
  ) {
    if (n < 1 || n > count) return const SizedBox.shrink();
    final theme = context.theme, c = theme.colors, typo = theme.typography;
    final date = DateTime(year, first.month, n);
    final writing = days[date];
    final level = writing == null
        ? 0
        : (writing.level > 0 ? writing.level : writing.count).clamp(1, 4);
    final now = date == today;
    final future = date.isAfter(today) && writing == null;
    final color = switch (level) {
      1 => c.fill,
      2 => c.fillHover,
      3 => c.fillPressed,
      4 => c.borderHover,
      _ => MColors.transparent,
    };
    return Semantics(
      label: [
        formatDesktopMonthDayWeekday(context, date),
        if (writing != null)
          context.l10n.diary.timelineMonthCount(count: writing.count),
      ].join(' · '),
      child: MInkWell(
        key: ValueKey(date),
        onTap: future ? null : () => onTap(date),
        child: Center(
          child: Container(
            alignment: Alignment.center,
            width: now ? 24 : 28,
            height: 24,
            decoration: BoxDecoration(
              shape: now ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: now
                  ? null
                  : BorderRadius.circular(MuiRadius.forHeight(24)),
              color: now ? c.accent : color,
            ),
            child: Text(
              '$n',
              style: now
                  ? typo.bodySmall.emphasized.withColor(c.onAccent)
                  : future
                  ? typo.bodySmall.withColor(
                      c.text.withValues(alpha: theme.states.disabledOpacity),
                    )
                  : level > 0
                  ? typo.bodySmall.emphasized.text
                  : typo.bodySmall.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}
