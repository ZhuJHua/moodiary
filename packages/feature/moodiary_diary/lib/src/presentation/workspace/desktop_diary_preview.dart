import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';

import '../widget/diary_match_text.dart';

/// A reader only, without a draft, save timer or open-diary registration.
class DesktopDiaryPreview extends ConsumerStatefulWidget {
  const DesktopDiaryPreview({
    super.key,
    required this.diary,
    required this.onOpenDiary,
    this.query = '',
    this.toolbar,
    this.footer,
  });
  final Diary diary;
  final ValueChanged<String> onOpenDiary;
  final String query;
  final Widget? toolbar, footer;
  @override
  ConsumerState<DesktopDiaryPreview> createState() => _PreviewState();
}

class _PreviewState extends ConsumerState<DesktopDiaryPreview> {
  final editor = MoodiaryEditorController();
  @override
  void initState() {
    super.initState();
    if (widget.query.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(editor.exec(.search, {'query': widget.query}));
      });
    }
  }

  @override
  void dispose() {
    editor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.diary, typo = context.theme.typography;
    final category = ref
        .watch(orderedCategoriesProvider)
        .value
        ?.where((c) => c.id == d.categoryId)
        .firstOrNull;
    final place = ref.watch(placeByIdProvider(d.placeId));
    final tags = resolveTagNames(
      d.tagIds,
      ref.watch(tagsByIdProvider).value ?? const {},
    );
    final info = [
      if (d.mood case final mood?) mood.label(context),
      if (d.weather case final weather?) weather.displayText,
      if (widget.toolbar != null && category != null) category.categoryName,
      if (place != null) place.name,
      if (tags.isNotEmpty) tags.map((tag) => '#${tag.name}').join('  '),
    ].join(' · ');
    void open(String id) {
      ref.read(homeDiaryFilterProvider.notifier).reset();
      widget.onOpenDiary(id);
    }

    final date = Text(
      formatEditorDateTime(context, d.time),
      style: typo.bodySmall.textMuted,
      maxLines: 1,
      overflow: .ellipsis,
    );
    return Column(
      children: [
        ?widget.toolbar,
        Expanded(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 752),
            child: Column(
              crossAxisAlignment: .stretch,
              children: [
                if (widget.toolbar == null)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      spacing: 6,
                      children: [
                        Expanded(
                          child: Row(
                            spacing: 6,
                            children: [
                              Flexible(flex: 3, child: date),
                              if (category != null) ...[
                                DesktopCategoryMark(category, size: 6),
                                Flexible(
                                  child: Text(
                                    category.categoryName,
                                    style: typo.bodySmall.textMuted,
                                    overflow: .ellipsis,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (widget.query.isNotEmpty)
                          ValueListenableBuilder(
                            valueListenable: editor.search,
                            builder: (_, state, _) => Row(
                              mainAxisSize: .min,
                              children: [
                                if (state != null)
                                  Text(
                                    context.l10n.editor.toolbar.matchCount(
                                      current: state.current,
                                      total: state.total,
                                    ),
                                    style: typo.bodySmall.textMuted,
                                  ),
                                MIconButton(
                                  diameter: 22,
                                  tooltip:
                                      context.l10n.editor.toolbar.previousMatch,
                                  icon: const Icon(
                                    LucideIcons.chevronUp,
                                    size: 13,
                                  ),
                                  onPressed: () => editor.exec(.searchPrev),
                                ),
                                MIconButton(
                                  diameter: 22,
                                  tooltip:
                                      context.l10n.editor.toolbar.nextMatch,
                                  icon: const Icon(
                                    LucideIcons.chevronDown,
                                    size: 13,
                                  ),
                                  onPressed: () => editor.exec(.searchNext),
                                ),
                              ],
                            ),
                          ),
                        MButton(
                          label: context.l10n.diary.openInDiaries,
                          variant: .tonal,
                          size: .sm,
                          onPressed: () => open(d.id),
                          icon: const Icon(LucideIcons.arrowUpRight),
                        ),
                      ],
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: date,
                  ),
                if (info.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    child: Row(
                      spacing: 6,
                      children: [
                        if (d.mood case final mood?)
                          MoodGlyph(mood: mood, size: 16),
                        Expanded(
                          child: DiaryMatchText(
                            info,
                            query: widget.query,
                            style: typo.bodySmall.textMuted,
                            maxLines: 2,
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: EditorBody(
                    type: .fromValue(d.type),
                    initialContent: d.content,
                    initialContentText: d.contentText,
                    editable: false,
                    editorController: editor,
                    showBottomToolbar: false,
                    compactHeader: true,
                    onChanged: (_, _) {},
                    onOpenDiaryLink: open,
                  ),
                ),
                if (widget.footer case final footer?)
                  Padding(padding: const EdgeInsets.all(16), child: footer),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
