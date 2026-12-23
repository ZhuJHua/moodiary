import 'package:moodiary_assistant/src/assistant_providers.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'llm_provider_preset_controller.g.dart';

@riverpod
class LlmProviderPresetController extends _$LlmProviderPresetController {
  @override
  Future<List<LlmProviderPreset>> build() {
    return ref.watch(llmPresetRepositoryProvider).load();
  }

  Future<void> refresh() async {
    await ref.read(llmPresetRepositoryProvider).refresh();
    if (ref.mounted) ref.invalidateSelf();
  }
}
