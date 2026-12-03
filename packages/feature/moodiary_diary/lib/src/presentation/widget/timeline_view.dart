import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/application/timeline_controller.dart';
import 'package:moodiary_diary/src/application/timeline_group.dart';
import 'package:moodiary_diary/src/presentation/controllers/diary_selection.dart';
import 'package:moodiary_diary/src/presentation/controllers/home_diary_controller.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_card_parts.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_nav.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_page_scroll.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_tile_frame.dart';
import 'package:moodiary_diary/src/presentation/widget/timeline_sticky_header.dart';
import 'package:moodiary_diary/src/presentation/widget/timeline_tile.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

class DiaryTimelineView extends DiaryPageView {
  const DiaryTimelineView({
    super.key,
    super.filter,
    super.controller,
    super.onRefresh,
    super.refreshEnabled,
    super.refreshLabels,
  });
  @override
  ViewModeType get mode => .timeline;
  @override
  ConsumerState<DiaryTimelineView> createState() => _DiaryTimelineViewState();
}

class _DiaryTimelineViewState extends DiaryPageScroll<DiaryTimelineView> {
  final _probes = TimelineStickyProbes();
  double _headerHeight = 0;
  @override
  double get readingEdge => _headerHeight;

  HomeDiaryListState? _cachedPage;
  List<DiarySummary>? _cachedDiaries;
  DiarySort? _cachedSort;
  List<TimelineMonth> _months = const [];
  List<TimelineEntry> _flat = const [];
  Map<String, int> _monthIndexById = const {};
  Set<int> _monthStarts = const {};
  Map<DateTime, int>? _counts;

  @override
  List<Widget> buildSlivers(HomeDiaryListState page) {
    final filter = widget.filter;
    _counts = ref
        .watch(
          timelineMonthCountsProvider(
            categoryId: filter.categoryId,
            uncategorized: filter.uncategorized,
            tagName: filter.tagName,
            sort: page.sort,
          ),
        )
        .value;
    if (!identical(page, _cachedPage)) {
      final diaries = page.items;
      if (diaries != _cachedDiaries || page.sort != _cachedSort) {
        _months = buildTimeline(diaries, page.sort);
        _flat = [for (final month in _months) ...month.entries];
        final monthIndexById = <String, int>{};
        final monthStarts = <int>{};
        var start = 0;
        for (var i = 0; i < _months.length; i++) {
          final month = _months[i];
          monthStarts.add(start);
          for (final entry in month.entries) {
            monthIndexById[entry.diary.id] = i;
          }
          start += month.entries.length;
        }
        _monthIndexById = monthIndexById;
        _monthStarts = monthStarts;
        _cachedDiaries = diaries;
        _cachedSort = page.sort;
      }
      _cachedPage = page;
    }
    _headerHeight =
        (diaryScaledLineHeight(
                  context,
                  context.theme.typography.titleSmall.emphasized.onSurface,
                ) +
                14)
            .clamp(34.0, double.infinity);
    final flat = _flat;
    final selNotifier = ref.read(diarySelectionProvider.notifier);
    Widget row(int flatIndex) {
      final entry = flat[flatIndex];
      final diary = entry.diary;
      return probe(
        diary.id,
        Consumer(
          builder: (context, ref, _) {
            final syncState = watchDiaryCardSyncState(ref, diary.id);
            final selecting = ref.watch(
              diarySelectionProvider.select(
                (selection) => selection.isNotEmpty,
              ),
            );
            final selected = ref.watch(
              diarySelectionProvider.select(
                (selection) => selection.contains(diary.id),
              ),
            );
            final place = ref.watch(placeByIdProvider(diary.placeId));
            final next = flatIndex == flat.length - 1
                ? null
                : flat[flatIndex + 1];
            return DiaryTimelineTile(
              key: ValueKey(diary.id),
              diary: diary,
              stamp: entry.stamp,
              dayStart: entry.dayStart,
              breakBefore: entry.breakBefore,
              breakAfter: next?.breakBefore ?? false,
              hasAbove: flatIndex > 0,
              moodBelow: next?.diary.mood,
              hasBelow: next != null,
              place: place,
              syncState: syncState,
              selecting: selecting,
              selected: selected,
              onTap: () {
                if (_probes.pointerOnPinnedHeader) return;
                if (selecting) {
                  selNotifier.toggle(diary.id);
                } else {
                  openDiaryDetail(context, diary.id);
                }
              },
              onLongPress: selecting
                  ? null
                  : () {
                      if (_probes.pointerOnPinnedHeader) return;
                      selNotifier.enter(diary.id);
                    },
            );
          },
        ),
      );
    }

    Widget itemTile(int item) {
      final startsMonth = _monthStarts.contains(item);
      final id = flat[item].diary.id;
      return TimelineItemProbe(
        key: itemKey(id),
        probes: _probes,
        id: id,
        startsMonth: startsMonth,
        child: Column(
          children: [
            if (startsMonth) SizedBox(height: _headerHeight),
            row(item),
          ],
        ),
      );
    }

    final center = centerIndex;
    const padding = EdgeInsets.symmetric(horizontal: 10);
    return [
      SliverPadding(
        padding: padding,
        sliver: SliverList.builder(
          itemCount: center,
          findChildIndexCallback: childIndex(0, center, reverse: true),
          itemBuilder: (_, index) => itemTile(center - 1 - index),
        ),
      ),
      SliverPadding(
        key: centerKey,
        padding: padding,
        sliver: SliverList.builder(
          itemCount: flat.length - center,
          findChildIndexCallback: childIndex(center, flat.length),
          itemBuilder: (_, index) => itemTile(center + index),
        ),
      ),
      TimelineLayoutBeacon(probes: _probes),
    ];
  }

  @override
  Widget wrapScrollView(
    BuildContext context,
    HomeDiaryListState page,
    Widget child,
  ) {
    if (page.items.isEmpty) return child;
    final counts = _counts;
    final height = _headerHeight;
    return TimelineStickyHeaderHost(
      probes: _probes,
      scrollListenable: scrollController,
      months: _months,
      monthIndexById: _monthIndexById,
      counts: counts,
      headerHeight: height,
      headerBuilder: (_, month) =>
          _MonthHeader(month: month, count: counts?[month], height: height),
      child: child,
    );
  }
}

class _MonthHeader extends StatelessWidget {
  final DateTime month;
  final int? count;
  final double height;

  const _MonthHeader({
    required this.month,
    required this.count,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Semantics(
      header: true,
      child: Stack(
        clipBehavior: .none,
        children: [
          // 两个吸顶头交接在小数像素上，各自抗锯齿会透出上个月的时间轴。
          // 靠前的分组后画、压在上面，所以由它的底色整块向下多盖 1px 封住交接行。
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: -1,
            child: ColoredBox(color: colors.surface),
          ),
          Container(
            height: height,
            padding: const .symmetric(horizontal: 10),
            alignment: .centerLeft,
            child: Row(
              children: [
                Text(
                  TimeFormat.monthTitle(month),
                  style:
                      context.theme.typography.titleSmall.emphasized.onSurface,
                ),
                if (count != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    context.l10n.diary.timelineMonthCount(count: count!),
                    style: context.theme.typography.labelSmall.onSurfaceVariant
                        .copyWith(fontFeatures: const [.tabularFigures()]),
                  ),
                ],
                const SizedBox(width: 10),
                Expanded(
                  child: Divider(height: 1, color: colors.outlineVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
