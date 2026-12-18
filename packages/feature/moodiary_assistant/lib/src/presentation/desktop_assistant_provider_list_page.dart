part of 'assistant_provider_list_page.dart';

class DesktopAssistantProviderListPage extends AssistantProviderListPage {
  const DesktopAssistantProviderListPage({super.key});
  @override
  ConsumerState<AssistantProviderListPage> createState() =>
      _DesktopProviderListState();
}

class _DesktopProviderListState extends _AssistantProviderListPageState {
  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final theme = context.theme;
    final active =
        _providers.where((p) => p.id == _activeId).firstOrNull ??
        _providers.firstOrNull;
    return DesktopSettingsPage(
      title: t.assistant.modelProviderTitle,
      parents: [t.app.servicesAssistant],
      action: MButton(
        variant: .tonal,
        label: t.assistant.modelProviderAdd,
        icon: const Icon(LucideIcons.plus, size: 16),
        onPressed: () => const AssistantProviderPickerRoute().push(context),
      ),
      slivers: [
        if (!_loaded)
          const SliverToBoxAdapter(child: Center(child: MSpinner()))
        else if (_providers.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: MEmptyState(
              icon: LucideIcons.cloudOff,
              title: t.assistant.modelProviderEmptyTitle,
            ),
          )
        else ...[
          MSliverReorderableSettingGroup<LlmProvider>(
            title: t.common.configured,
            first: true,
            reorderable: _providers.length > 1,
            alwaysShowHandle: _providers.length > 1,
            dividerIndent: MListTile.leadingTextInsetOf(context),
            trailing: _providers.length > 1
                ? Text(
                    t.desktop.sortTools(
                      key: theme.platform == TargetPlatform.macOS
                          ? '⌥'
                          : 'Alt+',
                    ),
                    style: theme.typography.bodySmall.textMuted,
                  )
                : null,
            items: _providers,
            onReorder: _onReorder,
            itemBuilder: (context, p, handle) {
              final canSort = _providers.length > 1;
              final current = p == active;
              final endpoint = Uri.tryParse(p.baseUrl);
              final local =
                  endpoint != null &&
                  const {
                    'localhost',
                    '127.0.0.1',
                    '::1',
                  }.contains(endpoint.host);
              void edit() => AssistantProviderEditRoute(id: p.id).push(context);
              void remove() => _delete(p);
              void activate() => _setDefault(p);
              return CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.delete): remove,
                  if (!current)
                    const SingleActivator(LogicalKeyboardKey.keyD, alt: true):
                        activate,
                },
                child: MListTile(
                  leading: ProviderLogo(
                    logoUrl: ProviderLogo.urlOf(p.presetId),
                    size: 18,
                  ),
                  title: p.name,
                  subtitle: local
                      ? '${p.defaultModel} · ${endpoint.authority}'
                      : p.defaultModel,
                  onTap: edit,
                  contextMenu: [
                    MMenuEntry(
                      value: 'edit',
                      label: t.assistant.diaryEdit,
                      icon: LucideIcons.squarePen,
                      onSelected: edit,
                    ),
                    if (!current)
                      MMenuEntry(
                        value: 'default',
                        label: t.desktop.makeDefault,
                        icon: LucideIcons.check,
                        onSelected: activate,
                        shortcut: const SingleActivator(
                          LogicalKeyboardKey.keyD,
                          alt: true,
                        ),
                      ),
                    MMenuEntry(
                      value: 'delete',
                      label: t.common.delete,
                      icon: LucideIcons.trash2,
                      onSelected: remove,
                      isDestructive: true,
                      shortcut: const SingleActivator(
                        LogicalKeyboardKey.delete,
                      ),
                    ),
                  ],
                  hoverActions: [
                    if (!current)
                      MButton(
                        label: t.desktop.makeDefault,
                        variant: .plain,
                        size: .small,
                        onPressed: activate,
                      ),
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
                  trailing: canSort ? handle : null,
                  replaceSecondaryOnHover: true,
                  secondaryTrailing: Row(
                    mainAxisSize: .min,
                    spacing: 6,
                    children: [
                      if (current) ...[
                        const Icon(LucideIcons.check, size: 14),
                        Text(
                          t.assistant.modelProviderDefault,
                          style: theme.typography.bodySmall.text,
                        ),
                      ],
                      if (!_withKey.contains(p.id))
                        Text(
                          t.assistant.modelProviderNoKey,
                          style: theme.typography.bodySmall.dangerText,
                        ),
                      const Icon(LucideIcons.chevronRight, size: 16),
                    ],
                  ),
                ),
              );
            },
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const .all(8),
              child: Text(
                t.desktop.providerKeys,
                style: theme.typography.bodySmall.textMuted,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
