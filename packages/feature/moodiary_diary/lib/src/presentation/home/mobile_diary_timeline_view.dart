import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/application/timeline_controller.dart';
import 'package:moodiary_diary/src/application/timeline_group.dart';
import 'package:moodiary_diary/src/presentation/controllers/diary_controller.dart';
import 'package:moodiary_diary/src/presentation/controllers/diary_filter.dart';
import 'package:moodiary_diary/src/presentation/controllers/diary_selection.dart';
import 'package:moodiary_diary/src/presentation/home/diary_page_scroll.dart';
import 'package:moodiary_diary/src/presentation/home/diary_timeline_tile.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_card_parts.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_nav.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_tile_frame.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

class MobileDiaryTimelineView extends ConsumerStatefulWidget {
  final DiaryFilter filter;
  final MRefreshCallback? onRefresh;
  final bool refreshEnabled;
  final MRefreshLabels? refreshLabels;

  const MobileDiaryTimelineView({
    super.key,
    this.filter = const .all(),
    this.onRefresh,
    this.refreshEnabled = true,
    this.refreshLabels,
  });

  @override
  ConsumerState<MobileDiaryTimelineView> createState() =>
      _MobileDiaryTimelineViewState();
}

class _MobileDiaryTimelineViewState
    extends ConsumerState<MobileDiaryTimelineView>
    with DiaryPageScroll<MobileDiaryTimelineView> {
  List<DiarySummary>? _cachedDiaries;
  DiarySort? _cachedSort;
  late List<TimelineMonth> _cachedMonths;
  late List<TimelineEntry> _cachedFlat;

  @override
  Widget build(BuildContext context) {
    final filter = widget.filter;
    final provider = diaryControllerProvider(
      categoryId: filter.categoryId,
      uncategorized: filter.uncategorized,
      tagName: filter.tagName,
    );
    final diaryAsync = ref.watch(provider);

    return diaryAsync.buildLoading(
      data: (page) {
        final diaries = page.items;
        if (!diaryAsync.isLoading) commitQuery(filter, page.sort);
        final showFooter =
            !diaryAsync.isLoading &&
            (page.isLoadingMore || page.loadMoreError != null);
        Future<bool> loadMore() => ref.read(provider.notifier).loadMore();
        final Widget content;
        if (diaries.isEmpty && !page.hasMore) {
          content = SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: Text(context.l10n.diary.tabViewEmpty)),
          );
        } else {
          final monthCounts = ref
              .watch(
                timelineMonthCountsProvider(
                  categoryId: filter.categoryId,
                  uncategorized: filter.uncategorized,
                  tagName: filter.tagName,
                  sort: page.sort,
                ),
              )
              .value;
          if (!identical(diaries, _cachedDiaries) || page.sort != _cachedSort) {
            _cachedMonths = buildTimeline(diaries, page.sort);
            _cachedFlat = [for (final month in _cachedMonths) ...month.entries];
            _cachedDiaries = diaries;
            _cachedSort = page.sort;
          }
          final months = _cachedMonths;
          final flat = _cachedFlat;
          final selNotifier = ref.read(diarySelectionProvider.notifier);
          final headerHeight =
              (diaryScaledLineHeight(
                        context,
                        context.theme.typography.titleSmall.emphasized.text,
                      ) +
                      14)
                  .clamp(34.0, double.infinity);
          var offset = 0;

          final slivers = <Widget>[];
          for (final month in months) {
            final base = offset;
            offset += month.entries.length;
            final header = SliverPersistentHeader(
              pinned: true,
              delegate: _MonthHeaderDelegate(
                month: month.month,
                count: monthCounts?[month.month],
                height: headerHeight,
              ),
            );
            final list = SliverList.builder(
              itemCount: month.entries.length,
              itemBuilder: (context, index) {
                final flatIndex = base + index;
                final entry = flat[flatIndex];
                final diary = entry.diary;
                return Consumer(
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
                      onLongPress: selecting
                          ? null
                          : () => selNotifier.enter(diary.id),
                    );
                  },
                );
              },
            );
            slivers.add(SliverMainAxisGroup(slivers: [header, list]));
          }
          if (showFooter) {
            slivers.add(
              SliverToBoxAdapter(
                child: PaginationFooter(
                  onRetry: page.loadMoreError == null ? null : loadMore,
                ),
              ),
            );
          }
          slivers.add(
            SliverToBoxAdapter(
              child: SizedBox(
                height: 24 + MediaQuery.paddingOf(context).bottom,
              ),
            ),
          );

          content = SliverPadding(
            padding: const .symmetric(horizontal: 10),
            sliver: SliverMainAxisGroup(slivers: slivers),
          );
        }
        return Column(
          children: [
            if (filter.isAll) const SyncPendingBanner(),
            Expanded(
              child: MRefresh(
                paginationKey: (filter, page.sort),
                onRefresh: widget.onRefresh,
                refreshEnabled: widget.refreshEnabled,
                refreshLabels: widget.refreshLabels,
                onLoadMore: page.hasMore && !showFooter && !diaryAsync.isLoading
                    ? loadMore
                    : null,
                child: CustomScrollView(
                  controller: scrollController,
                  slivers: [content],
                ),
              ),
            ),
          ],
        );
      },
    );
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

// Read the theme in a child: a parent rebuild in the same frame can skip
// delegate.build and keep the old colors.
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
          // Two headers can meet on a fractional pixel; extend the fill 1px
          // down to cover the antialiased seam.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: -1,
            child: ColoredBox(color: colors.background),
          ),
          Container(
            height: height,
            alignment: .centerLeft,
            child: Row(
              children: [
                Text(
                  TimeFormat.monthTitle(month),
                  style: context.theme.typography.titleSmall.emphasized.text,
                ),
                if (count != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    context.l10n.diary.timelineMonthCount(count: count!),
                    style: context.theme.typography.labelSmall.textMuted
                        .copyWith(fontFeatures: const [.tabularFigures()]),
                  ),
                ],
                const SizedBox(width: 10),
                const Expanded(child: MDivider(space: 1)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
