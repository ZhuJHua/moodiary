import 'package:moodiary_models/moodiary_models.dart';

import 'assistant.dart';
import 'attached_text_file.dart';

const String reasoningOffValue = 'none';

/// The single level of a model whose reasoning can only be switched on or off.
const String reasoningOnValue = 'thinking';

const String assistantImagePlaceholder = '[image]';

class ModelOption {
  final String id;

  final String label;

  final LlmModelPreset? preset;

  final List<String> levels;

  final String? size;

  const ModelOption({
    required this.id,
    required this.label,
    required this.preset,
    required this.levels,
    this.size,
  });

  bool get deprecated => preset?.deprecated ?? false;
}

typedef AssistantModel = ({
  String id,
  LlmModelPreset? preset,
  List<String> levels,
  int contextLimit,
  bool tools,
  bool images,
  bool missing,
  bool catalogMissing,
});

class AssistantTraits {
  const AssistantTraits({
    this.keepsChats = false,
    this.confirmsMemory = false,
    this.keepsToolResults = false,
    this.serial = false,
    this.images = true,
    this.offline = false,
  });

  /// Its chats never move to another backend.
  final bool keepsChats;

  /// Saving a memory needs approval in every mode except full access.
  final bool confirmsMemory;

  /// A reply that only ran tools stays, and regenerating it writes a new
  /// answer without repeating a saved change.
  final bool keepsToolResults;

  /// Runs one request at a time: titles wait for the reply, and a new turn
  /// cancels background work.
  final bool serial;

  /// Accepts images and loads the ones its replies link to.
  final bool images;

  /// Inference runs locally on this device without sending data to third parties.
  final bool offline;
}

typedef AssistantToolRecord = ({
  AssistantToolCall call,
  String summary,
  List<String> diaryIds,
});

/// One message, before the backend words it for its model.
typedef AssistantHistoryTurn = ({
  bool fromUser,
  DateTime? sentAt,
  String text,
  List<AttachedTextFile> files,
  String? citedDiaryId,
  String? imagePath,
  List<AssistantToolRecord> tools,
});

class AssistantTurnRequest {
  const AssistantTurnRequest({
    required this.provider,
    required this.model,
    required this.level,
    required this.history,
    required this.tools,
    required this.memory,
    required this.factCount,
    required this.semanticSearch,
    required this.notes,
    required this.mode,
    required this.toolGate,
    required this.control,
    this.continuing = false,
    this.summary = '',
  });

  final LlmProvider provider;
  final String model;
  final String? level;

  /// What was compacted before [history].
  final String summary;
  final List<AssistantHistoryTurn> history;

  /// Picks up the last reply instead of answering a new message.
  final bool continuing;

  final bool tools;

  /// The user's setting. A turn without [tools] cannot use memory either way.
  final bool memory;

  /// Null when this turn cannot use memory.
  final int? factCount;
  final bool semanticSearch;
  final String notes;
  final AssistantPermissionMode mode;
  final AssistantToolGate toolGate;
  final AssistantTurnControl control;
}

class AssistantChatContext {
  const AssistantChatContext({
    required this.history,
    this.summary = '',
    this.level,
    this.tools = true,
    this.memory = true,
    this.notes = '',
    this.mode = AssistantPermissionMode.confirm,
  });

  final String summary;
  final List<AssistantHistoryTurn> history;
  final String? level;
  final bool tools;
  final bool memory;
  final String notes;
  final AssistantPermissionMode mode;
}

/// Titles and summaries: no tools, no reasoning. With [chat] the backend may
/// append the task after the chat's own prompt and turns to keep its cache.
typedef AssistantTask = ({
  LlmProvider provider,
  String model,
  String systemPrompt,
  List<AssistantMessage> history,
  int maxTokens,
  AssistantChatContext? chat,
});

/// Owns the prompt, limits and history wording for one kind of provider.
abstract interface class AssistantBackend {
  AssistantTraits get traits;

  Stream<void> get changes;

  Future<List<LlmProvider>> providers();

  Future<LlmProvider?> provider(String id);

  bool offers(LlmProvider provider, String model);

  Future<bool> ready(LlmProvider provider, String model);

  void warmUp(LlmProvider provider, String model);

  String get notReadyMessage;

  String? get modelMissingMessage;

  List<ModelOption> options(LlmProvider provider);

  AssistantModel describe(LlmProvider provider, String model);

  /// Estimated size of the system prompt and tool schemas, without user notes.
  int systemTokens({required bool tools, required bool memory});

  Stream<AssistantStreamEvent> reply(AssistantTurnRequest request);

  Stream<AssistantStreamEvent> complete(AssistantTask task);
}

/// Puts [summary] first and joins neighbours from the same speaker, which some
/// chat formats reject.
List<AssistantMessage> joinHistory(
  String summary,
  Iterable<AssistantMessage> messages,
) {
  final result = <AssistantMessage>[
    if (summary.isNotEmpty) ...[
      .user('[Summary of earlier conversation]\n$summary'),
      const .assistant('Understood — I have the earlier context.'),
    ],
  ];
  for (final message in messages) {
    if (message.content.isEmpty && message.imagePath == null) continue;
    final last = result.lastOrNull;
    if (last != null &&
        last.role == message.role &&
        last.imagePath == null &&
        message.imagePath == null) {
      result.last = AssistantMessage(
        last.role,
        '${last.content}\n\n${message.content}',
        files: [...last.files, ...message.files],
      );
    } else {
      result.add(message);
    }
  }
  return result;
}

String _two(int n) => n.toString().padLeft(2, '0');

String localDateForModel(DateTime time) =>
    '${time.year}-${_two(time.month)}-${_two(time.day)} '
    '(${_weekdays[time.weekday - 1]})';

String localTimeForModel(DateTime time) =>
    '${time.year}-${_two(time.month)}-${_two(time.day)} '
    '${_two(time.hour)}:${_two(time.minute)} (${_weekdays[time.weekday - 1]})';

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
