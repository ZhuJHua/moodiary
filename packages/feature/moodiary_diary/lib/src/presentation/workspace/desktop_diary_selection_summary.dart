part of 'desktop_diary_workspace.dart';

typedef DiaryBatchResult = ({Set<String> applied, Set<String> remaining});
DiaryBatchResult _batchResult(Set<String> requested, List<String> applied) {
  final done = applied.toSet();
  return (applied: done, remaining: requested.difference(done));
}

class _SelectionSummary extends StatelessWidget {
  const _SelectionSummary({
    super.key,
    required this.ids,
    required this.categories,
    required this.loaded,
    required this.enabled,
    required this.move,
    required this.tags,
    required this.export,
    required this.delete,
  });

  final Set<String> ids;
  final List<Category> categories;
  final List<DiaryListRow>? loaded;
  final bool enabled;
  final ValueChanged<BuildContext> move;
  final VoidCallback tags, export;
  final VoidCallback? delete;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final type = theme.typography;
    final count = ids.length;
    final rows = loaded ?? const <DiaryListRow>[];
    final names = {for (final c in categories) c.id: c.categoryName};
    int sum(int Function(DiaryListRow) of) =>
        rows.fold(0, (n, row) => n + of(row));
    final words = sum((r) => r.words);
    final images = sum((r) => r.imageCount);
    final audio = sum((r) => r.audioCount);
    final stats = [
      context.l10n.diary.wordCount(count: words),
      if (images > 0) context.l10n.media.imageCount(count: images),
      if (audio > 0) context.l10n.media.audioCount(count: audio),
    ];
    return Center(
      child: SingleChildScrollView(
        primary: false,
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 48),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisSize: .min,
            children: [
              Icon(
                LucideIcons.listChecks,
                size: 32,
                color: theme.colors.textMuted,
              ),
              const SizedBox(height: 12),
              Text(
                context.l10n.diary.selectedEntries(count: count),
                style: type.titleLarge.emphasized.text,
              ),
              const SizedBox(height: 6),
              if (loaded == null)
                const MSpinner()
              else
                Text(
                  enabled || count == 0
                      ? stats.join(' · ')
                      : context.l10n.common.loadFailed,
                  style: type.bodySmall.textMuted.tabular,
                ),
              if (enabled) ...[
                const SizedBox(height: 20),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 440,
                    maxHeight: 240,
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    primary: false,
                    itemCount: count,
                    padding: EdgeInsets.zero,
                    separatorBuilder: (_, _) => const MListDivider(),
                    itemBuilder: (context, i) {
                      final row = rows[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                        child: Row(
                          spacing: 10,
                          children: [
                            Icon(
                              LucideIcons.fileText,
                              size: 16,
                              color: theme.colors.textMuted,
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                row.title.isEmpty
                                    ? context.l10n.diary.diaries
                                    : row.title,
                                style: type.bodyMedium.emphasized.text,
                                maxLines: 1,
                                overflow: .ellipsis,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                textAlign: .end,
                                '${formatDesktopMonthDay(context, row.time)} · ${names[row.categoryId] ?? context.l10n.editor.noCategory}',
                                maxLines: 1,
                                overflow: .ellipsis,
                                style: type.bodySmall.textMuted.tabular,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Wrap(
                alignment: .center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Builder(
                    builder: (anchor) => MButton(
                      label: context.l10n.diary.moveBatch,
                      variant: .neutral,
                      icon: const Icon(LucideIcons.folderInput),
                      onPressed: enabled ? () => move(anchor) : null,
                    ),
                  ),
                  MButton(
                    label: context.l10n.diary.batchTags,
                    variant: .neutral,
                    icon: const Icon(LucideIcons.tags),
                    onPressed: enabled ? tags : null,
                  ),
                  MButton(
                    label: context.l10n.diary.exportBatch(count: count),
                    variant: .neutral,
                    icon: const Icon(LucideIcons.share),
                    onPressed: enabled ? export : null,
                  ),
                  MButton(
                    label: context.l10n.diary.recycleDiary,
                    variant: .dangerSubtle,
                    icon: const Icon(LucideIcons.trash2),
                    onPressed: enabled ? delete : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
