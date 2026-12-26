import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

import 'assistant_provider_type.dart';
import 'custom_llm_model.dart';

part 'llm_provider.freezed.dart';

@freezed
abstract class LlmProvider with _$LlmProvider {
  const factory LlmProvider({
    required String id,

    required String name,

    required String type,

    required String baseUrl,

    required String defaultModel,

    required DateTime createdAt,

    required int sortOrder,

    @Default('') String presetId,

    @Default(<String>[]) List<String> models,

    @Default(<CustomLlmModel>[]) List<CustomLlmModel> customModels,

    @Default(false) bool toolCall,

    @Default(false) bool reasoning,

    @Default(false) bool attachment,
  }) = _LlmProvider;

  const LlmProvider._();

  factory LlmProvider.create({
    required String name,
    required AssistantProviderType type,
    required String baseUrl,
    required String defaultModel,
    required int sortOrder,
    String presetId = '',
    List<String> models = const [],
    List<CustomLlmModel> customModels = const [],
    bool toolCall = false,
    bool reasoning = false,
    bool attachment = false,
  }) {
    final effectiveModels = presetId.isEmpty && customModels.isNotEmpty
        ? [for (final m in customModels) m.id]
        : models;
    return LlmProvider(
      id: uuidV7(),
      name: name,
      type: type.id,
      baseUrl: baseUrl,
      defaultModel: defaultModel,
      createdAt: .timestamp(),
      sortOrder: sortOrder,
      presetId: presetId,
      models: effectiveModels,
      customModels: customModels,
      toolCall: toolCall,
      reasoning: reasoning,
      attachment: attachment,
    );
  }

  bool get isPreset => presetId.isNotEmpty;

  AssistantProviderType get protocol => .fromId(type);

  CustomLlmModel? customModel(String id) {
    for (final m in customModels) {
      if (m.id == id) return m;
    }
    return null;
  }
}
