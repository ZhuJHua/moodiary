part of 'diary_workspace.dart';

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
    final t = context.l10n;
    final theme = context.theme;
    final type = theme.typography;
    final count = ids.length;
    final rows = loaded ?? const <DiaryListRow>[];
    final names = {for (final c in categories) c.id: c.categoryName};
    final stats = [
      t.diary.wordCount(count: rows.fold<int>(0, (n, r) => n + r.words)),
      t.media.imageCount(count: rows.fold<int>(0, (n, r) => n + r.imageCount)),
      t.media.audioCount(count: rows.fold<int>(0, (n, r) => n + r.audioCount)),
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
                t.desktop.selectedEntries(count: count),
                style: type.titleLarge.emphasized.text,
              ),
              const SizedBox(height: 6),
              if (loaded == null)
                const MSpinner()
              else
                Text(
                  enabled || count == 0
                      ? stats.join(' · ')
                      : t.common.loadFailed,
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
                                    ? t.desktop.diaries
                                    : row.title,
                                style: type.bodyMedium.emphasized.text,
                                maxLines: 1,
                                overflow: .ellipsis,
                              ),
                            ),
                            Flexible(
                              child: Text(
                                '${formatDesktopMonthDay(context, row.time)} · ${names[row.categoryId] ?? t.editor.noCategory}',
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
                      label: t.desktop.moveBatch,
                      variant: .tonal,
                      icon: const Icon(LucideIcons.folderInput),
                      onPressed: enabled ? () => move(anchor) : null,
                    ),
                  ),
                  MButton(
                    label: t.desktop.batchTags,
                    variant: .tonal,
                    icon: const Icon(LucideIcons.tags),
                    onPressed: enabled ? tags : null,
                  ),
                  MButton(
                    label: t.desktop.exportBatch(count: count),
                    variant: .tonal,
                    icon: const Icon(LucideIcons.share),
                    onPressed: enabled ? export : null,
                  ),
                  DecoratedBox(
                    decoration: MuiShape.decoration(
                      borderRadius: BorderRadius.circular(
                        MuiRadius.forHeight(theme.density.controlMd),
                      ),
                      color: theme.colors.danger.subtle,
                    ),
                    child: MButton(
                      label: t.desktop.recycleDiary,
                      variant: .danger,
                      icon: const Icon(LucideIcons.trash2),
                      onPressed: enabled ? delete : null,
                    ),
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
