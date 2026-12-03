library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/presentation/controllers/diary_selection.dart';
import 'package:moodiary_diary/src/presentation/controllers/home_diary_controller.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_nav.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_page_scroll.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_tile_frame.dart';
import 'package:moodiary_diary/src/presentation/widget/feed_tile.dart';
import 'package:moodiary_models/moodiary_models.dart';

class DiaryFeedView extends DiaryPageView {
  const DiaryFeedView({
    super.key,
    super.filter,
    super.controller,
    super.onRefresh,
    super.refreshEnabled,
    super.refreshLabels,
  });
  @override
  ViewModeType get mode => .feed;
  @override
  ConsumerState<DiaryFeedView> createState() => _DiaryFeedViewState();
}

class _DiaryFeedViewState extends DiaryPageScroll<DiaryFeedView> {
  @override
  List<Widget> buildSlivers(HomeDiaryListState page) {
    final diaries = page.items;
    final center = centerIndex;
    final selNotifier = ref.read(diarySelectionProvider.notifier);
    Widget row(int index) {
      final diary = diaries[index];
      return Padding(
        key: itemKey(diary.id),
        padding: EdgeInsets.only(
          top: index == 0 && !page.hasMoreBefore ? 6 : 0,
          bottom: index + 1 < diaries.length ? 6 : 0,
        ),
        child: probe(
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
              return DiaryFeedTile(
                key: ValueKey(diary.id),
                diary: diary,
                sort: page.sort,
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
          ),
        ),
      );
    }

    return [
      SliverList.builder(
        itemCount: center,
        findChildIndexCallback: childIndex(0, center, reverse: true),
        itemBuilder: (_, index) => row(center - 1 - index),
      ),
      SliverList.builder(
        key: centerKey,
        itemCount: diaries.length - center,
        findChildIndexCallback: childIndex(center, diaries.length),
        itemBuilder: (_, index) => row(center + index),
      ),
    ];
  }
}
