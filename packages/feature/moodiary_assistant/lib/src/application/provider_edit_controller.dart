import 'package:flutter/foundation.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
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

  List<CustomLlmModel> customModels = const [];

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
      docUrl = preset?.docUrl;
      keyConfigured = key != null && key.isNotEmpty;
      toolCall = provider.toolCall;
      reasoning = provider.reasoning;
      attachment = provider.attachment;
      customModels = provider.isPreset ? const [] : provider.customModels;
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

  LlmModelPreset? _matchCatalogPreset(String id) {
    final query = id.trim().toLowerCase();
    if (query.isEmpty) return null;
    final querySuffix = query.contains('/')
        ? query.substring(query.lastIndexOf('/') + 1)
        : query;
    List<LlmProviderPreset> presets;
    try {
      presets = _presets.cachedPresets();
    } catch (_) {
      return null;
    }
    LlmModelPreset? suffixMatch;
    for (final provider in presets) {
      for (final model in provider.models) {
        final mid = model.id.trim().toLowerCase();
        if (mid == query) return model;
        if (suffixMatch == null) {
          final modelSuffix = mid.contains('/')
              ? mid.substring(mid.lastIndexOf('/') + 1)
              : mid;
          if (modelSuffix == querySuffix) suffixMatch = model;
        }
      }
    }
    return suffixMatch;
  }

  CustomLlmModel? lookupCatalogModel(String id) {
    final trimmed = id.trim();
    final preset = _matchCatalogPreset(trimmed);
    if (preset == null) return null;
    final ctx = preset.contextLimit;
    final out = preset.outputLimit;
    return CustomLlmModel(
      id: trimmed,
      contextLimit: (ctx != null && ctx > 0)
          ? ctx
          : CustomLlmModel.defaultContextLimit,
      outputLimit: (out != null && out > 0)
          ? out
          : CustomLlmModel.defaultOutputLimit,
      toolCall: preset.toolCall,
      reasoning: preset.reasoning,
      attachment: preset.acceptsImage,
    );
  }

  CustomLlmModel prefillModel(String id) =>
      lookupCatalogModel(id) ?? CustomLlmModel(id: id.trim());

  LlmProvider get _draft => LlmProvider(
    id: id ?? '',
    name: '',
    type: type.id,
    baseUrl: '',
    defaultModel: defaultModel,
    createdAt: .timestamp(),
    sortOrder: 0,
    presetId: presetId,
    customModels: customModels,
    toolCall: toolCall,
    reasoning: reasoning,
    attachment: attachment,
  );

  List<ModelOption> get options => ModelResolver(_presets).optionsFor(_draft);

  void changeProtocol(AssistantProviderType protocol) {
    if (type == protocol) return;
    type = protocol;
    customModels = const [];
    defaultModel = '';
    notifyListeners();
  }

  void addModel(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    if (customModels.any((m) => m.id == trimmed)) return;
    saveCustomModel(prefillModel(trimmed));
  }

  void saveCustomModel(CustomLlmModel model, {String? previousId}) {
    final id = model.id.trim();
    if (id.isEmpty) return;
    final normalized = model.copyWith(id: id, name: model.name.trim());
    final next = <CustomLlmModel>[...customModels];
    if (previousId != null) {
      final index = next.indexWhere((m) => m.id == previousId);
      if (id != previousId) {
        next.removeWhere((m) => m.id == id);
      }
      final updatedIndex = next.indexWhere((m) => m.id == previousId);
      if (updatedIndex >= 0) {
        next[updatedIndex] = normalized;
      } else if (index >= 0 && index <= next.length) {
        next.insert(index, normalized);
      } else {
        next.add(normalized);
      }
      if (defaultModel == previousId) defaultModel = id;
    } else {
      final existing = next.indexWhere((m) => m.id == id);
      if (existing >= 0) {
        next[existing] = normalized;
      } else {
        next.add(normalized);
      }
    }
    if (defaultModel.isEmpty) defaultModel = id;
    customModels = next;
    notifyListeners();
  }

  void removeCustomModel(String modelId) {
    final next = [
      for (final m in customModels)
        if (m.id != modelId) m,
    ];
    if (next.length == customModels.length) return;
    customModels = next;
    if (defaultModel == modelId) {
      defaultModel = next.isEmpty ? '' : next.first.id;
    }
    notifyListeners();
  }

  void setDefaultModel(String modelId) {
    if (defaultModel == modelId) return;
    defaultModel = modelId;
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
      final next = <CustomLlmModel>[...customModels];
      final seen = {for (final m in next) m.id};
      final incoming = [
        for (final raw in ids)
          if (raw.trim().isNotEmpty) raw.trim(),
      ]..sort();
      for (final modelId in incoming) {
        if (seen.add(modelId)) {
          next.add(prefillModel(modelId));
        }
      }
      customModels = next;
      if (defaultModel.isEmpty && next.isNotEmpty) defaultModel = next.first.id;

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
    final savedCustomModels = isPreset
        ? const <CustomLlmModel>[]
        : customModels;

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
        customModels: savedCustomModels,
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
        models: isPreset
            ? existing.models
            : [for (final m in savedCustomModels) m.id],
        customModels: savedCustomModels,
      );
    }

    if (key.isNotEmpty) await _repo.setKey(id, key);
    await _repo.upsertProvider(toSave);
    if (!isPreset &&
        MoodiaryKVs.assistantLastProviderId.get() == id &&
        !savedCustomModels.any(
          (m) => m.id == MoodiaryKVs.assistantLastModelId.get(),
        )) {
      MoodiaryKVs.assistantLastModelId.set(defaultModel);
    }
    if (isNew && (MoodiaryKVs.assistantActiveProviderId.get() ?? '').isEmpty) {
      MoodiaryKVs.assistantActiveProviderId.set(id);
    }

    return .saved;
  }
}
