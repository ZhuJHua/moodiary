part of 'assistant_provider_picker_page.dart';

class DesktopAssistantProviderPickerPage extends AssistantProviderPickerPage {
  const DesktopAssistantProviderPickerPage({super.key});
  @override
  ConsumerState<AssistantProviderPickerPage> createState() =>
      _DesktopProviderPickerState();
}

class _DesktopProviderPickerState extends _AssistantProviderPickerPageState {
  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final a = t.assistant;
    final type = context.theme.typography;
    final catalog = ref.watch(llmProviderPresetControllerProvider);
    final query = _query.trim().toLowerCase();
    final presets = catalog.value
        ?.where((p) => p.name.toLowerCase().contains(query))
        .toList();
    final at = ref.read(llmPresetRepositoryProvider).cachedAt;
    return DesktopSettingsPage(
      title: a.llmPickerTitle,
      parents: [t.app.servicesAssistant, a.modelProviderTitle],
      action: MButton(
        variant: .tonal,
        icon: const Icon(LucideIcons.rotateCw, size: 16),
        label: a.llmPickerRefresh,
        busy: _refreshing,
        onPressed: _refresh,
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const .fromLTRB(8, 0, 8, 12),
            child: MField(
              autofocus: true,
              hintText: a.llmPickerSearchHint,
              leading: const Icon(LucideIcons.search, size: 16),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
        ),
        MSliverSettingGroup(
          showLeadingIcons: true,
          children: [
            MListTile(
              title: t.common.custom,
              subtitle: a.llmPickerCustomDes,
              leading: const Icon(LucideIcons.slidersHorizontal, size: 16),
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: _openCustom,
            ),
          ],
        ),
        if (presets == null)
          SliverToBoxAdapter(
            child: catalog.hasError
                ? _InlineError(onRetry: _refresh)
                : const Center(child: MSpinner()),
          )
        else ...[
          SliverToBoxAdapter(
            child: MListGroup(
              children: [
                MListHeader(
                  title: t.desktop.presetCatalog,
                  trailing: Text(
                    [
                      a.llmPickerDataSource,
                      if (at > 0)
                        a.llmPickerUpdatedAt(
                          time: TimeFormat.listDateTime(
                            .fromMillisecondsSinceEpoch(at),
                          ),
                        ),
                    ].join(' · '),
                    style: type.bodySmall.textMuted,
                  ),
                ),
              ],
            ),
          ),
          if (presets.isEmpty)
            SliverToBoxAdapter(
              child: Center(
                child: Text(a.llmPickerEmpty, style: type.bodyMedium.textMuted),
              ),
            )
          else
            SliverList.separated(
              itemCount: presets.length,
              separatorBuilder: (_, _) =>
                  MListDivider(indent: MListTile.leadingTextInsetOf(context)),
              itemBuilder: (context, i) {
                final p = presets[i];
                return MListGroup(
                  children: [
                    SizedBox(
                      height: 48,
                      child: MListTile(
                        contentPadding: const .symmetric(horizontal: 8),
                        title: p.name,
                        leading: ProviderLogo(logoUrl: p.logoUrl, size: 18),
                        secondaryTrailing: Text(
                          a.llmPickerModelCount(count: p.models.length),
                          style: type.bodySmall.textMuted,
                        ),
                        trailing: const Icon(LucideIcons.chevronRight),
                        onTap: () => _openPreset(p),
                      ),
                    ),
                  ],
                );
              },
            ),
        ],
      ],
    );
  }
}
