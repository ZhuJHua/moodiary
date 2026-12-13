import 'dart:math' as math;

import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_diary/src/application/diary_stamp.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_card_parts.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_tile_frame.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

const double _kCardPad = 10.0;
const double _kSingleThumbSize = 76.0;
const double _kPhotoOnlySingleMaxHeight = 176.0;
const double _kPhotoOnlyPairMaxHeight = 144.0;
const double _kPhotoOnlyMosaicMaxHeight = 156.0;
const double _kTextPairMaxHeight = 96.0;
const double _kTextGridMaxHeight = 88.0;

class DiaryFeedTile extends StatelessWidget {
  final DiarySummary diary;
  final DiarySort sort;
  final Place? place;
  final DiaryCardSyncState syncState;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selecting;
  final bool selected;

  const DiaryFeedTile({
    super.key,
    required this.diary,
    this.sort = .timeDesc,
    this.place,
    this.syncState = .none,
    this.onTap,
    this.onLongPress,
    this.selecting = false,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final media = diary.visualMedia;
    final hasMedia = media.isNotEmpty;
    final hasText = diary.heading.isNotEmpty || diary.contentPreview.isNotEmpty;
    final singleWithText = media.length == 1 && hasText;
    final pending = syncState == .syncing;

    final preview = hasText
        ? DiaryPreviewText(
            heading: diary.heading,
            body: diary.contentPreview,
            maxLines: hasMedia ? 4 : 6,
          )
        : null;
    final markOnMedia = hasMedia && (singleWithText || !hasText);

    final rows = <Widget>[
      if (singleWithText)
        Row(
          crossAxisAlignment: .start,
          spacing: 10,
          children: [
            Expanded(child: preview!),
            SizedBox.square(
              dimension: _kSingleThumbSize,
              child: DiaryMediaCell(
                media.first,
                width: _kSingleThumbSize,
                pending: pending,
                inset: _kCardPad,
              ),
            ),
          ],
        )
      else ...[
        ?preview,
        if (hasMedia)
          _FeedMedia(
            media: media,
            moreCount: diary.moreVisualCount,
            aspect: diary.aspect,
            pending: pending,
            photoOnly: !hasText,
            inset: _kCardPad,
          ),
      ],
      DiaryCardMeta(
        diary: diary,
        stamp: TimeFormat.compactDateTime(diaryStampOf(diary, sort)),
        place: place,
        syncState: syncState,
        showMood: true,
      ),
    ];
    if (selecting && !markOnMedia) {
      rows[0] = Padding(padding: const .only(right: 26), child: rows[0]);
    }

    return DiaryTileFrame(
      selecting: selecting,
      selected: selected,
      onTap: onTap,
      onLongPress: onLongPress,
      card: true,
      margin: const .symmetric(horizontal: 8),
      padding: const .all(_kCardPad),
      markInset: markOnMedia ? 14 : 10,
      markOnMedia: markOnMedia,
      child: Column(crossAxisAlignment: .start, spacing: 8, children: rows),
    );
  }
}

class _FeedMedia extends StatelessWidget {
  final List<DiaryVisualMedia> media;
  final int moreCount;
  final bool pending;
  final double? aspect;
  final bool photoOnly;
  final double inset;

  const _FeedMedia({
    required this.media,
    required this.moreCount,
    required this.aspect,
    required this.pending,
    required this.photoOnly,
    required this.inset,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      if (width <= 0) return const SizedBox.shrink();
      if (photoOnly) return _buildPhotoOnly(context, width);
      const gap = 4.0;
      final count = media.length;
      final colWidth = (width - gap * (count - 1)) / count;
      if (colWidth <= 0) return const SizedBox.shrink();
      final cellHeight = math.min(
        colWidth,
        count == 2 ? _kTextPairMaxHeight : _kTextGridMaxHeight,
      );
      return Row(
        spacing: gap,
        children: [
          for (final (index, item) in media.indexed)
            SizedBox(
              width: colWidth,
              height: cellHeight,
              child: DiaryMediaCell(
                item,
                width: colWidth,
                pending: pending,
                moreCount: index == 2 ? moreCount : 0,
                inset: inset,
              ),
            ),
        ],
      );
    },
  );

  Widget _buildPhotoOnly(BuildContext context, double width) {
    if (media.length == 1) {
      final ratio = (media.first.isVideo ? 1.6 : aspect ?? 1.6).clamp(1.5, 2.0);
      final height = math.min(width / ratio, _kPhotoOnlySingleMaxHeight);
      return SizedBox(
        width: width,
        height: height,
        child: DiaryMediaCell(
          media.first,
          width: width,
          pending: pending,
          inset: inset,
        ),
      );
    }
    if (media.length == 2) {
      const gap = 4.0;
      final colWidth = (width - gap) / 2;
      if (colWidth <= 0) return const SizedBox.shrink();
      final height = math.min(width * 0.42, _kPhotoOnlyPairMaxHeight);
      return SizedBox(
        width: width,
        height: height,
        child: Row(
          spacing: gap,
          crossAxisAlignment: .stretch,
          children: [
            for (final item in media)
              Expanded(
                child: DiaryMediaCell(
                  item,
                  width: colWidth,
                  pending: pending,
                  inset: inset,
                ),
              ),
          ],
        ),
      );
    }
    const gap = 3.0;
    final leftWidth = (width - gap) * 2 / 3;
    final rightWidth = (width - gap) / 3;
    if (rightWidth <= 0) return const SizedBox.shrink();
    final height = math.min(width * 0.48, _kPhotoOnlyMosaicMaxHeight);
    final mosaicRadius = MuiRadius.inside(
      MuiRadius.of(context) ?? context.theme.containerBorderRadius(.group),
      inset,
    );
    return MClip(
      borderRadius: mosaicRadius,
      child: SizedBox(
        width: width,
        height: height,
        child: Row(
          spacing: gap,
          crossAxisAlignment: .stretch,
          children: [
            Expanded(
              flex: 2,
              child: DiaryMediaCell(
                media.first,
                width: leftWidth,
                pending: pending,
                borderRadius: .zero,
              ),
            ),
            Expanded(
              child: Column(
                spacing: gap,
                crossAxisAlignment: .stretch,
                children: [
                  Expanded(
                    child: DiaryMediaCell(
                      media[1],
                      width: rightWidth,
                      pending: pending,
                      borderRadius: .zero,
                    ),
                  ),
                  Expanded(
                    child: DiaryMediaCell(
                      media[2],
                      width: rightWidth,
                      pending: pending,
                      moreCount: moreCount,
                      borderRadius: .zero,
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
}
