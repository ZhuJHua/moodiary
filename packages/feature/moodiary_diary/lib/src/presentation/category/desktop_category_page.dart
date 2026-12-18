part of '../desktop_organizer.dart';

class DesktopCategoryPage extends _OrganizerPage {
  const DesktopCategoryPage({
    super.key,
    required super.host,
    super.findRequest,
  });
  @override
  ConsumerState<DesktopCategoryPage> createState() => _DesktopCategoryState();
}

class _DesktopCategoryState extends _OrganizerState<DesktopCategoryPage> {
  Future<void> edit([Category? c]) async {
    final draft = await showCategoryEditor(
      context,
      initialName: c?.categoryName ?? '',
      initialColor: c?.color,
    );
    if (mounted && draft != null) await save(c, draft.name, draft.color);
  }

  Future<void> save(Category? c, String name, int? color) async {
    if (c != null && c.categoryName == name && c.color == color) return;
    final value = c == null
        ? Category.create(categoryName: name, color: color, parentId: null)
        : Category(
            id: c.id,
            categoryName: name,
            color: color,
            parentId: c.parentId,
            lastModified: DateTime.timestamp(),
          );
    final ok = await ref
        .read(categoryControllerProvider.notifier)
        .upsertCategory(value);
    if (!mounted) return;
    if (!ok) {
      toast.error(
        message: c == null
            ? l10n.diary.categoryCreateFailed
            : l10n.diary.categoryRenameFailed,
      );
      return;
    }
    select(value.id, clear: true);
    toast.success(
      message: c == null
          ? l10n.diary.categoryCreated(name: name)
          : l10n.diary.categoryRenamed(name: name),
    );
  }

  Future<void> remove(Category c) async {
    final count = await deletionCount(() async {
      try {
        final counts = await ref.refresh(categoryDiaryCountsProvider.future);
        return counts.byCategory[c.id] ?? 0;
      } catch (_) {
        // The failed provider exposes retry in the page.
        return null;
      }
    });
    if (!mounted || count == null) return;
    final ok = await MAlert.confirm(
      context,
      title: l10n.diary.categoryDeleteTitle,
      message: l10n.diary.categoryDeleteMessage(
        name: c.categoryName,
        count: count,
      ),
      confirmLabel: l10n.common.delete,
      isDestructive: true,
    );
    if (!ok || !mounted) return;
    final deleted = await ref
        .read(categoryControllerProvider.notifier)
        .deleteCategory(c.id);
    if (!mounted) return;
    if (!deleted) {
      toast.error(message: l10n.common.loadFailed);
      return;
    }
    if (ref.read(homeDiaryFilterProvider).categoryId == c.id) {
      ref.read(homeDiaryFilterProvider.notifier).reset();
    }
    toast.success(message: l10n.diary.categoryDeleted);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final result = ref.watch(categoryDiaryCountsProvider);
    if (result.hasError) {
      return MEmptyState(
        title: t.common.loadFailed,
        action: MButton(
          label: t.common.retry,
          onPressed: () => ref.invalidate(categoryDiaryCountsProvider),
        ),
      );
    }
    final counts = result.value;
    if (counts == null) return const MSpinner.page();
    final other = t.desktop.uncategorized;
    int count(Category? c) => c == null
        ? counts.total - counts.byCategory.values.fold<int>(0, (a, b) => a + b)
        : counts.byCategory[c.id] ?? 0;
    Widget folder(Category? c, {double size = 18}) => Icon(
      c == null ? LucideIcons.folderOpen : LucideIcons.folder,
      size: size,
      color: c == null
          ? context.theme.colors.textMuted
          : categoryColorOf(colorValue: c.color, id: c.id),
    );
    DiaryFilter filter(Category? c) => c == null
        ? const DiaryFilter.uncategorized()
        : DiaryFilter.category(c.id);
    return ref
        .watch(orderedCategoriesProvider)
        .buildLoading(
          data: (all) {
            final rows = all.where((c) => matches(c.categoryName)).toList();
            final active = selected == ''
                ? null
                : rows.where((c) => c.id == selected).firstOrNull ??
                      rows.firstOrNull;
            return panes(
              title: t.common.category,
              hint: t.diary.categorySearchHint,
              count: all.length,
              create: edit,
              list: Column(
                crossAxisAlignment: .stretch,
                children: [
                  Expanded(
                    child: indexList(
                      ids: [for (final c in rows) c.id],
                      empty: all.isEmpty
                          ? t.diary.categoryEmpty
                          : t.diary.categoryNoMatch,
                      persist: (ids) {
                        MoodiaryKVs.categoryOrder
                            .getNotifierOr(const [])
                            .updateFromStorage(ids);
                        MoodiaryKVs.categoryOrder.set(ids);
                      },
                      row: (i, drag) {
                        final c = rows[i];
                        if (editing == c.id) {
                          return inline(
                            c.categoryName,
                            (name) => save(c, name, c.color),
                          );
                        }
                        return item(
                          name: c.categoryName,
                          icon: folder(c),
                          count: count(c),
                          drag: drag,
                          current: active == c,
                          choose: () => select(c.id),
                          filter: filter(c),
                          rename: () => setState(() {
                            selected = editing = c.id;
                          }),
                          edit: () => edit(c),
                          remove: () => remove(c),
                          deleteLabel: t.desktop.deleteCategory,
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 12, 8, 6),
                    child: Text(
                      t.desktop.otherGroup,
                      style: context.theme.typography.labelMedium.textMuted,
                    ),
                  ),
                  item(
                    name: other,
                    icon: folder(null),
                    count: count(null),
                    current: active == null,
                    choose: () => select(''),
                    filter: filter(null),
                  ),
                  if (all.length > 1 && search.text.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 12, 8, 2),
                      child: Text(
                        t.desktop.reorderCategories(
                          up: MKeys.label(
                            const SingleActivator(
                              LogicalKeyboardKey.arrowUp,
                              alt: true,
                            ),
                            platform: context.theme.platform,
                          ),
                          down: MKeys.label(
                            const SingleActivator(
                              LogicalKeyboardKey.arrowDown,
                              alt: true,
                            ),
                            platform: context.theme.platform,
                          ),
                        ),
                        style: context.theme.typography.bodySmall.textMuted,
                      ),
                    ),
                ],
              ),
              browser: diaries(
                filter: filter(active),
                icon: active == null
                    ? folder(null, size: 24)
                    : MIconButton(
                        icon: folder(active, size: 24),
                        tooltip: t.desktop.editColor,
                        onPressed: () => edit(active),
                      ),
                title: active?.categoryName ?? other,
                count: count(active),
                actions: [
                  if (active != null) ...[
                    MButton(
                      label: t.diary.edit,
                      variant: .tonal,
                      onPressed: () => edit(active),
                    ),
                    if (count(active) == 0)
                      MButton(
                        label: t.common.delete,
                        variant: .plain,
                        foregroundColor: context.theme.colors.danger.text,
                        onPressed: () => remove(active),
                      ),
                  ],
                ],
              ),
            );
          },
        );
  }
}
