import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

class AssistantBackends {
  const AssistantBackends(this.cloud, [this.local]);

  final AssistantBackend cloud;
  final AssistantBackend? local;

  /// Null for a chat that ran on another device's local model.
  AssistantBackend? of(String providerId) =>
      providerId == localProviderId ? local : cloud;

  bool keepsChats(String providerId) =>
      of(providerId)?.traits.keepsChats ?? true;

  bool isOffline(String providerId) => of(providerId)?.traits.offline ?? true;

  Iterable<AssistantBackend> get all => [?local, cloud];

  Future<List<LlmProvider>> providers() async => [
    for (final backend in all) ...await backend.providers(),
  ];

  Future<LlmProvider?> provider(String id) async => await of(id)?.provider(id);

  Future<LlmProvider?> active() async => defaultProviderOf(
    await providers(),
    MoodiaryKVs.assistantActiveProviderId.get(),
  );
}

/// Null when the default is the on-device model and it is gone: chats never move
/// to a cloud provider by themselves.
LlmProvider? defaultProviderOf(List<LlmProvider> providers, String? id) =>
    providers.where((p) => p.id == id).firstOrNull ??
    (id == localProviderId ? null : providers.firstOrNull);
