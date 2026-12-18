part of 'assistant_setting_page.dart';

class DesktopAssistantSettingPage extends ConsumerStatefulWidget {
  const DesktopAssistantSettingPage({super.key});
  @override
  ConsumerState<DesktopAssistantSettingPage> createState() =>
      _DesktopAssistantSettingState();
}

class _DesktopAssistantSettingState
    extends ConsumerState<DesktopAssistantSettingPage> {
  late final _repo = ref.read(llmProviderRepositoryProvider);
  late final StreamSubscription<void> _events;
  late Future<List<LlmProvider>> _providers;
  late Future<int> _count;

  @override
  void initState() {
    super.initState();
    _providers = _repo.getAllProviders();
    _events = _repo.providerEvents.listen((_) {
      setState(() {
        _providers = _repo.getAllProviders();
      });
    });
    _count = ref.read(memoryRepositoryProvider).count();
  }

  @override
  void dispose() {
    _events.cancel();
    super.dispose();
  }

  Future<void> _manageMemories() async {
    await const AssistantMemoriesRoute().push(context);
    if (!mounted) return;
    setState(() {
      _count = ref.read(memoryRepositoryProvider).count();
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final a = t.assistant;
    final enabled = ref.watch(kvValueProvider(MoodiaryKVs.assistantEnabled));
    return DesktopSettingsPage(
      title: t.app.servicesAssistant,
      slivers: [
        SliverToBoxAdapter(
          child: MListGroup(
            children: [
              MListHeader(first: true, title: t.desktop.general),
              MListTile.switchTile(
                title: a.enableAssistant,
                value: enabled,
                subtitle: enabled ? null : a.entryPointsHidden,
                onChanged: MoodiaryKVs.assistantEnabled.set,
              ),
              ExcludeFocus(
                excluding: !enabled,
                child: IgnorePointer(
                  ignoring: !enabled,
                  child: Opacity(
                    opacity: enabled ? 1 : context.theme.states.disabledOpacity,
                    child: _settings(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _settings(BuildContext context) {
    final t = context.l10n;
    final a = t.assistant;
    final type = context.theme.typography;
    final memory = ref.watch(
      kvValueProvider(MoodiaryKVs.assistantMemoryEnabled),
    );
    final notes = ref
        .watch(kvValueProvider(MoodiaryKVs.assistantUserNotes))
        .trim();
    final activeId = ref.watch(
      kvValueProvider(MoodiaryKVs.assistantActiveProviderId),
    );
    final mode = AssistantPermissionMode.fromId(
      ref.watch(kvValueProvider(MoodiaryKVs.assistantPermissionMode)),
    );
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        FutureBuilder(
          future: _providers,
          builder: (context, result) {
            final list = result.data;
            final active =
                list?.where((p) => p.id == activeId).firstOrNull ??
                list?.firstOrNull;
            return MListTile(
              title: a.modelProviderTitle,
              subtitle: result.hasError
                  ? t.common.loadFailed
                  : list == null
                  ? a.providerEntryLoading
                  : active == null
                  ? a.providerEntryEmpty
                  : '${active.name} · ${active.defaultModel}',
              secondaryTrailing: list == null
                  ? null
                  : Text(
                      t.desktop.providerCount(count: list.length),
                      style: type.bodyMedium.textMuted,
                    ),
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: () => const AssistantProvidersRoute().push(context),
            );
          },
        ),
        MListHeader(title: a.personalSectionTitle),
        MListGroup(
          children: [
            MListTile(
              title: a.notesTitle,
              subtitleWidget: Text(
                notes.isEmpty ? a.notesEmpty : notes.split('\n').first,
                maxLines: 1,
                overflow: .ellipsis,
                style: type.bodySmall.textMuted,
              ),
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: () => const AssistantNotesRoute().push(context),
            ),
            MListTile.switchTile(
              title: a.memoryTitle,
              subtitle: a.memoryTileSubtitle,
              value: memory,
              onChanged: MoodiaryKVs.assistantMemoryEnabled.set,
              secondaryTrailing: memory
                  ? FutureBuilder(
                      future: _count,
                      builder: (context, result) => MButton(
                        variant: .neutral,
                        label: result.hasData
                            ? t.desktop.manageMemory(count: result.data!)
                            : a.memoryTitle,
                        onPressed: _manageMemories,
                      ),
                    )
                  : null,
            ),
          ],
        ),
        MListHeader(title: a.tool),
        MListGroup(
          children: [
            MListTile.select<AssistantPermissionMode>(
              title: a.permissionTitle,
              value: mode,
              options: [
                for (final m in AssistantPermissionMode.values)
                  MSelectOption(
                    value: m,
                    label: permissionModeLabel(t, m),
                    subtitle: permissionModeDescription(t, m),
                  ),
              ],
              onChanged: (m) => MoodiaryKVs.assistantPermissionMode.set(m.id),
            ),
            MListTile(
              title: t.desktop.builtInTools,
              secondaryTrailing: Text(
                t.desktop.availableTools(count: AssistantTool.values.length),
                style: type.bodyMedium.textMuted,
              ),
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: () => const AssistantToolsRoute().push(context),
            ),
          ],
        ),
        Padding(
          padding: const .all(8),
          child: Text(a.toolSectionNote, style: type.bodySmall.textMuted),
        ),
      ],
    );
  }
}

class DesktopAssistantToolsPage extends StatelessWidget {
  const DesktopAssistantToolsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final groups = <String, List<AssistantTool>>{};
    for (final tool in AssistantTool.values) {
      final section = switch (tool) {
        .listCategories ||
        .createCategory ||
        .updateCategory ||
        .deleteCategory => t.common.category,
        .recallMemory ||
        .rememberFact ||
        .forgetFact => t.assistant.memoryTitle,
        .searchDiaries ||
        .getDiary ||
        .getStats ||
        .getDiaryLinks ||
        .listTags ||
        .createDiary ||
        .updateDiary ||
        .deleteDiary => t.desktop.diaries,
      };
      (groups[section] ??= []).add(tool);
    }
    return DesktopSettingsPage(
      title: t.desktop.builtInTools,
      parents: [t.app.servicesAssistant],
      slivers: [
        for (final group in groups.entries)
          MSliverSettingGroup(
            first: group.key == groups.keys.first,
            title: group.key,
            showLeadingIcons: true,
            dividerIndent: MListTile.leadingTextInsetOf(context),
            children: [for (final tool in group.value) _tool(context, tool)],
          ),
      ],
    );
  }

  Widget _tool(BuildContext context, AssistantTool tool) {
    final display = assistantToolDisplay(context, tool);
    return MListTile(
      leading: Icon(display.icon, size: 16),
      title: display.title,
      subtitle: display.description,
    );
  }
}
