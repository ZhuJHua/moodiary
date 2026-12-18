part of 'memory_list_page.dart';

class DesktopMemoryListPage extends MemoryListPage {
  const DesktopMemoryListPage({super.key});
  @override
  ConsumerState<MemoryListPage> createState() => _DesktopMemoryListState();
}

String _memoryMeta(Translations t, MemoryEntry m) => [
  TimeFormat.fullDate(m.updatedAt),
  ?_MemoryTile._sourceLabel(t, m.source),
].join(' · ');

class _DesktopMemoryListState extends _MemoryListPageState {
  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final a = t.assistant;
    final theme = context.theme;
    final all = _all;
    final matches = _matched;
    return DesktopSettingsPage(
      title: a.memoryTitle,
      parents: [t.app.servicesAssistant],
      action: all == null || all.isEmpty
          ? null
          : MButton(
              label: a.memoryClearConfirm,
              variant: .danger,
              icon: const Icon(LucideIcons.trash2, size: 16),
              onPressed: _clearAll,
            ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const .fromLTRB(8, 0, 8, 12),
            child: Column(
              crossAxisAlignment: .stretch,
              spacing: 12,
              children: [
                Text(a.memoryLede, style: theme.typography.bodySmall.textMuted),
                if (all != null && all.isNotEmpty)
                  MField(
                    controller: _search,
                    hintText: t.desktop.searchMemory(count: all.length),
                    leading: const Icon(LucideIcons.search, size: 16),
                    onChanged: (v) => setState(() => _query = v),
                  ),
              ],
            ),
          ),
        ),
        if (all == null)
          const SliverToBoxAdapter(child: Center(child: MSpinner()))
        else if (all.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: MEmptyState(
              icon: LucideIcons.brain,
              title: a.memoryEmpty,
              description: a.memoryEmptyDes,
            ),
          )
        else if (matches.isEmpty)
          SliverToBoxAdapter(
            child: Center(
              child: Text(
                a.memoryNoMatch,
                style: theme.typography.bodyMedium.textMuted,
              ),
            ),
          )
        else
          SliverList.separated(
            itemCount: matches.length,
            separatorBuilder: (_, _) => const MListDivider(),
            itemBuilder: (context, i) {
              final m = matches[i];
              void edit() => _edit(m);
              void remove() => _forget(m);
              return MListGroup(
                children: [
                  CallbackShortcuts(
                    bindings: {
                      const SingleActivator(LogicalKeyboardKey.delete): remove,
                    },
                    child: MListTile(
                      title: m.text,
                      subtitle:
                          '${_memoryCategoryLabel(context, m.category)} · ${_memoryMeta(t, m)}',
                      onTap: edit,
                      replaceSecondaryOnHover: true,
                      secondaryTrailing: Icon(
                        LucideIcons.chevronRight,
                        size: 16,
                        color: theme.colors.textMuted,
                      ),
                      hoverActions: [
                        MIconButton(
                          tooltip: t.common.delete,
                          icon: Icon(
                            LucideIcons.trash2,
                            size: 16,
                            color: theme.colors.danger.text,
                          ),
                          onPressed: remove,
                        ),
                      ],
                      contextMenu: [
                        MMenuEntry(
                          value: 'edit',
                          label: a.memoryEdit,
                          icon: LucideIcons.squarePen,
                          onSelected: edit,
                        ),
                        MMenuEntry(
                          value: 'delete',
                          label: t.common.delete,
                          icon: LucideIcons.trash2,
                          isDestructive: true,
                          onSelected: remove,
                          shortcut: const SingleActivator(
                            LogicalKeyboardKey.delete,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
      ],
    );
  }
}
