import 'package:moodiary_models/moodiary_models.dart';

enum AssistantRole { user, assistant }

enum AssistantReasoningMode {
  off('off'),

  effort('effort'),

  budget('budget');

  final String id;

  const AssistantReasoningMode(this.id);
}

// Newer Claude takes only effort, older only budget_tokens; else a 400.
class AssistantReasoning {
  final AssistantReasoningMode mode;

  final String effort;

  final int budgetTokens;

  const AssistantReasoning.off() : mode = .off, effort = '', budgetTokens = 0;

  const AssistantReasoning.effort(this.effort)
    : mode = .effort,
      budgetTokens = 0;

  const AssistantReasoning.budget(this.budgetTokens)
    : mode = .budget,
      effort = '';
}

typedef AssistantToolGate = Future<bool> Function(
  String callId,
  String name,
  String argsJson,
);

sealed class AssistantStreamEvent {
  const AssistantStreamEvent();

  const factory AssistantStreamEvent.text(String text) = AssistantTextDelta;

  const factory AssistantStreamEvent.reasoning(String text) =
      AssistantReasoningDelta;

  const factory AssistantStreamEvent.tool(String name) = AssistantToolCallEvent;

  const factory AssistantStreamEvent.toolStarted({
    required String callId,
    required String name,
    required String argsJson,
  }) = AssistantToolStartedEvent;

  const factory AssistantStreamEvent.toolFinished({
    required String callId,
    required String result,
  }) = AssistantToolFinishedEvent;

  const factory AssistantStreamEvent.usage(
    int inputTokens,
    int outputTokens, {
    int cachedInputTokens,
    int cacheWriteTokens,
  }) = AssistantUsageEvent;

  const factory AssistantStreamEvent.turn({
    required int turn,
    required String finishReason,
    required int inputTokens,
    required int outputTokens,
    required int cachedInputTokens,
  }) = AssistantTurnEvent;

  const factory AssistantStreamEvent.turnDiscarded(int turn) =
      AssistantTurnDiscardedEvent;
}

final class AssistantTextDelta extends AssistantStreamEvent {
  final String text;

  const AssistantTextDelta(this.text);
}

final class AssistantReasoningDelta extends AssistantStreamEvent {
  final String text;

  const AssistantReasoningDelta(this.text);
}

final class AssistantToolCallEvent extends AssistantStreamEvent {
  final String name;

  const AssistantToolCallEvent(this.name);
}

final class AssistantToolStartedEvent extends AssistantStreamEvent {
  final String callId;
  final String name;
  final String argsJson;

  const AssistantToolStartedEvent({
    required this.callId,
    required this.name,
    required this.argsJson,
  });
}

final class AssistantToolFinishedEvent extends AssistantStreamEvent {
  final String callId;
  final String result;

  const AssistantToolFinishedEvent({
    required this.callId,
    required this.result,
  });
}

final class AssistantUsageEvent extends AssistantStreamEvent {
  final int inputTokens;
  final int outputTokens;
  final int cachedInputTokens;
  final int cacheWriteTokens;

  const AssistantUsageEvent(
    this.inputTokens,
    this.outputTokens, {
    this.cachedInputTokens = 0,
    this.cacheWriteTokens = 0,
  });
}

final class AssistantTurnEvent extends AssistantStreamEvent {
  final int turn;
  final String finishReason;
  final int inputTokens;
  final int outputTokens;
  final int cachedInputTokens;

  const AssistantTurnEvent({
    required this.turn,
    required this.finishReason,
    required this.inputTokens,
    required this.outputTokens,
    required this.cachedInputTokens,
  });
}

final class AssistantTurnDiscardedEvent extends AssistantStreamEvent {
  final int turn;

  const AssistantTurnDiscardedEvent(this.turn);
}

class AssistantMessage {
  final AssistantRole role;
  final String content;

  final String? imagePath;

  const AssistantMessage(this.role, this.content, {this.imagePath});

  const AssistantMessage.user(this.content, {this.imagePath}) : role = .user;

  const AssistantMessage.assistant(this.content)
    : role = .assistant,
      imagePath = null;
}

class AssistantNotConfiguredException implements Exception {
  const AssistantNotConfiguredException();

  @override
  String toString() => 'AssistantNotConfiguredException';
}

class AssistantChatRequest {
  final AssistantProviderType type;

  final String baseUrl;

  final String apiKey;

  final String model;

  final String systemPrompt;

  final String volatilePrefix;

  final int maxTokens;

  final List<AssistantMessage> history;

  final AssistantReasoning reasoning;

  final bool tools;

  final List<String>? allowedTools;

  final AssistantToolGate? toolGate;

  const AssistantChatRequest({
    required this.type,
    required this.baseUrl,
    required this.apiKey,
    required this.model,
    required this.systemPrompt,
    this.volatilePrefix = '',
    required this.maxTokens,
    required this.history,
    this.reasoning = const AssistantReasoning.off(),
    this.tools = true,
    this.allowedTools,
    this.toolGate,
  });
}

abstract class AssistantService {
  Stream<AssistantStreamEvent> chat(AssistantChatRequest request);
}
