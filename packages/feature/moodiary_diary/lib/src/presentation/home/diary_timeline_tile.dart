import 'dart:math' as math;

import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_card_parts.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_tile_frame.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

const double _kDateWidth = 28.0;
const double _kAxisWidth = 16.0;
const double _kGap = 6.0;
const double _kAxisCenter = _kDateWidth + _kGap + _kAxisWidth / 2;

const double _kBreakPad = 10.0;
const double _kTopPad = 4.0;
const double _kBottomPad = 10.0;
// Lets the selection fill wrap the text with a small margin.
const double _kFramePadH = 6.0;
const double _kFramePadV = 5.0;
const double _kSingleMediaMaxHeight = 148.0;
const double _kGridCellMaxHeight = 84.0;

class DiaryTimelineTile extends StatelessWidget {
  final DiarySummary diary;

  final DateTime stamp;
  final bool dayStart;
  final bool breakBefore;

  final bool breakAfter;

  final bool hasAbove;

  final DiaryMood? moodBelow;
  final bool hasBelow;

  final Place? place;
  final DiaryCardSyncState syncState;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selecting;
  final bool selected;

  const DiaryTimelineTile({
    super.key,
    required this.diary,
    required this.stamp,
    required this.dayStart,
    required this.breakBefore,
    this.breakAfter = false,
    this.hasAbove = false,
    this.moodBelow,
    this.hasBelow = false,
    this.place,
    this.syncState = .none,
    this.onTap,
    this.onLongPress,
    this.selecting = false,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final topPad = _kTopPad + (breakBefore ? _kBreakPad : 0.0);
    final mood = diary.mood?.colorOf(context) ?? colors.divider;
    final typography = context.theme.typography;
    final media = diary.visualMedia;
    final hasText = diary.heading.isNotEmpty || diary.contentPreview.isNotEmpty;
    final firstLineStyle = diary.heading.isNotEmpty
        ? DiaryPreviewText.headingStyleOf(context)
        : hasText
        ? DiaryPreviewText.bodyStyleOf(context)
        : typography.labelSmall.textMuted;
    final mediaFirst = !hasText && media.isNotEmpty;
    final textRows = <Widget>[
      if (hasText)
        DiaryPreviewText(
          heading: diary.heading,
          body: diary.contentPreview,
          maxLines: 5,
        ),
      if (media.isNotEmpty)
        _TimelineMedia(
          media: media,
          moreCount: diary.moreVisualCount,
          aspect: diary.aspect,
          pending: syncState == .syncing,
        ),
      DiaryCardMeta(
        diary: diary,
        stamp: TimeFormat.clock(stamp),
        place: place,
        syncState: syncState,
      ),
    ];
    if (selecting) {
      final index = mediaFirst ? 1 : 0;
      textRows[index] = Padding(
        padding: const .only(right: 26),
        child: textRows[index],
      );
    }

    return CustomPaint(
      painter: _AxisPainter(
        color: mood,
        hollow: diary.mood == null,
        outline: colors.border,
        hasAbove: hasAbove,
        below: hasBelow || moodBelow != null
            ? moodBelow?.colorOf(context) ?? colors.divider
            : null,
        dashedAbove: breakBefore,
        dashedBelow: breakAfter,
        idle: colors.divider,
        dotDy:
            topPad +
            _kFramePadV +
            (mediaFirst
                ? 12
                : diaryScaledLineHeight(context, firstLineStyle) / 2),
        big: dayStart,
      ),
      child: Padding(
        padding: .only(top: topPad, bottom: _kBottomPad),
        child: Row(
          crossAxisAlignment: .start,
          children: [
            SizedBox(
              width: _kDateWidth,
              child: dayStart
                  ? Padding(
                      padding: const .only(top: _kFramePadV),
                      child: _DateColumn(stamp: stamp),
                    )
                  : null,
            ),
            const SizedBox(width: _kGap + _kAxisWidth + _kGap),
            Expanded(
              child: DiaryTileFrame(
                padding: const .fromLTRB(
                  _kFramePadH,
                  _kFramePadV,
                  _kFramePadH,
                  _kFramePadV,
                ),
                selecting: selecting,
                selected: selected,
                onTap: onTap,
                onLongPress: onLongPress,
                child: Column(
                  crossAxisAlignment: .start,
                  spacing: 6,
                  children: textRows,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateColumn extends StatelessWidget {
  final DateTime stamp;

  const _DateColumn({required this.stamp});

  @override
  Widget build(BuildContext context) {
    final typo = context.theme.typography;
    return Column(
      crossAxisAlignment: .end,
      children: [
        Text(
          '${stamp.day}',
          style: typo.titleMedium.emphasized.text.copyWith(
            height: 1.05,
            fontFeatures: const [.tabularFigures()],
          ),
        ),
        Text(
          TimeFormat.weekdayShort(stamp),
          maxLines: 1,
          overflow: .clip,
          style: typo.labelSmall.textMuted.copyWith(height: 1.1),
        ),
      ],
    );
  }
}

class _TimelineMedia extends StatelessWidget {
  final List<DiaryVisualMedia> media;
  final int moreCount;
  final bool pending;
  final double? aspect;

  const _TimelineMedia({
    required this.media,
    required this.moreCount,
    required this.aspect,
    required this.pending,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      if (width <= 0) return const SizedBox.shrink();
      if (media.length == 1) {
        final ratio = media.first.isVideo ? 1.8 : aspect ?? 1.8;
        final portrait = ratio < 1;
        if (portrait) {
          final cellRatio = ratio.clamp(0.8, 1.0);
          final cellWidth = math.min(width * 0.44, 120.0);
          return SizedBox(
            width: cellWidth,
            height: cellWidth / cellRatio,
            child: DiaryMediaCell(
              media.first,
              width: cellWidth,
              pending: pending,
              inset: _kFramePadH,
            ),
          );
        }
        final cellRatio = ratio.clamp(1.8, 2.2);
        return SizedBox(
          width: width,
          height: math.min(width / cellRatio, _kSingleMediaMaxHeight),
          child: DiaryMediaCell(
            media.first,
            width: width,
            pending: pending,
            inset: _kFramePadH,
          ),
        );
      }
      const gap = 4.0;
      final colWidth = (width - gap * 2) / 3;
      if (colWidth <= 0) return const SizedBox.shrink();
      final cellHeight = math.min(colWidth, _kGridCellMaxHeight);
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
                inset: _kFramePadH,
              ),
            ),
        ],
      );
    },
  );
}

class _AxisPainter extends CustomPainter {
  final Color color;
  final bool hollow;
  final Color outline;

  final bool hasAbove;
  final Color? below;
  final bool dashedAbove;
  final bool dashedBelow;
  final Color idle;
  final double dotDy;
  final bool big;

  const _AxisPainter({
    required this.color,
    required this.hollow,
    required this.outline,
    required this.hasAbove,
    required this.below,
    required this.dashedAbove,
    required this.dashedBelow,
    required this.idle,
    required this.dotDy,
    required this.big,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // A round cap would overhang the tile and cover the next sticky header.
    canvas.clipRect(Offset.zero & size);
    const x = _kAxisCenter;
    final radius = big ? 5.0 : 3.5;
    final clear = radius + 3.0;

    if (hasAbove) {
      final top = dotDy - clear;
      if (top > 0) {
        if (dashedAbove) {
          _dash(canvas, x, 0, top, idle);
        } else {
          _segment(canvas, x, 0, top, color, color);
        }
      }
    }
    if (below != null) {
      final bottom = dotDy + clear;
      if (size.height > bottom) {
        if (dashedBelow) {
          _dash(canvas, x, bottom, size.height, idle);
        } else {
          _segment(canvas, x, bottom, size.height, color, below!);
        }
      }
    }

    canvas.drawCircle(
      Offset(x, dotDy),
      radius,
      Paint()
        ..color = hollow ? outline : color
        ..style = hollow ? PaintingStyle.stroke : PaintingStyle.fill
        ..strokeWidth = 1.5,
    );
  }

  void _segment(
    Canvas canvas,
    double x,
    double y0,
    double y1,
    Color a,
    Color b,
  ) {
    final paint = Paint()
      ..strokeWidth = 2
      ..strokeCap = .round
      ..shader = LinearGradient(
        begin: .topCenter,
        end: .bottomCenter,
        colors: [a, b],
      ).createShader(.fromLTRB(x - 1, y0, x + 1, y1));
    canvas.drawLine(Offset(x, y0), Offset(x, y1), paint);
  }

  void _dash(Canvas canvas, double x, double y0, double y1, Color color) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = .round;
    const dash = 3.0, gap = 4.0;
    for (var y = y0; y < y1; y += dash + gap) {
      canvas.drawLine(Offset(x, y), Offset(x, (y + dash).clamp(y0, y1)), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _AxisPainter old) =>
      old.color != color ||
      old.hollow != hollow ||
      old.outline != outline ||
      old.hasAbove != hasAbove ||
      old.below != below ||
      old.dashedAbove != dashedAbove ||
      old.dashedBelow != dashedBelow ||
      old.idle != idle ||
      old.dotDy != dotDy ||
      old.big != big;
}
