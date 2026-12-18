part of '../desktop_organizer.dart';

class DesktopTagPage extends _OrganizerPage {
  const DesktopTagPage({super.key, required super.host, super.findRequest});
  @override
  ConsumerState<DesktopTagPage> createState() => _DesktopTagState();
}

enum _TagSort { usage, recent, name }

class _DesktopTagState extends _OrganizerState<DesktopTagPage> {
  bool unused = false;
  _TagSort sort = .usage;

  Future<void> create() async {
    final input = await MAlert.prompt(
      context,
      title: l10n.diary.tagNew,
      validator: (value) =>
          Tag.normalize(value) == null ? l10n.diary.tagNameEmpty : null,
    );
    final name = Tag.normalize(input ?? '');
    if (mounted && name != null) await save(null, name);
  }

  Future<void> save(TagUsage? source, String name) async {
    final repo = ref.read(tagRepositoryProvider);
    final failure = source == null
        ? l10n.diary.categoryCreateFailed
        : l10n.diary.categoryRenameFailed;
    try {
      final usage = await repo.getTagUsage();
      if (!mounted) return;
      final exists = usage.any((tag) => tag.name == name);
      if (source == null) {
        if (exists) {
          toast.info(message: l10n.diary.tagExists);
        } else {
          await repo.ensureTags([name]);
          if (mounted) {
            toast.success(message: l10n.diary.categoryCreated(name: name));
          }
        }
      } else {
        if (exists) {
          final count =
              usage
                  .where((tag) => tag.name == source.name)
                  .firstOrNull
                  ?.count ??
              0;
          final confirmed = await MAlert.confirm(
            context,
            title: l10n.diary.tagMergeTitle,
            icon: LucideIcons.merge,
            message: l10n.diary.tagMergeMessage(
              source: source.name,
              target: name,
              count: count,
            ),
            content: Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: .center,
              children: [
                MChip(label: '#${source.name} · $count'),
                const Icon(LucideIcons.arrowRight, size: 16),
                MChip(label: '#$name'),
                Text(
                  context.l10n.desktop.irreversible,
                  style: context.theme.typography.bodySmall.textMuted,
                ),
              ],
            ),
            confirmLabel: l10n.diary.placeMerge,
          );
          if (!mounted || !confirmed) return;
        }
        final changed = await repo.renameTag(source.name, name);
        if (!mounted) return;
        if (changed == 0) {
          toast.error(message: failure);
          return;
        }
        if (ref.read(homeDiaryFilterProvider).tagName == source.name) {
          ref.read(homeDiaryFilterProvider.notifier).select(.tag(name));
        }
        toast.success(message: l10n.diary.categoryRenamed(name: name));
      }
      if (mounted) {
        unused = false;
        select(name, clear: true);
      }
    } catch (e, s) {
      logger.e('Save tag failed', error: e, stackTrace: s);
      if (mounted) toast.error(message: failure);
    }
  }

  Future<void> remove(TagUsage tag) async {
    final count = await deletionCount(() async {
      final usage = await ref.read(tagRepositoryProvider).getTagUsage();
      return usage.firstWhere((entry) => entry.name == tag.name).count;
    });
    if (!mounted || count == null) return;
    final confirmed = await MAlert.confirm(
      context,
      title: l10n.diary.tagDeleteTitle,
      message: count == 0
          ? l10n.diary.tagDeleteUnused
          : l10n.diary.tagDeleteMessage(count: count, name: tag.name),
      confirmLabel: l10n.common.delete,
      isDestructive: true,
    );
    if (!mounted || !confirmed) return;
    try {
      final changed = await ref.read(tagRepositoryProvider).deleteTag(tag.name);
      if (!mounted) return;
      if (changed == 0) {
        toast.error(message: l10n.diary.recyclePurgeFailed);
        return;
      }
      if (ref.read(homeDiaryFilterProvider).tagName == tag.name) {
        ref.read(homeDiaryFilterProvider.notifier).reset();
      }
      toast.success(message: l10n.diary.categoryDeleted);
    } catch (e, s) {
      logger.e('Delete tag failed', error: e, stackTrace: s);
      if (mounted) toast.error(message: l10n.diary.recyclePurgeFailed);
    }
  }

  static const _rowHeight = 38.0;
  final _index = ScrollController();

  @override
  void dispose() {
    _index.dispose();
    super.dispose();
  }

  void rename(TagUsage tag, int index) {
    setState(() {
      selected = editing = tag.name;
      detail = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || editing != tag.name || !_index.hasClients) return;
      final position = _index.position;
      final top = index * _rowHeight;
      final bottom = top + _rowHeight;
      if (top < position.pixels ||
          bottom > position.pixels + position.viewportDimension) {
        _index.jumpTo(top.clamp(0.0, position.maxScrollExtent));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return ref
        .watch(tagCatalogProvider)
        .buildLoading(
          data: (catalog) {
            final all = catalog.usage;
            final unusedCount = all.where((tag) => tag.count == 0).length;
            final rows = all
                .where(
                  (tag) => (!unused || tag.count == 0) && matches(tag.name),
                )
                .toList();
            if (sort == .name) rows.sort((a, b) => a.name.compareTo(b.name));
            if (sort == .recent) {
              rows.sort(
                (a, b) => (b.lastUsed?.millisecondsSinceEpoch ?? -1).compareTo(
                  a.lastUsed?.millisecondsSinceEpoch ?? -1,
                ),
              );
            }
            final active =
                rows.where((tag) => tag.name == selected).firstOrNull ??
                rows.firstOrNull;
            final empty = all.isEmpty ? t.diary.tagEmpty : t.diary.tagNoMatch;
            final icon = Icon(
              LucideIcons.hash,
              size: 16,
              color: context.theme.colors.textMuted,
            );
            return panes(
              title: t.diary.tags,
              hint: t.diary.tagSearchHint,
              count: all.length,
              create: create,
              extra: Builder(
                builder: (anchor) => MIconButton(
                  tooltip: t.diary.sortTitle,
                  icon: const Icon(LucideIcons.arrowDownWideNarrow, size: 16),
                  onPressed: () async {
                    final next = await MMenu.show<_TagSort>(
                      anchor,
                      selected: sort,
                      entries: [
                        MMenuEntry(value: .usage, label: t.desktop.usageCount),
                        MMenuEntry(value: .recent, label: t.desktop.lastUsed),
                        MMenuEntry(value: .name, label: t.desktop.orderByName),
                      ],
                    );
                    if (mounted && next != null) setState(() => sort = next);
                  },
                ),
              ),
              filters: Wrap(
                spacing: 6,
                children: [
                  MChip(
                    label: '${t.diary.categoryAll}  ${all.length}',
                    selected: !unused,
                    onTap: () => setState(() => unused = false),
                  ),
                  MChip(
                    label: '${t.desktop.unusedTags}  $unusedCount',
                    selected: unused,
                    onTap: () => setState(() => unused = true),
                  ),
                ],
              ),
              list: indexList(
                controller: _index,
                itemExtent: _rowHeight,
                ids: [for (final tag in rows) tag.name],
                row: (i, _) {
                  final tag = rows[i];
                  final date = tag.lastUsed?.toLocal();
                  if (editing == tag.name) {
                    return inline(
                      tag.name,
                      (name) => save(tag, name),
                      merging: (value) => all.any(
                        (other) =>
                            other.name != tag.name &&
                            other.name == Tag.normalize(value),
                      ),
                    );
                  }
                  final tile = item(
                    name: tag.name,
                    icon: icon,
                    count: tag.count,
                    current: tag == active,
                    date: date == null
                        ? t.diary.categoryNoDiary
                        : '${date.month}/${date.day}',
                    choose: () => select(tag.name),
                    filter: .tag(tag.name),
                    rename: () => rename(tag, i),
                    remove: () => remove(tag),
                    deleteLabel: t.common.delete,
                    merge: all.length < 2
                        ? null
                        : MMenuEntry(
                            value: null,
                            label: t.desktop.mergeInto,
                            icon: LucideIcons.merge,
                            submenu: [
                              for (final target in all)
                                if (target.name != tag.name)
                                  MMenuEntry(
                                    value: null,
                                    label: target.name,
                                    onSelected: () => save(tag, target.name),
                                  ),
                            ],
                          ),
                  );
                  return DragTarget<TagUsage>(
                    onWillAcceptWithDetails: (data) =>
                        data.data.name != tag.name,
                    onAcceptWithDetails: (data) => save(data.data, tag.name),
                    builder: (context, incoming, _) => Draggable<TagUsage>(
                      data: tag,
                      maxSimultaneousDrags: 1,
                      feedback: MChip(label: '#${tag.name}', selected: true),
                      child: DecoratedBox(
                        decoration: MuiShape.decoration(
                          color: incoming.isEmpty
                              ? MColors.transparent
                              : context.theme.colors.accentSoft,
                          borderRadius: BorderRadius.circular(
                            MuiRadius.forHeight(38),
                          ),
                        ),
                        child: tile,
                      ),
                    ),
                  );
                },
              ),
              browser: active == null
                  ? MEmptyState(
                      icon: LucideIcons.hash,
                      title: empty,
                      action: all.isEmpty
                          ? MButton(label: t.diary.tagNew, onPressed: create)
                          : null,
                    )
                  : diaries(
                      filter: .tag(active.name),
                      icon: const Icon(LucideIcons.hash, size: 22),
                      title: active.name,
                      count: active.count,
                      subtitle: active.lastUsed == null
                          ? null
                          : t.desktop.recentDate(
                              date: TimeFormat.monthDay(
                                active.lastUsed!,
                                locale: Localizations.localeOf(context)
                                    .toLanguageTag(),
                              ),
                            ),
                      actions: [
                        MButton(
                          label: t.diary.rename,
                          variant: .tonal,
                          onPressed: () => rename(active, rows.indexOf(active)),
                        ),
                        MButton(
                          label: t.common.delete,
                          variant: .plain,
                          foregroundColor: context.theme.colors.danger.text,
                          onPressed: () => remove(active),
                        ),
                      ],
                    ),
            );
          },
        );
  }
}
