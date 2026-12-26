import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_models/moodiary_models.dart';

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
