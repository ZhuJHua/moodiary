import 'dart:async';

import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../models/chat.dart';
import '../models/local_models.dart';
import '../models/model_store.dart';
import 'local_chat.dart';
import 'local_prompt.dart';
import 'local_tools.dart';

part 'device_assistant.g.dart';

typedef LocalTurnPriors = ({List<String> categories, List<String> tags});

@Riverpod(keepAlive: true)
DeviceAssistant? deviceAssistant(Ref ref) {
  final models = ref.watch(localModelsProvider);
  if (models == null) return null;
  final assistant = DeviceAssistant(
    models,
    LocalChatService(
      () => ref.read(mlPortProvider).chat,
      (name, args, ids, contextTokens) => LocalTools(
        assistantToolContext(ref, bodyChars: localBodyCharsFor(contextTokens)),
      ).prepare(name, args, ids),
      models.installedChats,
    ),
    loadPriors: () async {
      final (categories, tagUsage) = await (
        ref.read(categoryRepositoryProvider).getAllCategories(),
        ref.read(tagRepositoryProvider).getTagUsage(),
      ).wait;
      return (
        categories: {for (final c in categories) c.categoryName}.toList(),
        tags: [
          for (final tag
              in tagUsage
                  .where((entry) => entry.count > 0)
                  .take(localTurnContextTagLimit))
            tag.name,
        ],
      );
    },
  );
  ref.onDispose(assistant.dispose);
  return assistant;
}

class DeviceAssistant implements AssistantBackend {
  DeviceAssistant(
    this._models,
    this._chat, {
    this.loadPriors,
    this.now = DateTime.now,
  }) {
    _models.installedChats.addListener(_changed);
    _selected.addListener(_changed);
  }

  final ModelStore _models;
  final LocalChatService _chat;
  final Future<LocalTurnPriors> Function()? loadPriors;
  final DateTime Function() now;
  final _selected = MoodiaryKVs.localChatModel.getNotifier();
  final _changes = StreamController<void>.broadcast();
  ({String key, bool semanticSearch, String context})? _sessionContext;

  void _changed() => _changes.add(null);

  void dispose() {
    _models.installedChats.removeListener(_changed);
    _selected.removeListener(_changed);
    unawaited(_changes.close());
  }

  @override
  AssistantTraits get traits => const AssistantTraits(
    keepsChats: true,
    confirmsMemory: true,
    keepsToolResults: true,
    titlesAfterReply: true,
    images: false,
    offline: true,
  );

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<List<LlmProvider>> providers() async => [?_provider];

  @override
  Future<LlmProvider?> provider(String id) async => _provider;

  LlmProvider? get _provider {
    final installed = _models.installedChats.value;
    if (installed.isEmpty) return null;
    final selected = MoodiaryKVs.localChatModel.get();
    return LlmProvider(
      id: localProviderId,
      name: l10n.assistant.localModels,
      type: 'local',
      baseUrl: '',
      defaultModel: installed.contains(selected) ? selected! : installed.first,
      createdAt: DateTime.utc(1970),
      sortOrder: -1,
      models: installed,
      toolCall: true,
      reasoning: true,
    );
  }

  @override
  bool offers(LlmProvider provider, String model) =>
      provider.models.contains(model);

  @override
  Future<bool> ready(LlmProvider provider, String model) async =>
      offers(provider, model);

  @override
  void warmUp(LlmProvider provider, String model) {
    if (offers(provider, model)) _models.warmUpChat(model);
  }

  @override
  String get notReadyMessage => l10n.assistant.localUnavailable;

  @override
  String? get modelMissingMessage => l10n.assistant.localModelMissing;

  @override
  List<ModelOption> options(LlmProvider provider) => [
    for (final id in provider.models)
      ModelOption(
        id: id,
        label: id,
        preset: null,
        levels: const [reasoningOnValue],
        size: switch (ModelRole.forModel(id)) {
          final role? => modelSize(_models.size(role)),
          null => null,
        },
      ),
  ];

  @override
  AssistantModel describe(LlmProvider provider, String model) => (
    id: model,
    preset: null,
    levels: const [reasoningOnValue],
    contextLimit: _models.contextTokensFor(model),
    tools: true,
    images: false,
    missing: !offers(provider, model),
    catalogMissing: false,
  );

  static String _localDate(DateTime time) {
    final local = time.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }

  FutureOr<String> _sessionContextFor(
    List<AssistantMessage> history, {
    required bool tools,
    required bool memory,
    AssistantTurnRequest? request,
  }) {
    final current = now();
    final key = history.isEmpty
        ? ''
        : '${_localDate(current)}|$tools|$memory|${history.first.content}';
    final cached = _sessionContext;
    final hit =
        key.isNotEmpty &&
        cached != null &&
        cached.key == key &&
        (request == null ||
            (history.length > 1 &&
                cached.semanticSearch == request.semanticSearch));
    if (hit) return cached.context;
    if (request == null) return '';
    return () async {
      final priors = tools ? await loadPriors?.call() : null;
      final context = buildLocalTurnContext(
        now: current,
        factCount: request.factCount,
        semanticSearch: request.semanticSearch,
        categories: priors?.categories ?? const [],
        tags: priors?.tags ?? const [],
      );
      if (key.isNotEmpty) {
        _sessionContext = (
          key: key,
          semanticSearch: request.semanticSearch,
          context: context,
        );
      }
      return context;
    }();
  }

  @override
  Stream<AssistantStreamEvent> reply(AssistantTurnRequest request) {
    final canRemember = request.tools && request.memory;
    final (:history, :diaryIds) = localHistory(request);
    final wantsThinking = request.level != reasoningOffValue;
    return _chat.chat(
      LocalChatRequest(
        model: request.model,
        systemPrompt: buildLocalSystemPrompt(
          memory: canRemember,
          notes: request.notes,
          mode: request.mode,
        ),
        systemContext: _sessionContextFor(
          history,
          tools: request.tools,
          memory: canRemember,
          request: request,
        ),
        history: history,
        diaryIds: diaryIds,
        contextTokens: _models.contextTokensFor(request.model),
        tools: request.tools
            ? localTools(memory: canRemember)
            : const <ChatRow>[],
        // Asked to continue, the 9B model reasons until it runs out of tokens.
        thinking: !request.continuing && wantsThinking,
        systemThinking: wantsThinking,
        toolGate: request.toolGate,
        control: request.control,
      ),
    );
  }

  @override
  Stream<AssistantStreamEvent> complete(AssistantTask task) {
    final contextTokens = _models.contextTokensFor(task.model);
    final chat = task.chat;
    if (chat == null) {
      return _chat.chat(
        LocalChatRequest(
          model: task.model,
          systemPrompt: task.systemPrompt,
          history: task.history,
          contextTokens: contextTokens,
          maxTokens: task.maxTokens,
          thinking: false,
          background: true,
          allowTrim: false,
        ),
      );
    }
    final canRemember = chat.tools && chat.memory;
    final (:history, :diaryIds) = localHistoryOf(
      summary: chat.summary,
      turns: chat.history,
      memory: canRemember,
    );
    return _chat.chat(
      LocalChatRequest(
        model: task.model,
        systemPrompt: buildLocalSystemPrompt(
          memory: canRemember,
          notes: chat.notes,
          mode: chat.mode,
        ),
        systemContext: _sessionContextFor(
          history,
          tools: chat.tools,
          memory: canRemember,
        ),
        context: task.systemPrompt,
        history: [...history, ...task.history],
        diaryIds: diaryIds,
        contextTokens: contextTokens,
        maxTokens: task.maxTokens,
        tools: chat.tools ? localTools(memory: canRemember) : const [],
        thinking: false,
        systemThinking: chat.level != reasoningOffValue,
        background: true,
      ),
    );
  }
}
