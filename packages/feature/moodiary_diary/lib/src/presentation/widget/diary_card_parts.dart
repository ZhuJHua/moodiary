import 'package:fast_image/fast_image.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_tile_frame.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_models/moodiary_models.dart';

class DiaryMediaCell extends StatelessWidget {
  final DiaryVisualMedia media;
  final double width;
  final bool pending;
  final int moreCount;
  final BorderRadius? borderRadius;
  final double inset;

  const DiaryMediaCell(
    this.media, {
    super.key,
    required this.width,
    required this.pending,
    this.moreCount = 0,
    this.borderRadius,
    this.inset = 0,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final isVideo = media.isVideo;
    final path = AppFiles.getRealPath(
      isVideo ? 'thumbnail' : 'image',
      media.name,
    );
    final decodeWidth = (width * dpr).round();
    final radius =
        borderRadius ??
        MuiRadius.inside(
          MuiRadius.of(context) ?? context.theme.containerBorderRadius(.group),
          inset,
        );
    final content = Stack(
      fit: .expand,
      children: [
        ColoredBox(color: colors.fill),
        Image(
          key: ValueKey('$path#$pending'),
          image: FastImage(
            path,
            tier: isVideo ? null : FastImageTier.fit(decodeWidth),
            decodeWidth: isVideo ? decodeWidth : null,
          ),
          fit: .cover,
          gaplessPlayback: true,
          errorBuilder: (context, _, _) => pending
              ? const SizedBox.shrink()
              : Icon(LucideIcons.imageOff, color: colors.textMuted),
        ),
        if (isVideo)
          Positioned(
            left: 6,
            bottom: 6,
            // No backing plate; a shadow keeps it legible on light covers.
            child: Icon(
              LucideIcons.video,
              size: 16,
              color: context.theme.colors.onMedia,
              shadows: [
                Shadow(
                  color: colors.scrim.withValues(alpha: 0.5),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
        if (moreCount > 0)
          ColoredBox(
            color: colors.scrim.withValues(alpha: 0.44),
            child: Center(
              child: Text(
                '+$moreCount',
                style: context.theme.typography.labelLarge.emphasized.onMedia,
              ),
            ),
          ),
      ],
    );
    if (radius == BorderRadius.zero) return content;
    return MClip(borderRadius: radius, child: content);
  }
}

class DiaryCardMeta extends StatelessWidget {
  final DiarySummary diary;
  final String stamp;
  final Place? place;
  final DiaryCardSyncState syncState;
  final bool showMood;

  const DiaryCardMeta({
    super.key,
    required this.diary,
    required this.stamp,
    required this.place,
    required this.syncState,
    this.showMood = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = context.theme.colors.textMuted;
    final style = context.theme.typography.labelSmall.textMuted;
    final icon = diary.weatherIcon;
    // The weather text can be any language and length, so it is left out.
    final temp = diary.weatherTemp?.trim() ?? '';
    final placeName = place?.name.trim() ?? '';
    const separator = ' · ';

    Widget text(String value) =>
        Text(value, style: style, maxLines: 1, overflow: .ellipsis);

    Widget attachment(IconData icon, int count) => Row(
      mainAxisSize: .min,
      children: [
        const SizedBox(width: 5),
        Icon(icon, size: 12, color: color),
        if (count > 1) text('$count'),
      ],
    );

    return Row(
      children: [
        if (showMood) ...[
          MoodGlyph(mood: diary.mood, size: 16),
          const SizedBox(width: 6),
        ],
        // One truncated run drops place, then weather, then time.
        Expanded(
          child: icon == null
              ? text(placeName.isEmpty ? stamp : '$stamp$separator$placeName')
              : Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: stamp),
                      const TextSpan(text: separator),
                      WidgetSpan(
                        alignment: .middle,
                        child: Padding(
                          padding: const .only(right: 2),
                          child: Icon(
                            qweatherIcon(icon) ?? LucideIcons.cloud,
                            size: 12,
                            color: color,
                          ),
                        ),
                      ),
                      if (temp.isNotEmpty) TextSpan(text: '$temp°'),
                      if (placeName.isNotEmpty)
                        TextSpan(text: '$separator$placeName'),
                    ],
                  ),
                  style: style,
                  maxLines: 1,
                  overflow: .ellipsis,
                ),
        ),
        if (diary.audioCount > 0) attachment(LucideIcons.mic, diary.audioCount),
        if (diary.fileCount > 0)
          attachment(LucideIcons.paperclip, diary.fileCount),
        if (syncState != .none) ...[
          const SizedBox(width: 5),
          DiarySyncBadge(state: syncState),
        ],
      ],
    );
  }
}

double diaryScaledLineHeight(BuildContext context, TextStyle style) =>
    MediaQuery.textScalerOf(context).scale(style.fontSize!) *
    (style.height ?? 1);

class DiaryPreviewText extends StatelessWidget {
  final String heading;
  final String body;
  final int maxLines;

  const DiaryPreviewText({
    super.key,
    required this.heading,
    required this.body,
    required this.maxLines,
  }) : assert(maxLines > 0);

  static TextStyle headingStyleOf(BuildContext context) =>
      context.theme.typography.titleSmall.emphasized.text;

  static TextStyle bodyStyleOf(BuildContext context, {bool dimmed = false}) =>
      dimmed
      ? context.theme.typography.bodyMedium.textMuted
      : context.theme.typography.bodyMedium.text;

  @override
  Widget build(BuildContext context) {
    final hasHeading = heading.isNotEmpty;
    final hasBody = body.isNotEmpty;
    if (!hasHeading && !hasBody) return const SizedBox.shrink();
    if (!hasHeading) {
      return Text(
        body,
        maxLines: maxLines,
        overflow: .ellipsis,
        style: bodyStyleOf(context),
      );
    }
    if (!hasBody || maxLines == 1) {
      return Text(
        heading,
        maxLines: maxLines.clamp(1, 2),
        overflow: .ellipsis,
        style: headingStyleOf(context),
      );
    }
    return Column(
      crossAxisAlignment: .start,
      mainAxisSize: .min,
      spacing: 2,
      children: [
        Text(
          heading,
          maxLines: 1,
          overflow: .ellipsis,
          style: headingStyleOf(context),
        ),
        Text(
          body,
          maxLines: maxLines - 1,
          overflow: .ellipsis,
          style: bodyStyleOf(context, dimmed: true),
        ),
      ],
    );
  }
}
