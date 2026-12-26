import 'dart:async';

import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';

import '../../application/diary_citation.dart';
import '../assistant.dart';
import '../assistant_defs.dart';
import '../assistant_tools.dart';
import '../llm_preset_repository.dart';
import '../llm_provider_repository.dart';
import '../model_resolver.dart';
import 'cloud_prompt.dart';

class CloudAssistant implements AssistantBackend {
  CloudAssistant(this._service, this._repo, this._presets)
    : _resolver = ModelResolver(_presets);

  final AssistantService _service;
  final LlmProviderRepository _repo;
  final LlmPresetRepository _presets;
  final ModelResolver _resolver;

  @override
  AssistantTraits get traits => const AssistantTraits();

  @override
  Stream<void> get changes => _repo.providerEvents;

  @override
  Future<List<LlmProvider>> providers() => _repo.getAllProviders();

  @override
  Future<LlmProvider?> provider(String id) => _repo.getProvider(id);

  // Custom endpoints may serve models that are not listed.
  @override
  bool offers(LlmProvider provider, String model) => true;

  @override
  Future<bool> ready(LlmProvider provider, String model) async =>
      (await _repo.getKey(provider.id))?.isNotEmpty ?? false;

  @override
  void warmUp(LlmProvider provider, String model) {}

  @override
  String get notReadyMessage => l10n.assistant.needApiKey;

  @override
  String? get modelMissingMessage => null;

  @override
  List<ModelOption> options(LlmProvider provider) =>
      _resolver.optionsFor(provider);

  @override
  AssistantModel describe(LlmProvider provider, String model) {
    final (:modelId, :preset, :custom, protocol: _, baseUrl: _) = _resolver
        .resolve(provider, model);
    final catalogMissing = provider.isPreset && _presets.cachedAt == 0;
    return (
      id: modelId,
      preset: preset,
      levels: _resolver.levelsFor(provider, model),
      contextLimit:
          preset?.contextLimit ??
          custom?.contextLimit ??
          assistantDefaultContextBudget,
      tools: preset?.toolCall ?? custom?.toolCall ?? true,
      images: preset?.acceptsImage ?? custom?.attachment ?? false,
      missing:
          provider.isPreset &&
          !catalogMissing &&
          preset == null &&
          modelId.isNotEmpty,
      catalogMissing: catalogMissing,
    );
  }

  @override
  int systemTokens({required bool tools, required bool memory}) => !tools
      ? 250
      : memory
      ? 2100
      : 1750;

  @override
  Stream<AssistantStreamEvent> reply(AssistantTurnRequest request) {
    final AssistantTurnRequest(:provider, :mode, :tools, :memory) = request;
    final route = _resolver.resolve(provider, request.model);
    final maxTokens = maxTokensFor(
      route.preset?.outputLimit ?? route.custom?.outputLimit,
    );
    final canRemember = tools && memory;
    return _chat(
      provider,
      (key) => AssistantChatRequest(
        type: route.protocol,
        baseUrl: route.baseUrl,
        apiKey: key,
        model: route.modelId,
        systemPrompt: buildCloudSystemPrompt(
          tools: tools,
          memory: canRemember,
          notes: request.notes,
          confirmsWrites: tools && mode.confirmsWrites,
        ),
        volatilePrefix: buildCloudTurnContext(
          now: .now(),
          factCount: request.factCount,
          semanticSearch: request.semanticSearch,
        ),
        maxTokens: maxTokens,
        history: _history(request),
        reasoning: resolveReasoning(
          level: effectiveReasoningLevel(
            stored: request.level,
            levels: _resolver.levelsFor(provider, route.modelId),
          ),
          model: route.preset,
          maxTokens: maxTokens,
        ),
        tools: tools,
        allowedTools: canRemember ? null : toolIdsWithoutMemory(),
        toolGate: request.toolGate,
      ),
    );
  }

  @override
  Stream<AssistantStreamEvent> complete(AssistantTask task) {
    final route = _resolver.resolve(task.provider, task.model);
    return _chat(
      task.provider,
      (key) => AssistantChatRequest(
        type: route.protocol,
        baseUrl: route.baseUrl,
        apiKey: key,
        model: route.modelId,
        systemPrompt: task.systemPrompt,
        maxTokens: task.maxTokens,
        history: task.history,
        tools: false,
      ),
    );
  }

  Stream<AssistantStreamEvent> _chat(
    LlmProvider provider,
    AssistantChatRequest Function(String key) build,
  ) {
    final output = StreamController<AssistantStreamEvent>();
    StreamSubscription<AssistantStreamEvent>? events;
    output
      ..onListen = () async {
        final key = await _repo.getKey(provider.id) ?? '';
        if (!output.hasListener) return;
        events = _service
            .chat(build(key))
            .listen(output.add, onError: output.addError, onDone: output.close);
      }
      ..onCancel = () {
        unawaited(events?.cancel());
      };
    return output.stream;
  }

  List<AssistantMessage> _history(AssistantTurnRequest request) {
    final allowsImages = describe(request.provider, request.model).images;
    return joinHistory(request.summary, [
      for (final turn in request.history)
        _message(turn, allowsImages: allowsImages, tools: request.tools),
    ]);
  }

  AssistantMessage _message(
    AssistantHistoryTurn turn, {
    required bool allowsImages,
    required bool tools,
  }) {
    if (!turn.fromUser) {
      final record = tools
          ? AssistantToolRegistry.recordOf([for (final t in turn.tools) t.call])
          : '';
      return .assistant(
        [
          for (final part in [record, turn.text])
            if (part.isNotEmpty) part,
        ].join('\n\n'),
      );
    }
    final text = attachedFilesForModel(turn.files, turn.text);
    final content = switch (turn.citedDiaryId) {
      final id? => diaryCitationForModel(id, text),
      null => text,
    };
    if (turn.imagePath == null || allowsImages) {
      return .user(content, imagePath: turn.imagePath);
    }
    return .user(
      content.isEmpty
          ? assistantImagePlaceholder
          : '$assistantImagePlaceholder\n\n$content',
    );
  }
}
