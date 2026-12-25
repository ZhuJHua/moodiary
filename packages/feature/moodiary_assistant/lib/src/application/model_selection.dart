import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/application/chat_items.dart';
import 'package:moodiary_assistant/src/data/assistant_backends.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/data/llm_preset_repository.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

typedef GlobalModelChoice = ({
  String providerId,
  String modelId,
  String? level,
});

typedef ProviderModels = ({
  LlmProvider provider,
  List<ModelOption> options,
  bool hasKey,
});

typedef ModelSwitchImpact = ({
  int images,
  bool dropPending,
  bool smallerContext,
});

class AssistantModelSelection {
  AssistantModelSelection(this.backends, this.presets);
  AssistantBackends backends;
  final LlmPresetRepository presets;
  int _revision = 0;
  bool _disposed = false;
  String? _draftKeptProviderId;

  void dispose() {
    _disposed = true;
    _revision++;
  }

  bool ready = true;
  String? reasoningLevel;

  final Map<String, LlmProvider> providers = {};

  bool resolved = false;
  bool providerMissing = false;
  bool catalogMissing = false;
  bool modelMissing = false;

  LlmProvider? provider;
  AssistantBackend? get backend => switch (provider) {
    final provider? => backends.of(provider.id),
    null => null,
  };
  String modelId = '';

  bool canSendImage = false;

  List<String> reasoningLevels = const [];

  LlmModelPreset? activeModel;

  bool canUseTools = true;
  int contextLimit = assistantDefaultContextBudget;
  String get effectiveLevel =>
      effectiveReasoningLevel(stored: reasoningLevel, levels: reasoningLevels);

  Future<void> refresh(ChatSession? session) async {
    final revision = ++_revision;
    final pinned = session == null || session.providerId.isEmpty
        ? null
        : await backends.provider(session.providerId);
    final lastId = MoodiaryKVs.assistantLastProviderId.get() ?? '';
    final chosenId = lastId.isNotEmpty
        ? lastId
        : MoodiaryKVs.assistantActiveProviderId.get() ?? '';
    final chosen = pinned != null || chosenId.isEmpty
        ? null
        : await backends.provider(chosenId);
    final keptDraftId = session == null && chosen == null
        ? _draftKeptProviderId
        : null;
    final keptDraft = pinned != null || keptDraftId == null
        ? null
        : await backends.provider(keptDraftId);
    // A draft for the on-device model never moves to a cloud one by itself.
    final fallback =
        pinned ??
        chosen ??
        keptDraft ??
        (backends.keepsChats(chosenId) || keptDraftId != null
            ? null
            : await backends.active());
    final provider =
        session != null &&
            fallback != null &&
            backends.of(session.providerId) != backends.of(fallback.id)
        ? null
        : fallback;
    final providerMissing =
        session != null && session.providerId.isNotEmpty && pinned == null;
    final backend = provider == null ? null : backends.of(provider.id);
    final all = await backends.providers();
    final lastModel = MoodiaryKVs.assistantLastModelId.get() ?? '';
    var wanted = pinned != null && (session?.model.isNotEmpty ?? false)
        ? session!.model
        : !providerMissing && chosen != null && lastModel.isNotEmpty
        ? lastModel
        : provider?.defaultModel ?? '';
    if (session == null &&
        provider != null &&
        backend?.offers(provider, wanted) == false) {
      wanted = provider.defaultModel;
    }
    final ready =
        provider != null && await backend?.ready(provider, wanted) == true;
    if (revision != _revision) return;
    providers
      ..clear()
      ..addEntries([for (final p in all) MapEntry(p.id, p)]);
    final model = provider == null ? null : backend?.describe(provider, wanted);
    resolved = true;
    this.ready = ready;
    reasoningLevel = session == null
        ? MoodiaryKVs.assistantReasoningEffort.get()
        : storedReasoningLevel(session.reasoningEffort);
    this.provider = provider;
    if (session != null) {
      _draftKeptProviderId = null;
    } else if (provider != null) {
      _draftKeptProviderId = backends.keepsChats(provider.id)
          ? provider.id
          : null;
    }
    this.providerMissing = providerMissing;
    catalogMissing = model?.catalogMissing ?? false;
    modelMissing = model?.missing ?? false;
    modelId = model?.id ?? '';
    activeModel = model?.preset;
    reasoningLevels = model?.levels ?? const [];
    canSendImage = model?.images ?? false;
    canUseTools = model?.tools ?? true;
    contextLimit = model?.contextLimit ?? assistantDefaultContextBudget;
  }

  String get modelLabel => switch (provider) {
    final p? => modelName(p, modelId),
    null => activeModel?.name ?? modelId,
  };

  String modelName(LlmProvider provider, String model) =>
      backends.of(provider.id)?.describe(provider, model).preset?.name ??
      provider.customModel(model)?.displayName ??
      model;

  int get catalogUpdatedAt => presets.cachedAt;

  Future<List<ProviderModels>> refreshCatalog() async {
    await presets.refresh();
    if (_disposed) return const [];
    return providerGroups();
  }

  Future<List<ProviderModels>> providerGroups() async {
    return [
      for (final backend in backends.all)
        for (final p in await backend.providers())
          (
            provider: p,
            options: backend.options(p),
            hasKey: await backend.ready(p, p.defaultModel),
          ),
    ];
  }

  Future<ModelSwitchImpact> impact(
    GlobalModelChoice choice, {
    required Iterable<AssistantChatItem> history,
    required bool pending,
    required int inputTokens,
  }) async {
    const none = (images: 0, dropPending: false, smallerContext: false);
    if (choice.providerId == this.provider?.id && choice.modelId == modelId) {
      return none;
    }
    final provider = await backends.provider(choice.providerId);
    final model = provider == null
        ? null
        : backends.of(provider.id)?.describe(provider, choice.modelId);
    if (model == null) return none;

    return (
      images: model.images
          ? 0
          : history
                .whereType<AssistantTurn>()
                .where((t) => t.imageName.isNotEmpty)
                .length,
      dropPending: !model.images && pending,
      smallerContext:
          inputTokens > model.contextLimit * assistantCompactionTriggerRatio,
    );
  }

  void remember(GlobalModelChoice choice) {
    final level = choice.level;
    final levelChanged = level != reasoningLevel;
    MoodiaryKVs.assistantLastProviderId.set(choice.providerId);
    MoodiaryKVs.assistantLastModelId.set(choice.modelId);
    if (levelChanged) {
      if (level == null) {
        MoodiaryKVs.assistantReasoningEffort.remove();
      } else {
        MoodiaryKVs.assistantReasoningEffort.set(level);
      }
    }
  }
}
