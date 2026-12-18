part of 'assistant_provider_edit_page.dart';

class DesktopAssistantProviderEditPage extends AssistantProviderEditPage {
  const DesktopAssistantProviderEditPage({super.key, super.id, super.presetId});
  factory DesktopAssistantProviderEditPage.fromRoute(GoRouterState state) =>
      DesktopAssistantProviderEditPage(
        id: state.params['id'] as String?,
        presetId: state.params['preset_id'] as String?,
      );
  @override
  ConsumerState<AssistantProviderEditPage> createState() =>
      _DesktopProviderEditState();
}

class _DesktopProviderEditState extends _AssistantProviderEditPageState {
  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final a = t.assistant;
    final theme = context.theme;
    final muted = theme.typography.bodySmall.textMuted;
    final count = ModelResolver(ref.read(llmPresetRepositoryProvider))
        .optionsFor(_draft)
        .length;
    return DesktopAssistantForm(
      save: _loaded ? _save : null,
      busy: _saving,
      child: (footer) => DesktopSettingsPage(
        title: _name.text.isEmpty ? a.modelProviderEditNew : _name.text,
        parents: [
          t.app.servicesAssistant,
          a.modelProviderTitle,
          if (_isNew) a.llmPickerTitle,
        ],
        footer: footer,
        slivers: [
          if (!_loaded)
            const SliverToBoxAdapter(child: Center(child: MSpinner()))
          else
            SliverToBoxAdapter(
              child: Padding(
                padding: const .symmetric(horizontal: 8),
                child: Column(
                  crossAxisAlignment: .stretch,
                  spacing: 14,
                  children: [
                    Row(
                      crossAxisAlignment: .start,
                      spacing: 12,
                      children: [
                        Expanded(
                          child: MField(
                            controller: _name,
                            label: t.common.name,
                            hintText: a.modelProviderNameHint,
                            showClear: false,
                            errorText:
                                _validateName && _name.text.trim().isEmpty
                                ? a.modelProviderNeedName
                                : null,
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        if (!_isPreset)
                          Expanded(
                            child: MField(
                              controller: _baseUrl,
                              label: a.modelProviderBaseUrl,
                              hintText: a.modelProviderBaseUrlHint,
                              keyboardType: .url,
                              showClear: false,
                            ),
                          ),
                      ],
                    ),
                    if (!_isPreset) _buildProtocolSelector(t),
                    MField(
                      controller: _apiKey,
                      label: a.modelProviderApiKey,
                      obscureText: true,
                      showClear: false,
                      hintText: _keyConfigured
                          ? a.modelProviderApiKeyHintSet
                          : a.modelProviderApiKeyHintUnset,
                    ),
                    if (_docUrl != null)
                      Align(
                        alignment: .centerLeft,
                        child: MButton(
                          label: a.modelProviderGetApiKey,
                          variant: .plain,
                          icon: const Icon(LucideIcons.externalLink, size: 16),
                          onPressed: _openDocUrl,
                        ),
                      ),
                    Column(
                      crossAxisAlignment: .stretch,
                      spacing: 4,
                      children: [
                        Row(
                          spacing: 6,
                          children: [
                            Text(a.modelProviderDefaultModel, style: muted),
                            Expanded(
                              child: Wrap(
                                spacing: 6,
                                alignment: WrapAlignment.end,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    a.modelListCount(count: count),
                                    style: muted,
                                  ),
                                  if (_isPreset)
                                    MButton(
                                      variant: .plain,
                                      size: .small,
                                      label: a.modelListUpdate,
                                      busy: _refreshingCatalog,
                                      onPressed: _refreshCatalog,
                                    )
                                  else ...[
                                    MButton(
                                      variant: .plain,
                                      size: .small,
                                      label: a.modelListAdd,
                                      onPressed: _addModelManually,
                                    ),
                                    MButton(
                                      variant: .plain,
                                      size: .small,
                                      label: a.modelListFetch,
                                      busy: _fetchingModels,
                                      onPressed: _fetchModels,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        MInkWell(
                          onTap: _pickDefaultModel,
                          backgroundColor: theme.colors.fill,
                          borderRadius: .circular(MuiRadius.forHeight(36)),
                          child: Padding(
                            padding: const .symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _defaultModel.isEmpty
                                        ? a.modelProviderNeedModel
                                        : _defaultModel,
                                    maxLines: 1,
                                    overflow: .ellipsis,
                                    style: theme.typography.bodyMedium.text,
                                  ),
                                ),
                                Icon(
                                  LucideIcons.chevronsUpDown,
                                  size: 14,
                                  color: theme.colors.textMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (!_isPreset)
                      Column(
                        children: [
                          Row(
                            spacing: 8,
                            children: [
                              Text(a.modelProviderCapabilities, style: muted),
                              Expanded(
                                child: Text(
                                  a.modelProviderCapabilitiesHint,
                                  textAlign: .end,
                                  style: muted,
                                ),
                              ),
                            ],
                          ),
                          MListGroup(
                            children: [
                              MListTile.switchTile(
                                title: a.tool,
                                value: _toolCall,
                                onChanged: (v) => setState(() => _toolCall = v),
                              ),
                              MListTile.switchTile(
                                title: a.modelProviderBadgeReasoning,
                                value: _reasoning,
                                onChanged: (v) =>
                                    setState(() => _reasoning = v),
                              ),
                              MListTile.switchTile(
                                title: a.modelProviderBadgeVision,
                                value: _attachment,
                                onChanged: (v) =>
                                    setState(() => _attachment = v),
                              ),
                            ],
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
