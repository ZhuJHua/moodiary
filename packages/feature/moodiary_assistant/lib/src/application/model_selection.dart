import 'package:moodiary_assistant/src/application/chat_items.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/data/llm_preset_repository.dart';
import 'package:moodiary_assistant/src/data/llm_provider_repository.dart';
import 'package:moodiary_assistant/src/data/model_resolver.dart';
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
  AssistantModelSelection(this.repo, this.presets)
    : resolver = ModelResolver(presets);
  final LlmProviderRepository repo;
  final LlmPresetRepository presets;
  final ModelResolver resolver;
  int _revision = 0;
  bool _disposed = false;

  void dispose() {
    _disposed = true;
    _revision++;
  }

  bool ready = true;
  String? reasoningLevel = MoodiaryKVs.assistantReasoningEffort.get();

  final Map<String, LlmProvider> providers = {};

  bool resolved = false;
  bool providerMissing = false;
  bool catalogMissing = false;
  bool modelMissing = false;

  LlmProvider? provider;
  String modelId = '';

  bool canSendImage = false;

  List<String> reasoningLevels = const [];

  LlmModelPreset? activeModel;

  int maxTokens = assistantFallbackMaxTokens;

  bool canUseTools = true;
  int contextLimit = assistantDefaultContextBudget;
  String _stagedProviderId = '';
  String get effectiveLevel =>
      effectiveReasoningLevel(stored: reasoningLevel, levels: reasoningLevels);

  Future<void> refresh(ChatSession? session) async {
    final revision = ++_revision;
    final pinned = session == null || session.providerId.isEmpty
        ? null
        : await repo.getProvider(session.providerId);
    final staged = pinned != null || _stagedProviderId.isEmpty
        ? null
        : await repo.getProvider(_stagedProviderId);
    final lastId = MoodiaryKVs.assistantLastProviderId.get() ?? '';
    final last = pinned != null || staged != null || lastId.isEmpty
        ? null
        : await repo.getProvider(lastId);
    final provider = pinned ?? staged ?? last ?? await repo.getActiveProvider();
    final providerMissing =
        session != null && session.providerId.isNotEmpty && pinned == null;
    final all = await repo.getAllProviders();
    final key = provider == null ? null : await repo.getKey(provider.id);
    final lastModel = MoodiaryKVs.assistantLastModelId.get() ?? '';
    final wanted = pinned != null && (session?.model.isNotEmpty ?? false)
        ? session!.model
        : providerMissing
        ? (provider?.defaultModel ?? '')
        : modelId.isNotEmpty
        ? modelId
        : last != null && lastModel.isNotEmpty
        ? lastModel
        : (provider?.defaultModel ?? '');
    if (revision != _revision) return;
    providers
      ..clear()
      ..addEntries([for (final p in all) MapEntry(p.id, p)]);
    final resolved = provider == null
        ? null
        : resolver.resolve(provider, wanted);
    final model = resolved?.preset;
    final catalogMissing =
        provider != null && provider.isPreset && presets.cachedAt == 0;
    final modelMissing =
        provider != null &&
        provider.isPreset &&
        !catalogMissing &&
        model == null &&
        (resolved?.modelId.isNotEmpty ?? false);
    final caps = _capabilities(provider, model);
    final levels = provider == null
        ? const <String>[]
        : resolver.levelsFor(provider, wanted);
    this.resolved = true;
    ready = provider != null && key != null && key.isNotEmpty;
    this.provider = provider;
    this.providerMissing = providerMissing;
    this.catalogMissing = catalogMissing;
    this.modelMissing = modelMissing;
    modelId = resolved?.modelId ?? '';
    activeModel = model;
    reasoningLevels = levels;
    canSendImage = caps.attachment;
    canUseTools = caps.tools;
    contextLimit = model?.contextLimit ?? assistantDefaultContextBudget;
    maxTokens = maxTokensFor(model?.outputLimit);
  }

  bool get historyAllowsImages {
    final model = activeModel;
    if (model != null) return model.acceptsImage;
    final provider = this.provider;
    if (provider == null || provider.isPreset) return true;
    return provider.attachment;
  }

  ({bool tools, bool attachment}) _capabilities(
    LlmProvider? provider,
    LlmModelPreset? model,
  ) {
    if (provider == null) return const (tools: true, attachment: false);
    if (model != null) {
      return (tools: model.toolCall, attachment: model.acceptsImage);
    }
    if (provider.isPreset) return const (tools: true, attachment: false);
    return (tools: provider.toolCall, attachment: provider.attachment);
  }

  int get catalogUpdatedAt => presets.cachedAt;

  Future<List<ProviderModels>> refreshCatalog() async {
    await presets.refresh();
    if (_disposed) return const [];
    return providerGroups();
  }

  Future<List<ProviderModels>> providerGroups() async {
    final providers = await repo.getAllProviders();
    final keys = await Future.wait(providers.map((p) => repo.getKey(p.id)));
    return [
      for (final (i, p) in providers.indexed)
        (
          provider: p,
          options: resolver.optionsFor(p),
          hasKey: keys[i]?.isNotEmpty ?? false,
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
    final provider = await repo.getProvider(choice.providerId);
    if (provider == null) return none;
    final resolved = resolver.resolve(provider, choice.modelId);
    final caps = _capabilities(provider, resolved.preset);
    final limit =
        resolved.preset?.contextLimit ?? assistantDefaultContextBudget;

    return (
      images: caps.attachment
          ? 0
          : history
                .whereType<AssistantTurn>()
                .where((t) => t.imageName.isNotEmpty)
                .length,
      dropPending: !caps.attachment && pending,
      smallerContext: inputTokens > limit * assistantCompactionTriggerRatio,
    );
  }

  void remember(GlobalModelChoice choice) {
    final level = choice.level;
    final levelChanged = level != reasoningLevel;
    _stagedProviderId = choice.providerId;
    modelId = choice.modelId;
    reasoningLevel = level;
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
