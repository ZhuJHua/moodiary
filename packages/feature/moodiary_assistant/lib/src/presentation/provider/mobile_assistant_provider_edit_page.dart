import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/src/application/llm_provider_preset_controller.dart';
import 'package:moodiary_assistant/src/application/provider_edit_controller.dart';
import 'package:moodiary_assistant/src/assistant_providers.dart';
import 'package:moodiary_assistant/src/presentation/model/mobile_model_picker.dart';
import 'package:moodiary_assistant/src/presentation/provider/catalog_error.dart';
import 'package:moodiary_assistant/src/presentation/provider/custom_model_edit_sheet.dart';
import 'package:moodiary_assistant/src/presentation/provider/provider_protocol_selector.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:mui/mui.dart';
import 'package:url_launcher/url_launcher.dart';

class MobileAssistantProviderEditPage extends ConsumerStatefulWidget {
  final String? id;
  final String? presetId;

  const MobileAssistantProviderEditPage({super.key, this.id, this.presetId});

  factory MobileAssistantProviderEditPage.fromRoute(GoRouterState state) =>
      MobileAssistantProviderEditPage(
        id: state.params['id'] as String?,
        presetId: state.params['preset_id'] as String?,
      );

  @override
  ConsumerState<MobileAssistantProviderEditPage> createState() =>
      _MobileAssistantProviderEditPageState();
}

class _MobileAssistantProviderEditPageState
    extends ConsumerState<MobileAssistantProviderEditPage> {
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
    final choice = await showMobileModelPicker(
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

  Widget _buildPresetModelSection(Translations l10n) {
    final scheme = context.theme.colors;
    final count = _editor.options.length;
    return Column(
      crossAxisAlignment: .start,
      children: [
        MFormSection(
          l10n.assistant.modelProviderDefaultModel,
          padding: const .only(bottom: 6),
        ),
        MSurface(
          padding: const .symmetric(horizontal: 12, vertical: 14),
          onTap: _pickDefaultModel,
          child: Row(
            children: [
              Icon(LucideIcons.cpu, size: 20, color: scheme.textMuted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _editor.defaultModel.isEmpty
                      ? l10n.assistant.modelProviderNeedModel
                      : _editor.defaultModel,
                  maxLines: 1,
                  overflow: .ellipsis,
                  style: _editor.defaultModel.isEmpty
                      ? context.theme.typography.bodyMedium.textMuted
                      : context.theme.typography.bodyMedium.text,
                ),
              ),
              Icon(LucideIcons.chevronRight, size: 18, color: scheme.textMuted),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.assistant.modelListCount(count: count),
                style: context.theme.typography.bodySmall.textMuted,
              ),
            ),
            MButton(
              variant: .plain,
              label: l10n.assistant.modelListUpdate,
              busy: _editor.refreshingCatalog,
              onPressed: _refreshCatalog,
              icon: const Icon(LucideIcons.rotateCw, size: 18),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCustomModelsSection(Translations l10n) {
    final scheme = context.theme.colors;
    final count = _editor.customModels.length;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: MFormSection(
                l10n.assistant.modelListCount(count: count),
                padding: .zero,
              ),
            ),
            Wrap(
              spacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                MButton(
                  variant: .plain,
                  label: l10n.assistant.customModelAdd,
                  onPressed: _addCustomModel,
                  icon: const Icon(LucideIcons.plus, size: 18),
                ),
                MButton(
                  variant: .plain,
                  label: l10n.assistant.modelListFetch,
                  busy: _editor.fetchingModels,
                  onPressed: _fetchModels,
                  icon: const Icon(LucideIcons.rotateCw, size: 18),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_editor.customModels.isEmpty)
          MSurface(
            padding: const .symmetric(horizontal: 12, vertical: 14),
            child: Text(
              l10n.assistant.modelListEmpty,
              style: context.theme.typography.bodyMedium.textMuted,
            ),
          )
        else
          MListGroup(
            children: [
              for (final m in _editor.customModels)
                _buildCustomModelTile(l10n, scheme, m),
            ],
          ),
      ],
    );
  }

  Widget _buildCustomModelTile(
    Translations l10n,
    MuiColors scheme,
    CustomLlmModel model,
  ) {
    final isDefault = model.id == _editor.defaultModel;
    final menuEntries = [
      if (!isDefault)
        MMenuEntry<String>(
          value: 'default',
          label: l10n.assistant.makeDefault,
          icon: LucideIcons.check,
          onSelected: () => _editor.setDefaultModel(model.id),
        ),
      MMenuEntry<String>(
        value: 'edit',
        label: l10n.assistant.diaryEdit,
        icon: LucideIcons.squarePen,
        onSelected: () => _editCustomModel(model),
      ),
      MMenuEntry<String>(
        value: 'delete',
        label: l10n.common.delete,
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
          if (isDefault)
            MTag(label: l10n.assistant.modelProviderDefault, tone: .selected),
        ],
      ),
      subtitle: customModelSubtitle(l10n, model),
      onTap: () => _editCustomModel(model),
      contextMenu: menuEntries,
      trailing: MMenuButton<String>(
        tooltip: l10n.common.more,
        entries: menuEntries,
        onSelected: (_) {},
        child: Padding(
          padding: const .all(8),
          child: Icon(
            LucideIcons.ellipsisVertical,
            size: 18,
            color: scheme.textMuted,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return MScaffold(
      appBar: MAppBar(
        title: Text(
          _editor.isNew
              ? l10n.assistant.modelProviderEditNew
              : l10n.assistant.modelProviderEditEdit,
        ),
        actions: [
          Padding(
            padding: const .only(right: 8),
            child: _editor.saving
                ? const Center(
                    child: Padding(
                      padding: .symmetric(horizontal: 12),
                      child: MSpinner(),
                    ),
                  )
                : MButton(
                    variant: .plain,
                    label: l10n.common.save,
                    onPressed: _editor.loaded ? _save : null,
                  ),
          ),
        ],
      ),
      body: !_editor.loaded
          ? const MSpinner.page()
          : GestureDetector(
              behavior: .translucent,
              onTap: () => FocusScope.of(context).unfocus(),
              child: ListView(
                padding: const .all(16),
                children: [
                  MField(
                    controller: _name,
                    label: l10n.common.name,
                    hintText: l10n.assistant.modelProviderNameHint,
                    leading: const Icon(LucideIcons.idCard, size: 20),
                    textInputAction: .next,
                    showClear: false,
                    errorText: _editor.validateName && _name.text.trim().isEmpty
                        ? l10n.assistant.modelProviderNeedName
                        : null,
                    onChanged: _editor.validateName
                        ? (_) => setState(() {})
                        : null,
                  ),
                  if (!_editor.isPreset) ...[
                    const SizedBox(height: 18),
                    ProviderProtocolSelector(editor: _editor),
                    const SizedBox(height: 18),
                    MField(
                      controller: _baseUrl,
                      label: l10n.assistant.modelProviderBaseUrl,
                      hintText: l10n.assistant.modelProviderBaseUrlHint,
                      leading: const Icon(LucideIcons.link, size: 20),
                      keyboardType: .url,
                      showClear: false,
                    ),
                  ],
                  const SizedBox(height: 18),
                  MField(
                    controller: _apiKey,
                    label: l10n.assistant.modelProviderApiKey,
                    hintText: _editor.keyConfigured
                        ? l10n.assistant.modelProviderApiKeyHintSet
                        : l10n.assistant.modelProviderApiKeyHintUnset,
                    leading: const Icon(LucideIcons.key, size: 20),
                    obscureText: true,
                    showClear: false,
                  ),
                  if (_editor.docUrl != null)
                    Align(
                      alignment: .centerLeft,
                      child: MButton(
                        variant: .link,
                        label: l10n.assistant.modelProviderGetApiKey,
                        onPressed: _openDocUrl,
                        icon: const Icon(LucideIcons.externalLink, size: 18),
                      ),
                    ),
                  const SizedBox(height: 18),
                  if (_editor.isPreset)
                    _buildPresetModelSection(l10n)
                  else
                    _buildCustomModelsSection(l10n),
                  const SizedBox(height: 16),
                ],
              ),
            ),
    );
  }
}
