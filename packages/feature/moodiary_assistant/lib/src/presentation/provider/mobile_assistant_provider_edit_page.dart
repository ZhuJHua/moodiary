import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/src/application/llm_provider_preset_controller.dart';
import 'package:moodiary_assistant/src/application/provider_edit_controller.dart';
import 'package:moodiary_assistant/src/assistant_providers.dart';
import 'package:moodiary_assistant/src/presentation/model/mobile_model_picker.dart';
import 'package:moodiary_assistant/src/presentation/provider/catalog_error.dart';
import 'package:moodiary_assistant/src/presentation/provider/provider_protocol_selector.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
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

  Widget _buildModelSection(Translations l10n) {
    final scheme = context.theme.colors;
    final count = _editor.isPreset
        ? _editor.options.length
        : _editor.models.length;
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
            if (_editor.isPreset)
              MButton(
                variant: .plain,
                label: l10n.assistant.modelListUpdate,
                busy: _editor.refreshingCatalog,
                onPressed: _refreshCatalog,
                icon: const Icon(LucideIcons.rotateCw, size: 18),
              )
            else ...[
              MButton(
                variant: .plain,
                label: l10n.assistant.modelListAdd,
                onPressed: _addModelManually,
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
          ],
        ),
      ],
    );
  }

  Widget _buildCapabilities(Translations l10n) {
    return Column(
      crossAxisAlignment: .start,
      children: [
        const SizedBox(height: 18),
        MFormSection(l10n.assistant.modelProviderCapabilities, padding: .zero),
        Padding(
          padding: const .symmetric(vertical: 2),
          child: Text(
            l10n.assistant.modelProviderCapabilitiesHint,
            style: context.theme.typography.bodySmall.textMuted,
          ),
        ),
        MListTile.switchTile(
          leading: const Icon(LucideIcons.wrench),
          title: l10n.assistant.tool,
          value: _editor.toolCall,
          onChanged: (v) => setState(() => _editor.toolCall = v),
        ),
        MListTile.switchTile(
          leading: const Icon(LucideIcons.brain),
          title: l10n.assistant.modelProviderBadgeReasoning,
          value: _editor.reasoning,
          onChanged: (v) => setState(() => _editor.reasoning = v),
        ),
        MListTile.switchTile(
          leading: const Icon(LucideIcons.image),
          title: l10n.assistant.modelProviderBadgeVision,
          value: _editor.attachment,
          onChanged: (v) => setState(() => _editor.attachment = v),
        ),
      ],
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
                  _buildModelSection(l10n),
                  if (!_editor.isPreset) _buildCapabilities(l10n),
                  const SizedBox(height: 16),
                ],
              ),
            ),
    );
  }
}
