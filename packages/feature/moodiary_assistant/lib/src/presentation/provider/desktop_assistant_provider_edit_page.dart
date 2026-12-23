import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/src/application/llm_provider_preset_controller.dart';
import 'package:moodiary_assistant/src/application/provider_edit_controller.dart';
import 'package:moodiary_assistant/src/assistant_providers.dart';
import 'package:moodiary_assistant/src/presentation/model/desktop_model_picker.dart';
import 'package:moodiary_assistant/src/presentation/provider/catalog_error.dart';
import 'package:moodiary_assistant/src/presentation/provider/provider_protocol_selector.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:mui/mui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widget/desktop_assistant_form.dart';

class DesktopAssistantProviderEditPage extends ConsumerStatefulWidget {
  final String? id, presetId;
  const DesktopAssistantProviderEditPage({super.key, this.id, this.presetId});
  factory DesktopAssistantProviderEditPage.fromRoute(GoRouterState state) =>
      DesktopAssistantProviderEditPage(
        id: state.params['id'] as String?,
        presetId: state.params['preset_id'] as String?,
      );
  @override
  ConsumerState<DesktopAssistantProviderEditPage> createState() =>
      _DesktopProviderEditState();
}

class _DesktopProviderEditState
    extends ConsumerState<DesktopAssistantProviderEditPage> {
  final _name = TextEditingController();
  final _baseUrl = TextEditingController();
  final _apiKey = TextEditingController();

  late final _editor = ProviderEditController(
    ref.read(llmProviderRepositoryProvider),
    ref.read(llmPresetRepositoryProvider),
    id: widget.id,
    initialPreset: widget.presetId,
  )..addListener(_changed);
  void _changed() => setState(() {});
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _editor.dispose();
    _name.dispose();
    _baseUrl.dispose();
    _apiKey.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final initial = await _editor.load();
    if (!mounted) return;
    if (initial == null) {
      Navigator.of(context).pop();
      return;
    }
    _name.text = initial.name;
    _baseUrl.text = initial.baseUrl;
    setState(() {});
  }

  Future<void> _pickDefaultModel() async {
    final l10n = context.l10n;
    final options = _editor.options;
    if (options.isEmpty) {
      toast.info(message: l10n.assistant.modelListEmpty);
      return;
    }
    final choice = await showDesktopModelPicker(
      context,
      providerName: _name.text.trim(),
      options: options,
      modelId: _editor.defaultModel,
    );
    if (choice != null && mounted) {
      setState(() => _editor.defaultModel = choice);
    }
  }

  Future<void> _refreshCatalog() async {
    if (_editor.refreshingCatalog) return;
    final l10n = context.l10n;
    try {
      final count = await _editor.refreshCatalog();
      if (!mounted || count == null) return;
      ref.invalidate(llmProviderPresetControllerProvider);
      toast.success(message: l10n.assistant.modelListFetched(count: count));
    } catch (e) {
      if (mounted) toast.error(message: assistantNetworkErrorText(e, l10n));
    }
  }

  Future<void> _fetchModels() async {
    if (_editor.fetchingModels) return;
    final l10n = context.l10n;

    try {
      final count = await _editor.fetchModels(
        ref.read(modelCatalogRepositoryProvider),
        apiKey: _apiKey.text,
        baseUrl: _baseUrl.text,
      );
      if (!mounted) return;
      if (count == null) {
        toast.info(message: l10n.assistant.modelListNeedKey);
        return;
      }
      toast.success(message: l10n.assistant.modelListFetched(count: count));
    } catch (e) {
      if (mounted) {
        toast.error(
          message:
              '${assistantNetworkErrorText(e, l10n)} · '
              '${l10n.assistant.modelListManualHint}',
        );
      }
    }
  }

  Future<void> _addModelManually() async {
    final l10n = context.l10n;
    final id = await MAlert.prompt(
      context,
      title: l10n.assistant.modelListAdd,
      hintText: l10n.assistant.modelProviderModel,
    );
    if (mounted && id != null) _editor.addModel(id);
  }

  Future<void> _save() async {
    final l10n = context.l10n;

    if (_editor.saving) return;
    final result = await _editor.save(
      name: _name.text,
      baseUrl: _baseUrl.text,
      apiKey: _apiKey.text,
    );
    if (!mounted) return;
    switch (result) {
      case .missingName:
        return;
      case .missingModel:
        toast.info(message: l10n.assistant.modelProviderNeedModel);
      case .removed:
        Navigator.of(context).pop();
      case .saved:
        toast.success(message: l10n.assistant.modelProviderSaved);
        Navigator.of(context).pop(true);
    }
  }

  Future<void> _openDocUrl() async {
    final uri = Uri.tryParse(_editor.docUrl ?? '');
    if (uri != null) await launchUrl(uri, mode: .externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final a = t.assistant;
    final theme = context.theme;
    final muted = theme.typography.bodySmall.textMuted;
    final count = _editor.options.length;
    return DesktopAssistantForm(
      save: _editor.loaded ? _save : null,
      busy: _editor.saving,
      child: (footer) => DesktopSettingsPage(
        title: _name.text.isEmpty ? a.modelProviderEditNew : _name.text,
        parents: [
          t.app.servicesAssistant,
          a.modelProviderTitle,
          if (_editor.isNew) a.llmPickerTitle,
        ],
        footer: footer,
        slivers: [
          if (!_editor.loaded)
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
                                _editor.validateName &&
                                    _name.text.trim().isEmpty
                                ? a.modelProviderNeedName
                                : null,
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        if (!_editor.isPreset)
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
                    if (!_editor.isPreset)
                      ProviderProtocolSelector(editor: _editor),
                    MField(
                      controller: _apiKey,
                      label: a.modelProviderApiKey,
                      obscureText: true,
                      showClear: false,
                      hintText: _editor.keyConfigured
                          ? a.modelProviderApiKeyHintSet
                          : a.modelProviderApiKeyHintUnset,
                    ),
                    if (_editor.docUrl != null)
                      Align(
                        alignment: .centerLeft,
                        child: MButton(
                          label: a.modelProviderGetApiKey,
                          variant: .link,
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
                                spacing: 16,
                                alignment: WrapAlignment.end,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    a.modelListCount(count: count),
                                    style: muted,
                                  ),
                                  if (_editor.isPreset)
                                    MButton(
                                      variant: .link,
                                      size: .small,
                                      label: a.modelListUpdate,
                                      busy: _editor.refreshingCatalog,
                                      onPressed: _refreshCatalog,
                                    )
                                  else ...[
                                    MButton(
                                      variant: .link,
                                      size: .small,
                                      label: a.modelListAdd,
                                      onPressed: _addModelManually,
                                    ),
                                    MButton(
                                      variant: .link,
                                      size: .small,
                                      label: a.modelListFetch,
                                      busy: _editor.fetchingModels,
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
                                    _editor.defaultModel.isEmpty
                                        ? a.modelProviderNeedModel
                                        : _editor.defaultModel,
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
                    if (!_editor.isPreset)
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
                  ],
                ),
              ),
            ),
          if (_editor.loaded && !_editor.isPreset)
            MSliverSettingGroup(
              children: [
                MListTile.switchTile(
                  title: a.tool,
                  value: _editor.toolCall,
                  onChanged: (v) => setState(() => _editor.toolCall = v),
                ),
                MListTile.switchTile(
                  title: a.modelProviderBadgeReasoning,
                  value: _editor.reasoning,
                  onChanged: (v) => setState(() => _editor.reasoning = v),
                ),
                MListTile.switchTile(
                  title: a.modelProviderBadgeVision,
                  value: _editor.attachment,
                  onChanged: (v) => setState(() => _editor.attachment = v),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
