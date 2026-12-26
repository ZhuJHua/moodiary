import 'attached_text_file.dart';

enum AssistantRole { user, assistant }

enum AssistantPermissionMode {
  confirm('confirm'),
  auto('auto'),
  full('full');

  final String id;

  const AssistantPermissionMode(this.id);

  static AssistantPermissionMode fromId(String? id) =>
      values.firstWhere((m) => m.id == id, orElse: () => confirm);

  bool get confirmsWrites => this != full;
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

  const factory AssistantStreamEvent.tool() = AssistantToolCallEvent;

  const factory AssistantStreamEvent.toolStarted({
    required String callId,
    required String name,
    required String argsJson,
  }) = AssistantToolStartedEvent;

  const factory AssistantStreamEvent.toolFinished({
    required String callId,
    required String result,
  }) = AssistantToolFinishedEvent;

  const factory AssistantStreamEvent.usage(int inputTokens, int outputTokens) =
      AssistantUsageEvent;

  const factory AssistantStreamEvent.turn({
    required String finishReason,
    required int inputTokens,
  }) = AssistantTurnEvent;

  const factory AssistantStreamEvent.turnDiscarded({bool keepsReasoning}) =
      AssistantTurnDiscardedEvent;
}

final class AssistantPreparing extends AssistantStreamEvent {
  const AssistantPreparing(this.fraction, {this.loading = false});
  final bool loading;
  final double fraction;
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
  const AssistantToolCallEvent();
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

  const AssistantUsageEvent(this.inputTokens, this.outputTokens);
}

final class AssistantTurnEvent extends AssistantStreamEvent {
  final String finishReason;
  final int inputTokens;

  const AssistantTurnEvent({
    required this.finishReason,
    required this.inputTokens,
  });
}

final class AssistantTurnDiscardedEvent extends AssistantStreamEvent {
  final bool keepsReasoning;

  const AssistantTurnDiscardedEvent({this.keepsReasoning = true});
}

class AssistantMessage {
  final AssistantRole role;
  final String content;

  final String? imagePath;

  /// The files that [content] quotes with [attachedFileForModel], so that a
  /// backend can shorten them.
  final List<AttachedTextFile> files;

  const AssistantMessage(
    this.role,
    this.content, {
    this.imagePath,
    this.files = const [],
  });

  const AssistantMessage.user(
    this.content, {
    this.imagePath,
    this.files = const [],
  }) : role = .user;

  const AssistantMessage.assistant(this.content)
    : role = .assistant,
      imagePath = null,
      files = const [];
}

class AssistantNotConfiguredException implements Exception {
  const AssistantNotConfiguredException();

  @override
  String toString() => 'AssistantNotConfiguredException';
}

class AssistantCancelledException implements Exception {
  const AssistantCancelledException();
}

class AssistantTurnControl {
  bool stopped = false;

  /// True while a tool saves a change. Stop waits for it to finish.
  bool writing = false;

  void Function()? cancel;

  void stop() {
    stopped = true;
    cancel?.call();
  }
}

const String assistantToolSkippedPrefix = 'Skipped:';

String assistantToolSkippedResult(String tool) =>
    '$assistantToolSkippedPrefix the user declined $tool. Do not retry it; '
    'ask the user what they want instead.';
