import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

import '../widget/diary_entry_tile.dart';
import '../widget/today_glyph.dart';
import 'mood_calendar.dart';
import 'mood_insights_data.dart';
import 'mood_patterns.dart';
import 'mood_period_controller.dart';
import 'mood_period_header.dart';
import 'mood_period_picker.dart';

class MobileMoodInsightsPage extends ConsumerStatefulWidget {
  const MobileMoodInsightsPage({super.key});

  factory MobileMoodInsightsPage.fromRoute(GoRouterState state) =>
      const MobileMoodInsightsPage();

  @override
  ConsumerState<MobileMoodInsightsPage> createState() =>
      _MobileMoodInsightsPageState();
}

class _MobileMoodInsightsPageState extends ConsumerState<MobileMoodInsightsPage>
    with RouteAware {
  DateTime? _selected;
  MoodInsightsScope get _scope => _period.scope;
  DateTime get _anchor => _period.anchor;
  late final _period = MoodPeriodController(
    ref.read(moodInsightsRepositoryProvider),
    ref.read(diaryRepositoryProvider).diaryEvents,
    context.firstWeekday,
  )..addListener(_changed);

  void _changed() => setState(() {});

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _period.firstWeekday = context.firstWeekday;
    final route = ModalRoute.of(context);
    if (route is PageRoute) moodiaryRouteObserver.subscribe(this, route);
  }

  @override
  void didPopNext() => _period.refresh();

  @override
  void dispose() {
    _period.dispose();
    moodiaryRouteObserver.unsubscribe(this);
    super.dispose();
  }

  void _jump(DateTime anchor, {MoodInsightsScope? scope}) {
    final targetScope = scope ?? _scope;
    final today = moodDayKey(clock.now());
    final first = context.firstWeekday;
    if (moodPeriodBounds(anchor, targetScope, first).start.isAfter(today)) {
      return;
    }
    _selected = null;
    _period.jump(anchor, targetScope);
  }

  void _changeScope(MoodInsightsScope scope) => _jump(_anchor, scope: scope);

  void _move(int direction) {
    final start = _period.bounds.start;
    _jump(switch (_scope) {
      .week => moodDayOffset(start, direction * 7),
      .month => DateTime(start.year, start.month + direction),
      .year => DateTime(start.year + direction),
    });
  }

  Future<void> _pickPeriod() async {
    final date = await MSheet.show<DateTime>(
      context,
      builder: (_) => MoodPeriodPicker(
        scope: _scope,
        anchor: _anchor,
        repository: _period.repository,
      ),
    );
    if (mounted && date != null) _jump(date);
  }

  @override
  Widget build(BuildContext context) {
    final bounds = _period.bounds;
    final today = moodDayKey(clock.now());
    final containsToday =
        !today.isBefore(bounds.start) && today.isBefore(bounds.end);
    return MScaffold(
      appBar: MAppBar(
        title: Text(context.l10n.insights.title),
        actions: [
          if (!containsToday)
            MIconButton(
              tooltip: context.l10n.diary.calendarBackToToday,
              icon: TodayGlyph(day: today.day),
              onPressed: () => _jump(today),
            ),
        ],
      ),
      body: GestureDetector(
        behavior: .opaque,
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity.abs() > 300) _move(velocity > 0 ? -1 : 1);
        },
        child: ListView(
          padding: .fromLTRB(
            12,
            4,
            12,
            12 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            MoodPeriodHeader(
              scope: _scope,
              start: bounds.start,
              end: bounds.end,
              onPickPeriod: _pickPeriod,
              onChanged: _changeScope,
            ),
            FutureBuilder<MoodInsightsData>(
              future: _period.future,
              builder: (context, snapshot) {
                final loading = snapshot.connectionState != .done;
                if (!loading && snapshot.hasError) {
                  return _Block(
                    child: Column(
                      children: [
                        Text(context.l10n.insights.loadError),
                        MButton(
                          variant: .plain,
                          label: context.l10n.insights.retry,
                          onPressed: _period.refresh,
                        ),
                      ],
                    ),
                  );
                }
                return MDelayedLoading(
                  loading: loading,
                  loadKey: _period.future,
                  builder: (context, showLoading) {
                    if (loading && !showLoading && !snapshot.hasData) {
                      return const SizedBox.shrink();
                    }
                    final data = showLoading
                        ? MoodInsightsData.placeholder(
                            _scope,
                            context.firstWeekday,
                            bounds.start,
                            bounds.end,
                            context.l10n.insights.weekDiaries,
                          )
                        : snapshot.requireData;
                    final scope = data.scope;
                    final period = (start: data.start, end: data.end);
                    if (data.summary.average == null) {
                      return _Block(
                        child: Padding(
                          padding: const .symmetric(vertical: 32),
                          child: Center(
                            child: Text(
                              context.l10n.insights.empty,
                              style:
                                  context.theme.typography.bodyMedium.textMuted,
                            ),
                          ),
                        ),
                      );
                    }
                    return MSkeleton(
                      enabled: showLoading,
                      child: Column(
                        crossAxisAlignment: .stretch,
                        children: [
                          _Block(
                            child: _Summary(data: data, scope: scope),
                          ),
                          if (scope != .week)
                            _Block(
                              title: scope == .month
                                  ? context.l10n.insights.calendar
                                  : context.l10n.insights.yearPixels,
                              child: Column(
                                crossAxisAlignment: .stretch,
                                children: [
                                  MoodCalendar(
                                    scope: scope,
                                    start: period.start,
                                    days: data.summary.days,
                                    selected: _selected,
                                    onMonthSelected: (month) =>
                                        _jump(month, scope: .month),
                                    onSelected: (day) => setState(
                                      () => _selected = day == _selected
                                          ? null
                                          : day,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  _dayFooter(data),
                                ],
                              ),
                            ),
                          _Block(
                            title: scope == .year
                                ? context.l10n.insights.monthlyTrend
                                : context.l10n.insights.trend,
                            child: _trend(data),
                          ),
                          if (scope == .week)
                            _Block(
                              title: context.l10n.insights.weekDiaries,
                              inkBleed: _WeekEntries.inkBleed,
                              child: _WeekEntries(days: data.summary.days),
                            ),
                          if (scope != .week) ...[
                            _Block(
                              title: context.l10n.insights.distribution,
                              child: MoodDistribution(
                                counts: data.summary.distribution,
                              ),
                            ),
                            _Block(
                              title: context.l10n.insights.weekdayPattern,
                              child: MoodWeekdayPattern(
                                averages: data.weekdays,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _trend(MoodInsightsData data) {
    final (_, values, labels) = data.series(
      Localizations.localeOf(context).toLanguageTag(),
    );
    return MLineChart(
      values: values,
      connectGaps: true,
      yMin: 1,
      yMax: 5,
      baseline: 3,
      yLabelBuilder: (tick) =>
          MoodGlyph(mood: DiaryMood.fromScore(tick), size: 14),
      xLabels: labels,
      pointColor: (_, value) => moodLevel(value)!.colorOf(context),
      semanticsLabel: data.scope == .year
          ? context.l10n.insights.monthlyTrend
          : context.l10n.insights.trend,
    );
  }

  Widget _dayFooter(MoodInsightsData data) {
    final day = _selected;
    final info = data.summary.days[day];
    // Fixed, so the View button doesn't grow the card when it appears.
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    day == null
                        ? ''
                        : context.l10n.insights.dayDetail(
                            date: TimeFormat.monthDay(day),
                            level:
                                info?.level?.label(context) ??
                                context.l10n.insights.unrecorded,
                          ),
                    maxLines: 1,
                    overflow: .ellipsis,
                    style: context.theme.typography.labelMedium.textMuted,
                  ),
                ),
                if (day != null)
                  MButton(
                    variant: .plain,
                    label: context.l10n.insights.view,
                    onPressed: info == null ? null : () => _showDay(day),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          MHeatmapLegend(
            lessLabel: DiaryMood.awful.label(context),
            moreLabel: DiaryMood.great.label(context),
            colors: [
              for (final mood in DiaryMood.values) mood.colorOf(context),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showDay(DateTime day) async {
    Future<List<Diary>> load() async {
      try {
        return await ref
            .read(diaryRepositoryProvider)
            .getDiariesByDateRange(
              day,
              moodDayOffset(day, 1).subtract(const Duration(microseconds: 1)),
            );
      } catch (e, s) {
        logger.e('Mood day diaries load failed', error: e, stackTrace: s);
        rethrow;
      }
    }

    final future = load();
    await MSheet.show<void>(
      context,
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight:
              MediaQuery.sizeOf(context).height * .75 -
              48 -
              MediaQuery.viewPaddingOf(context).bottom,
        ),
        child: MSheetScaffold<void>(
          title: TimeFormat.longDate(day),
          icon: LucideIcons.calendarDays,
          slivers: [
            FutureBuilder<List<Diary>>(
              future: future,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: const .all(14),
                      child: Center(
                        heightFactor: 1,
                        child: Text(context.l10n.insights.loadError),
                      ),
                    ),
                  );
                }
                final loading = snapshot.connectionState != .done;
                return MDelayedLoading(
                  loading: loading,
                  loadKey: future,
                  builder: (context, showLoading) {
                    if (loading && !showLoading) {
                      return const SliverToBoxAdapter();
                    }
                    final diaries =
                        snapshot.data ??
                        [
                          for (var i = 0; i < 2; i++)
                            Diary(
                              id: 'skeleton-$i',
                              content: TiptapContent.wrapPlainText(
                                context.l10n.insights.weekDiaries,
                              ),
                              contentText: context.l10n.insights.weekDiaries,
                              time: day,
                              lastModified: day,
                              show: true,
                              imageName: const [],
                              audioName: const [],
                              videoName: const [],
                              type: DiaryType.tiptap.value,
                            ),
                        ];
                    return SliverList.builder(
                      itemCount: diaries.length,
                      itemBuilder: (context, index) => MSkeleton(
                        enabled: showLoading,
                        child: DiaryEntryTile(diary: diaries[index]),
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  static const double _padding = 14.0;

  final String? title;

  // How far a press highlight extends into the card padding.
  final double inkBleed;

  final Widget child;
  const _Block({this.title, this.inkBleed = 0, required this.child});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const .only(bottom: 12),
    child: MSurface(
      child: Padding(
        padding: .symmetric(
          horizontal: _padding - inkBleed,
          vertical: _padding,
        ),
        child: Column(
          crossAxisAlignment: .stretch,
          children: [
            if (title != null) ...[
              Padding(
                padding: .symmetric(horizontal: inkBleed),
                child: Text(
                  title!,
                  style: context.theme.typography.titleSmall.emphasized.text,
                ),
              ),
              const SizedBox(height: 14),
            ],
            child,
          ],
        ),
      ),
    ),
  );
}

class _Summary extends StatelessWidget {
  final MoodInsightsData data;
  final MoodInsightsScope scope;
  const _Summary({required this.data, required this.scope});
  @override
  Widget build(BuildContext context) {
    final summary = data.summary;
    final delta = moodPeriodDelta(summary, data.previous);
    final recorded =
        summary.days.entries.where((e) => e.value.average != null).toList()
          ..sort((a, b) => b.value.average!.compareTo(a.value.average!));
    Widget metric(String value, String label) => Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: context.theme.typography.titleMedium.emphasized.text
                .copyWith(fontFeatures: const [.tabularFigures()]),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: .center,
            style: context.theme.typography.labelSmall.textMuted,
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Row(
          spacing: 10,
          children: [
            MoodGlyph(mood: moodLevel(summary.average), size: 40),
            Expanded(
              child: Column(
                crossAxisAlignment: .start,
                children: [
                  Text(
                    summary.average!.toStringAsFixed(1),
                    style: context
                        .theme
                        .typography
                        .headlineSmall
                        .emphasized
                        .text
                        .copyWith(fontFeatures: const [.tabularFigures()]),
                  ),
                  Text(
                    moodLevel(summary.average)!.label(context),
                    style: context.theme.typography.bodyMedium.textMuted,
                  ),
                ],
              ),
            ),
            if (delta != null)
              Skeleton.leaf(child: MoodDeltaPill(delta: delta)),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          crossAxisAlignment: .start,
          children: [
            metric(
              scope == .week
                  ? context.l10n.insights.recordedWeek(
                      count: summary.recordedDays,
                    )
                  : '${summary.recordedDays}',
              context.l10n.insights.recordedDays,
            ),
            metric('${summary.entryCount}', context.l10n.insights.entries),
            if (scope == .week)
              metric(
                TimeFormat.weekdayShort(recorded.first.key),
                context.l10n.insights.bestDay,
              )
            else
              metric(
                context.l10n.insights.streakDays(
                  count: summary.longestGoodStreak,
                ),
                context.l10n.insights.streak,
              ),
          ],
        ),
      ],
    );
  }
}

class _WeekEntries extends StatelessWidget {
  final Map<DateTime, MoodInsightDay> days;
  const _WeekEntries({required this.days});

  static const inkBleed = 8.0;

  @override
  Widget build(BuildContext context) {
    final dates = days.keys.toList()..sort((a, b) => b.compareTo(a));
    final outer =
        MuiRadius.of(context) ?? context.theme.containerBorderRadius(.group);
    final rowRadius = MuiRadius.inside(outer, _Block._padding - inkBleed);
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        for (final day in dates) ...[
          Padding(
            padding: const .symmetric(horizontal: inkBleed, vertical: 8),
            child: Text(
              context.l10n.insights.dayHeader(
                date: TimeFormat.monthDay(day),
                weekday: day == moodDayKey(clock.now())
                    ? context.l10n.insights.today
                    : TimeFormat.weekdayShort(day),
              ),
              style: context.theme.typography.labelMedium.emphasized.textMuted,
            ),
          ),
          for (final entry
              in (days[day]!.entries.toList()
                ..sort((a, b) => b.time.compareTo(a.time))))
            MInkWell(
              borderRadius: rowRadius,
              onTap: () => DiaryRoute(diaryId: entry.id).push(context),
              child: Padding(
                padding: const .symmetric(horizontal: inkBleed, vertical: 10),
                child: Row(
                  spacing: 8,
                  children: [
                    MoodGlyph(mood: entry.mood, size: 18),
                    Text(
                      TimeFormat.clock(entry.time),
                      style: context.theme.typography.labelSmall.textMuted
                          .copyWith(fontFeatures: const [.tabularFigures()]),
                    ),
                    Expanded(
                      child: Text(
                        diarySnippet(entry.preview, maxChars: 60),
                        maxLines: 1,
                        overflow: .ellipsis,
                        style: context.theme.typography.bodyMedium.text,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }
}
