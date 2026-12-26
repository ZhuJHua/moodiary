import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/src/application/llm_provider_preset_controller.dart';
import 'package:moodiary_assistant/src/application/provider_edit_controller.dart';
import 'package:moodiary_assistant/src/assistant_providers.dart';
import 'package:moodiary_assistant/src/presentation/model/desktop_model_picker.dart';
import 'package:moodiary_assistant/src/presentation/provider/catalog_error.dart';
import 'package:moodiary_assistant/src/presentation/provider/custom_model_edit_sheet.dart';
import 'package:moodiary_assistant/src/presentation/provider/provider_protocol_selector.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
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
      _editor.setDefaultModel(choice);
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

  Future<void> _addCustomModel() async {
    final created = await showCustomModelEditSheet(
      context,
      lookupPreset: _editor.lookupCatalogModel,
    );
    if (mounted && created != null) {
      _editor.saveCustomModel(created);
    }
  }

  Future<void> _editCustomModel(CustomLlmModel model) async {
    final edited = await showCustomModelEditSheet(context, initial: model);
    if (mounted && edited != null) {
      _editor.saveCustomModel(edited, previousId: model.id);
    }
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

  Widget _buildCustomModelTile(BuildContext context, CustomLlmModel model) {
    final t = context.l10n;
    final a = t.assistant;
    final theme = context.theme;
    final isDefault = model.id == _editor.defaultModel;
    final menuEntries = [
      if (!isDefault)
        MMenuEntry<String>(
          value: 'default',
          label: a.makeDefault,
          icon: LucideIcons.check,
          onSelected: () => _editor.setDefaultModel(model.id),
        ),
      MMenuEntry<String>(
        value: 'edit',
        label: a.diaryEdit,
        icon: LucideIcons.squarePen,
        onSelected: () => _editCustomModel(model),
      ),
      MMenuEntry<String>(
        value: 'delete',
        label: t.common.delete,
        icon: LucideIcons.trash2,
        isDestructive: true,
        onSelected: () => _editor.removeCustomModel(model.id),
      ),
    ];
    return MListTile(
      titleWidget: Row(
        spacing: 8,
        children: [
          Flexible(
            child: Text(model.displayName, maxLines: 1, overflow: .ellipsis),
          ),
          if (isDefault) MTag(label: a.modelProviderDefault, tone: .selected),
        ],
      ),
      subtitle: customModelSubtitle(t, model),
      onTap: () => _editCustomModel(model),
      contextMenu: menuEntries,
      hoverActions: [
        if (!isDefault)
          MIconButton(
            tooltip: a.makeDefault,
            icon: const Icon(LucideIcons.check, size: 16),
            onPressed: () => _editor.setDefaultModel(model.id),
          ),
        MIconButton(
          tooltip: t.common.delete,
          icon: Icon(
            LucideIcons.trash2,
            size: 16,
            color: theme.colors.danger.text,
          ),
          onPressed: () => _editor.removeCustomModel(model.id),
        ),
      ],
      trailing: MMenuButton<String>(
        tooltip: t.common.more,
        entries: menuEntries,
        onSelected: (_) {},
        child: Padding(
          padding: const .all(4),
          child: Icon(
            LucideIcons.ellipsisVertical,
            size: 16,
            color: theme.colors.textMuted,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final a = t.assistant;
    final theme = context.theme;
    final muted = theme.typography.bodySmall.textMuted;
    final count = _editor.isPreset
        ? _editor.options.length
        : _editor.customModels.length;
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
                      helperText: a.providerKeysHint,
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
                    if (_editor.isPreset)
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
                                    MButton(
                                      variant: .link,
                                      size: .small,
                                      label: a.modelListUpdate,
                                      busy: _editor.refreshingCatalog,
                                      onPressed: _refreshCatalog,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          MInkWell(
                            onTap: _pickDefaultModel,
                            backgroundColor: theme.colors.fill,
                            hoverColor: theme.colors.fillHover,
                            pressedColor: theme.colors.fillPressed,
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
                      )
                    else
                      Column(
                        crossAxisAlignment: .stretch,
                        spacing: 8,
                        children: [
                          Row(
                            spacing: 6,
                            children: [
                              Text(
                                a.modelListCount(count: count),
                                style: muted,
                              ),
                              Expanded(
                                child: Wrap(
                                  spacing: 16,
                                  alignment: WrapAlignment.end,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    MButton(
                                      variant: .link,
                                      size: .small,
                                      icon: const Icon(
                                        LucideIcons.plus,
                                        size: 14,
                                      ),
                                      label: a.customModelAdd,
                                      onPressed: _addCustomModel,
                                    ),
                                    MButton(
                                      variant: .link,
                                      size: .small,
                                      label: a.modelListFetch,
                                      busy: _editor.fetchingModels,
                                      onPressed: _fetchModels,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (_editor.customModels.isEmpty)
                            Padding(
                              padding: const .symmetric(vertical: 12),
                              child: Text(a.modelListEmpty, style: muted),
                            )
                          else
                            MListGroup(
                              children: [
                                for (final m in _editor.customModels)
                                  _buildCustomModelTile(context, m),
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
