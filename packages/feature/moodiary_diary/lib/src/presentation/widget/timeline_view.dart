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
  double _headerHeight = 0;
  @override
  double get readingEdge => isReverseSide ? 0 : _headerHeight;

  HomeDiaryListState? _cachedPage;
  List<DiarySummary>? _cachedDiaries;
  DiarySort? _cachedSort;
  late List<TimelineMonth> _months;
  late List<TimelineEntry> _flat;

  @override
  List<Widget> buildSlivers(HomeDiaryListState page) {
    final filter = widget.filter;
    final counts = ref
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
              onTap: selecting
                  ? () => selNotifier.toggle(diary.id)
                  : () => openDiaryDetail(context, diary.id),
              onLongPress: selecting ? null : () => selNotifier.enter(diary.id),
            );
          },
        ),
      );
    }

    final center = centerIndex;
    final beforeHeaders = <int, Widget>{};
    final forward = <Widget>[];
    var start = 0;
    for (final month in _months) {
      final end = start + month.entries.length;
      if (start < center) {
        beforeHeaders[start] = _MonthHeader(
          month: month.month,
          count: counts?[month.month],
          height: _headerHeight,
        );
      }
      if (end > center) {
        final base = start < center ? center : start;
        forward.add(
          SliverMainAxisGroup(
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate: _MonthHeaderDelegate(
                  month: month.month,
                  count: counts?[month.month],
                  height: _headerHeight,
                ),
              ),
              SliverList.builder(
                itemCount: end - base,
                findChildIndexCallback: childIndex(base, end),
                itemBuilder: (_, index) => KeyedSubtree(
                  key: itemKey(flat[base + index].diary.id),
                  child: row(base + index),
                ),
              ),
            ],
          ),
        );
      }
      start = end;
    }
    const padding = EdgeInsets.symmetric(horizontal: 10);
    return [
      SliverPadding(
        padding: padding,
        sliver: SliverList.builder(
          itemCount: center,
          findChildIndexCallback: childIndex(0, center, reverse: true),
          itemBuilder: (_, index) {
            final item = center - 1 - index;
            return Column(
              key: itemKey(flat[item].diary.id),
              children: [?beforeHeaders[item], row(item)],
            );
          },
        ),
      ),
      SliverPadding(
        key: centerKey,
        padding: padding,
        sliver: SliverMainAxisGroup(slivers: forward),
      ),
    ];
  }
}

class _MonthHeaderDelegate extends SliverPersistentHeaderDelegate {
  final DateTime month;
  final int? count;
  final double height;

  const _MonthHeaderDelegate({
    required this.month,
    required this.count,
    required this.height,
  });

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      _MonthHeader(month: month, count: count, height: height);

  @override
  bool shouldRebuild(covariant _MonthHeaderDelegate old) =>
      old.month != month || old.count != count || old.height != height;
}

// 主题必须在子 Widget 里读：父级同帧重建时 header Element 的 dirty 会被
// update() 清掉而不重跑 delegate.build，切深浅色后吸顶头就停在旧配色。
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
