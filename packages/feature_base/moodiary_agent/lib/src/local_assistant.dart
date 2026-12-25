import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'assistant_backend.dart';

part 'local_assistant.g.dart';

const localProviderId = 'moodiary.local';

/// The assistant that runs on this device. Apps that do not bind it offer
/// cloud providers only.
@Riverpod(keepAlive: true)
AssistantBackend? localAssistant(Ref ref) => null;

/// New chats follow the default until another model is picked.
void setAssistantDefault(String providerId) {
  final last = MoodiaryKVs.assistantLastProviderId.get() ?? '';
  final previous = last.isEmpty
      ? MoodiaryKVs.assistantActiveProviderId.get()
      : last;
  if (providerId == localProviderId || previous == localProviderId) {
    MoodiaryKVs.assistantReasoningEffort.remove();
  }
  MoodiaryKVs.assistantLastProviderId.remove();
  MoodiaryKVs.assistantLastModelId.remove();
  MoodiaryKVs.assistantActiveProviderId.set(providerId);
}
