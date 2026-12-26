import 'dart:async';

import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/assistant_providers.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'assistant_settings.g.dart';

@riverpod
class AssistantSessions extends _$AssistantSessions {
  @override
  Future<List<ChatSession>> build() {
    final repo = ref.watch(chatRepositoryProvider);
    final events = repo.sessionEvents.listen((_) => ref.invalidateSelf());
    ref.onDispose(events.cancel);
    return repo.getAllSessions();
  }

  Future<void> delete(String id) =>
      ref.read(chatRepositoryProvider).deleteSession(id);
}

@riverpod
Future<List<LlmProvider>> configuredProviders(Ref ref) {
  final backends = ref.watch(assistantBackendsProvider);
  for (final backend in backends.all) {
    final events = backend.changes.listen((_) => ref.invalidateSelf());
    ref.onDispose(events.cancel);
  }
  return backends.providers();
}

@riverpod
class ProviderList extends _$ProviderList {
  @override
  Future<List<({LlmProvider provider, bool hasKey})>> build() async {
    final repo = ref.watch(llmProviderRepositoryProvider);
    final events = repo.providerEvents.listen((_) => ref.invalidateSelf());
    ref.onDispose(events.cancel);
    return [
      for (final p in await repo.getAllProviders())
        (provider: p, hasKey: (await repo.getKey(p.id))?.isNotEmpty ?? false),
    ];
  }

  void setDefault(LlmProvider provider) => setAssistantDefault(provider.id);

  Future<void> reorder(int oldIndex, int newIndex) async {
    if (oldIndex == newIndex) return;
    final next = [...state.requireValue];
    next.insert(newIndex, next.removeAt(oldIndex));
    state = AsyncData(next);
    await ref.read(llmProviderRepositoryProvider).reorderProviders([
      for (final row in next) row.provider.id,
    ]);
  }

  Future<int> affectedSessions(String id) =>
      ref.read(chatRepositoryProvider).countSessionsByProvider(id);

  Future<void> delete(String id) =>
      ref.read(llmProviderRepositoryProvider).deleteProvider(id);
}

@riverpod
class AssistantNotes extends _$AssistantNotes {
  @override
  String build() => ref.watch(kvValueProvider(MoodiaryKVs.assistantUserNotes));

  void save(String text) => MoodiaryKVs.assistantUserNotes.set(text.trim());
}

@riverpod
Future<int> memoryCount(Ref ref) => ref.watch(memoryRepositoryProvider).count();

@riverpod
class SavedMemories extends _$SavedMemories {
  @override
  Future<List<MemoryEntry>> build() =>
      ref.watch(memoryRepositoryProvider).getAll();

  Future<void> _reloadAfter<T>(Future<T> write) async {
    await write;
    if (ref.mounted) ref.invalidateSelf();
  }

  Future<void> edit(MemoryEntry entry) => _reloadAfter(
    ref
        .read(memoryRepositoryProvider)
        .put(entry.copyWith(updatedAt: DateTime.timestamp())),
  );
  Future<void> forget(String id) =>
      _reloadAfter(ref.read(memoryRepositoryProvider).delete(id));
  Future<void> clear() =>
      _reloadAfter(ref.read(memoryRepositoryProvider).clearAll());
}

List<MemoryEntry> filterMemories(List<MemoryEntry>? entries, String query) {
  final all = entries ?? const <MemoryEntry>[];
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return all;
  return [
    for (final m in all)
      if (m.text.toLowerCase().contains(q)) m,
  ];
}
