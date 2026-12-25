import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/data/llm_preset_repository.dart';
import 'package:moodiary_models/moodiary_models.dart';

typedef ResolvedModel = ({
  AssistantProviderType protocol,
  String baseUrl,
  String modelId,
  LlmModelPreset? preset,
  CustomLlmModel? custom,
});

class ModelResolver {
  ModelResolver(this._presets);
  final LlmPresetRepository _presets;

  CustomLlmModel customModelFor(LlmProvider provider, [String modelId = '']) {
    final id = modelId.isEmpty ? provider.defaultModel : modelId;
    return provider.customModel(id) ??
        CustomLlmModel(
          id: id,
          contextLimit: CustomLlmModel.defaultContextLimit,
          outputLimit: CustomLlmModel.defaultOutputLimit,
          toolCall: provider.toolCall,
          reasoning: provider.reasoning,
          attachment: provider.attachment,
        );
  }

  ResolvedModel resolve(LlmProvider provider, [String modelId = '']) {
    final id = modelId.isEmpty ? provider.defaultModel : modelId;
    final preset = provider.isPreset ? _presetModel(provider, id) : null;
    final custom = provider.isPreset ? null : customModelFor(provider, id);
    return (
      protocol: preset?.protocol ?? provider.protocol,
      baseUrl: preset?.baseUrl ?? provider.baseUrl,
      modelId: id,
      preset: preset,
      custom: custom,
    );
  }

  List<ModelOption> optionsFor(LlmProvider provider) {
    if (!provider.isPreset) {
      return [
        for (final m in provider.customModels)
          ModelOption(
            id: m.id,
            label: m.displayName,
            preset: null,
            levels: m.reasoning ? customReasoningLevels : const <String>[],
          ),
      ];
    }
    for (final preset in _presets.cachedPresets()) {
      if (preset.id != provider.presetId) continue;
      return [
        for (final m in preset.models)
          ModelOption(
            id: m.id,
            label: m.name,
            preset: m,
            levels: reasoningLevelsFor(m),
          ),
      ];
    }
    return const [];
  }

  List<String> levelsFor(LlmProvider provider, String modelId) {
    final resolved = resolve(provider, modelId);
    if (resolved.preset != null) return reasoningLevelsFor(resolved.preset);
    if (resolved.custom != null) {
      return resolved.custom!.reasoning ? customReasoningLevels : const [];
    }
    return const [];
  }

  LlmModelPreset? _presetModel(LlmProvider provider, String modelId) {
    for (final preset in _presets.cachedPresets()) {
      if (preset.id != provider.presetId) continue;
      for (final model in preset.models) {
        if (model.id == modelId) return model;
      }
    }
    return null;
  }
}
