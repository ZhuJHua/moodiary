import 'inference_request.dart';

const localContextTokens = 16384;

typedef ChatRow = Map<String, Object?>;

class ChatPrompt {
  const ChatPrompt(
    this.model,
    this.messages,
    this.tools,
    this.thinking, {
    this.systemThinking,
  });
  final String model;
  final List<ChatRow> messages;
  final List<ChatRow> tools;
  final bool thinking;
  final bool? systemThinking;
}

abstract interface class ChatGeneration {
  Future<int> countTokens(ChatPrompt prompt, InferenceRequest request);
  Stream<ChatOutput> generate(
    ChatPrompt prompt,
    InferenceRequest request, {
    required int maxTokens,
  });
}

sealed class ChatOutput {}

final class ChatProgress extends ChatOutput {
  ChatProgress(this.fraction);
  final double fraction;
}

final class ChatReasoning extends ChatOutput {
  ChatReasoning(this.text);
  final String text;
}

final class ChatThinkingDone extends ChatOutput {}

final class ChatText extends ChatOutput {
  ChatText(this.text);
  final String text;
}

final class ChatToolDrafting extends ChatOutput {
  ChatToolDrafting(this.name);
  final String name;
}

/// The caller must validate the strings against its schema before execution.
final class ChatCall extends ChatOutput {
  ChatCall(this.name, this.arguments);
  final String name;
  final Map<String, String> arguments;
}

final class ChatMalformed extends ChatOutput {}

final class ChatUsage extends ChatOutput {
  ChatUsage(this.input, this.output, {this.truncated = false});
  final int input, output;
  final bool truncated;
}
