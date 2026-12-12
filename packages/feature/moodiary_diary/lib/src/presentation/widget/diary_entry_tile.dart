import 'package:fast_image/fast_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_card_parts.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

class DiaryEntryTile extends ConsumerWidget {
  final Diary diary;
  final bool showDate;

  const DiaryEntryTile({super.key, required this.diary, this.showDate = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.theme;
    final colors = theme.colors;
    final category = ref.watch(categoryByIdProvider(diary.categoryId));
    final cover = diary.imageName.firstOrNull;
    final heading = TiptapContent.extractLeadHeading(diary.content);
    final body = diaryPlainPreview(
      diary.contentText,
      heading: heading,
      maxLines: 2,
    );
    final hasText = heading.isNotEmpty || body.isNotEmpty;
    final attachments =
        diary.audioName.length + diary.videoName.length + diary.fileName.length;

    final outerRadius = theme.containerBorderRadius(.group);
    final pad = theme.density.mode == .pointer ? 4.0 : 8.0;
    final coverRadius = MuiRadius.inside(outerRadius, pad);

    return Padding(
      padding: const .only(bottom: 8),
      child: DecoratedBox(
        decoration: MuiShape.decoration(
          color: colors.fillSubtle,
          borderRadius: outerRadius,
        ),
        child: MInkWell(
          borderRadius: outerRadius,
          onTap: () => DiaryRoute(diaryId: diary.id).push(context),
          child: MuiRadiusScope(
            radius: outerRadius,
            child: Padding(
              padding: .all(pad),
              child: Row(
                crossAxisAlignment: .start,
                children: [
                  if (cover != null) ...[
                    MClip(
                      borderRadius: coverRadius,
                      child: Image(
                        image: FastImage(
                          AppFiles.getRealPath('image', cover),
                          tier: .s,
                          decodeWidth:
                              (44 * MediaQuery.devicePixelRatioOf(context))
                                  .round(),
                        ),
                        width: 44,
                        height: 44,
                        fit: .cover,
                        errorBuilder: (context, _, _) => SizedBox.square(
                          dimension: 44,
                          child: ColoredBox(color: colors.fill),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: .start,
                      mainAxisSize: .min,
                      children: [
                        if (hasText) ...[
                          DiaryPreviewText(
                            heading: heading,
                            body: body,
                            maxLines: 2,
                          ),
                          const SizedBox(height: 3),
                        ],
                        Row(
                          children: [
                            if (!hasText &&
                                cover == null &&
                                attachments > 0) ...[
                              Icon(
                                LucideIcons.paperclip,
                                size: 12,
                                color: colors.textMuted,
                              ),
                              Text(
                                '$attachments',
                                style: theme.typography.labelSmall.textMuted,
                              ),
                              const SizedBox(width: 6),
                            ],
                            if (category != null) ...[
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  shape: .circle,
                                  color: categoryColorOf(
                                    colorValue: category.color,
                                    id: category.id,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  category.categoryName,
                                  maxLines: 1,
                                  overflow: .ellipsis,
                                  style: theme.typography.labelSmall.textMuted,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Text(
                              showDate
                                  ? TimeFormat.compactDateTime(diary.time)
                                  : TimeFormat.clock(diary.time),
                              style: theme.typography.labelSmall.textMuted,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
