import 'package:flutter/foundation.dart';
import 'package:moodiary_assistant/src/data/llm_preset_repository.dart';
import 'package:moodiary_assistant/src/data/llm_provider_repository.dart';
import 'package:moodiary_assistant/src/data/model_catalog_repository.dart';
import 'package:moodiary_assistant/src/data/model_resolver.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

enum ProviderSaveResult { missingName, missingModel, removed, saved }

class ProviderEditController extends ChangeNotifier {
  ProviderEditController(
    this._repo,
    this._presets, {
    this.id,
    this.initialPreset,
  });
  final LlmProviderRepository _repo;
  final LlmPresetRepository _presets;
  final String? id, initialPreset;
  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  AssistantProviderType type = .openaiCompletions;
  String presetId = '';
  String defaultModel = '';

  List<String> models = const [];

  String? docUrl;
  bool keyConfigured = false;
  bool validateName = false;
  bool loaded = false;
  bool saving = false;
  bool fetchingModels = false;
  bool refreshingCatalog = false;

  bool toolCall = false;
  bool reasoning = false;
  bool attachment = false;

  bool get isNew => id == null;

  bool get isPreset => presetId.isNotEmpty;

  Future<({String name, String baseUrl})?> load() async {
    final id = this.id;
    if (id != null) {
      final provider = await _repo.getProvider(id);
      if (provider == null) {
        return null;
      }
      final key = await _repo.getKey(id);
      final preset = provider.isPreset
          ? await _findPreset(provider.presetId)
          : null;
      if (_disposed) return null;
      type = provider.protocol;
      presetId = provider.presetId;
      defaultModel = provider.defaultModel;
      models = provider.models;
      docUrl = preset?.docUrl;
      keyConfigured = key != null && key.isNotEmpty;
      toolCall = provider.toolCall;
      reasoning = provider.reasoning;
      attachment = provider.attachment;
      loaded = true;
      return (name: provider.name, baseUrl: provider.baseUrl);
    }
    final preset = initialPreset == null
        ? null
        : await _findPreset(initialPreset!);
    if (_disposed) return null;
    if (preset != null) {
      presetId = preset.id;
      docUrl = preset.docUrl;
      defaultModel = preset.models.isEmpty ? '' : preset.models.first.id;
    }
    loaded = true;
    return (name: preset?.name ?? '', baseUrl: '');
  }

  Future<LlmProviderPreset?> _findPreset(String id) async {
    try {
      for (final p in await _presets.load()) {
        if (p.id == id) return p;
      }
    } catch (_) {}
    return null;
  }

  LlmProvider get _draft => LlmProvider(
    id: id ?? '',
    name: '',
    type: type.id,
    baseUrl: '',
    defaultModel: defaultModel,
    createdAt: .timestamp(),
    sortOrder: 0,
    presetId: presetId,
    models: models,
    toolCall: toolCall,
    reasoning: reasoning,
    attachment: attachment,
  );

  List<ModelOption> get options => ModelResolver(_presets).optionsFor(_draft);
  void changeProtocol(AssistantProviderType protocol) {
    if (type == protocol) return;
    type = protocol;
    models = const [];
    notifyListeners();
  }

  void addModel(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    models = {...models, trimmed}.toList()..sort();
    if (defaultModel.isEmpty) defaultModel = trimmed;

    notifyListeners();
  }

  Future<int?> refreshCatalog() async {
    if (refreshingCatalog) return null;
    refreshingCatalog = true;
    notifyListeners();
    try {
      final catalog = await _presets.refresh();
      if (_disposed) return null;
      final preset = catalog.where((p) => p.id == presetId).firstOrNull;
      docUrl = preset?.docUrl ?? docUrl;
      return preset?.models.length ?? 0;
    } finally {
      refreshingCatalog = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<int?> fetchModels(
    ModelCatalogRepository catalog, {
    required String apiKey,
    required String baseUrl,
  }) async {
    if (fetchingModels) return null;
    fetchingModels = true;
    notifyListeners();
    try {
      final typed = apiKey.trim();
      final stored = isNew ? null : await _repo.getKey(id!);
      final key = typed.isNotEmpty ? typed : (stored ?? '');
      if (key.isEmpty || _disposed) return null;
      final ids = await catalog.fetch(
        protocol: type,
        baseUrl: baseUrl.trim(),
        apiKey: key,
      );
      if (_disposed) return null;
      models = {...models, ...ids}.toList()..sort();
      if (defaultModel.isEmpty && ids.isNotEmpty) defaultModel = ids.first;

      return ids.length;
    } finally {
      fetchingModels = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<ProviderSaveResult> save({
    required String name,
    required String baseUrl,
    required String apiKey,
  }) async {
    name = name.trim();
    if (name.isEmpty) {
      validateName = true;
      notifyListeners();
      return .missingName;
    }
    if (defaultModel.isEmpty) return .missingModel;
    saving = true;
    notifyListeners();
    baseUrl = baseUrl.trim();
    final key = apiKey.trim();
    final String id;
    final LlmProvider toSave;
    if (isNew) {
      toSave = .create(
        name: name,
        type: type,
        baseUrl: baseUrl,
        defaultModel: defaultModel,
        sortOrder: await _repo.nextSortOrder(),
        presetId: presetId,
        models: models,
        toolCall: toolCall,
        reasoning: reasoning,
        attachment: attachment,
      );
      id = toSave.id;
    } else {
      final existing = await _repo.getProvider(this.id!);
      if (existing == null) {
        return .removed;
      }
      id = existing.id;
      toSave = existing.copyWith(
        name: name,
        type: type.id,
        baseUrl: baseUrl,
        defaultModel: defaultModel,
        models: models,
        toolCall: toolCall,
        reasoning: reasoning,
        attachment: attachment,
      );
    }

    if (key.isNotEmpty) await _repo.setKey(id, key);
    await _repo.upsertProvider(toSave);
    if (isNew && (MoodiaryKVs.assistantActiveProviderId.get() ?? '').isEmpty) {
      MoodiaryKVs.assistantActiveProviderId.set(id);
    }

    return .saved;
  }
}
