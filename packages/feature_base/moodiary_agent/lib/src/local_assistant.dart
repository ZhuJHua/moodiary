import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'assistant_backend.dart';

part 'local_assistant.g.dart';

const localProviderId = 'moodiary.local';

extension LocalProvider on LlmProvider {
  bool get isLocal => id == localProviderId;
}

/// The assistant that runs on this device. Apps that do not bind it offer
/// cloud providers only.
@Riverpod(keepAlive: true)
AssistantBackend? localAssistant(Ref ref) => null;

/// The provider of the last picked model, else the default. Empty if none.
String get chosenProviderId {
  final last = MoodiaryKVs.assistantLastProviderId.get() ?? '';
  return last.isNotEmpty
      ? last
      : MoodiaryKVs.assistantActiveProviderId.get() ?? '';
}

/// New chats follow the default until another model is picked.
void setAssistantDefault(String providerId) {
  if (providerId == localProviderId || chosenProviderId == localProviderId) {
    MoodiaryKVs.assistantReasoningEffort.remove();
  }
  MoodiaryKVs.assistantLastProviderId.remove();
  MoodiaryKVs.assistantLastModelId.remove();
  MoodiaryKVs.assistantActiveProviderId.set(providerId);
}
