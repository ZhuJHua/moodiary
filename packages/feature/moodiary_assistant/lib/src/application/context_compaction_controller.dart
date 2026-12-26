import 'dart:async';

import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_models/moodiary_models.dart';

typedef CompactionMessage = ({String id, bool fromUser, String text});

class ContextCompactionController {
  final Set<String> _inFlight = <String>{};
  final _active = <StreamIterator<AssistantStreamEvent>>{};

  void cancel() {
    for (final stream in _active) {
      unawaited(stream.cancel());
    }
    _active.clear();
  }

  Future<ChatSession?> maybeCompact({
    required ChatSession session,
    required List<CompactionMessage> orderedMessages,
    required int lastInputTokens,
    required int contextLimit,
    required AssistantBackend backend,
    required LlmProvider provider,
    required String model,
    bool force = false,
  }) async {
    if (_inFlight.contains(session.id)) return null;

    if (!force &&
        lastInputTokens <
            _budget(contextLimit) * assistantCompactionTriggerRatio) {
      return null;
    }
    final toSummarize = _pending(
      session,
      orderedMessages,
      lastInputTokens,
      contextLimit,
    );
    if (toSummarize.isEmpty) return null;

    _inFlight.add(session.id);
    try {
      final summary = await _summarize(
        backend: backend,
        provider: provider,
        model: model,
        priorSummary: session.compactedSummary,
        messages: toSummarize,
      );
      if (summary == null || summary.trim().isEmpty) return null;
      return session.copyWith(
        compactedSummary: summary.trim(),
        compactedUpToMessageId: toSummarize.last.id,
        compactedAt: .timestamp(),
        compactedInputTokensAtTrigger: lastInputTokens,
      );
    } catch (_) {
      return null;
    } finally {
      _inFlight.remove(session.id);
    }
  }

  bool hasPending({
    required ChatSession session,
    required List<CompactionMessage> orderedMessages,
    required int lastInputTokens,
    required int contextLimit,
  }) => _pending(
    session,
    orderedMessages,
    lastInputTokens,
    contextLimit,
  ).isNotEmpty;

  static int _budget(int contextLimit) =>
      contextLimit > 0 ? contextLimit : assistantDefaultContextBudget;

  List<CompactionMessage> _pending(
    ChatSession session,
    List<CompactionMessage> orderedMessages,
    int inputTokens,
    int contextLimit,
  ) {
    final open = orderedMessages.sublist(
      orderedMessages.indexWhere(
            (m) => m.id == session.compactedUpToMessageId,
          ) +
          1,
    );
    // Text length stands in for each message's share of the prompt.
    final total = open.fold(0, (length, m) => length + m.text.length);
    final keep = _budget(contextLimit) * assistantCompactionTailRatio;
    var tail = 0, length = 0;
    for (final m in open.reversed.take(assistantCompactionTailMessages)) {
      length += m.text.length;
      if (tail >= assistantCompactionMinTailMessages &&
          length * inputTokens > total * keep) {
        break;
      }
      tail++;
    }
    return open.sublist(0, open.length - tail);
  }

  Future<String?> _summarize({
    required AssistantBackend backend,
    required LlmProvider provider,
    required String model,
    required String? priorSummary,
    required List<CompactionMessage> messages,
  }) async {
    final history = <AssistantMessage>[];
    if (priorSummary != null && priorSummary.trim().isNotEmpty) {
      history
        ..add(.user('[Earlier summary]\n${priorSummary.trim()}'))
        ..add(const .assistant('OK.'));
    }
    for (final m in messages) {
      history.add(m.fromUser ? .user(m.text) : .assistant(m.text));
    }
    history.add(
      const .user(
        'Summarize the conversation above following your instructions.',
      ),
    );

    final buffer = StringBuffer();
    final stream = StreamIterator(
      backend.complete((
        provider: provider,
        model: model,
        systemPrompt: buildCompactionSystemPrompt(),
        history: history,
        maxTokens: assistantCompactionSummaryMaxTokens,
        chat: null,
      )),
    );
    _active.add(stream);
    try {
      while (await stream.moveNext()) {
        if (stream.current case AssistantTextDelta(:final text)) {
          buffer.write(text);
        }
      }
      return _active.contains(stream) ? buffer.toString() : null;
    } finally {
      _active.remove(stream);
    }
  }
}
