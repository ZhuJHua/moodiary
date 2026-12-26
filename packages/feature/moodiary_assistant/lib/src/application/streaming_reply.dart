import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/application/chat_items.dart';
import 'package:moodiary_assistant/src/data/assistant_tools.dart';
import 'package:moodiary_models/moodiary_models.dart';

class StreamingReply {
  StreamingReply(this.turn, this._publish);
  AssistantTurn turn;
  final void Function(AssistantTurn) _publish;
  bool truncated = false;
  DateTime? _reasoningStart;
  String _streamingReasoning = '';
  int _thinkingMillis = 0;
  bool _thinkingActive = false;

  void add(AssistantStreamEvent event) {
    switch (event) {
      case AssistantPreparing():
        final doneTools = turn.toolCalls.any((c) => !c.done)
            ? turn.toolCalls.where((c) => c.done).toList()
            : null;
        _update(
          turn.copyWith(
            toolCalls: doneTools,
            preparing: (
              loading: event.loading,
              percent: (event.fraction * 100).round(),
            ),
          ),
        );
      case AssistantTextDelta(:final text):
        appendDelta(text);
      case AssistantReasoningDelta(:final text):
        _appendReasoning(text);
      case AssistantToolCallEvent():
        _freezeThinkingOnTool();
      case AssistantToolStartedEvent(
        :final callId,
        :final name,
        :final argsJson,
      ):
        _applyToolStarted(callId, name, argsJson);
      case AssistantToolFinishedEvent(:final callId, :final result):
        _applyToolFinished(callId, result);
      case AssistantUsageEvent(:final inputTokens, :final outputTokens):
        _applyUsage(inputTokens, outputTokens);
      case AssistantTurnEvent():
        _applyTurn(event);
      case AssistantTurnDiscardedEvent(:final keepsReasoning):
        _discardTurn(keepsReasoning);
    }
  }

  void _update(AssistantTurn next) {
    turn = next;
    _publish(next);
  }

  void _applyTurn(AssistantTurnEvent event) {
    truncated = event.finishReason == 'length';
    if (event.inputTokens > 0) {
      _update(turn.copyWith(inputTokens: event.inputTokens));
    }
  }

  void _discardTurn(bool keepsReasoning) {
    final cur = turn;
    final doneTools = cur.toolCalls.where((c) => c.done).toList();
    _streamingReasoning = '';
    if (keepsReasoning) {
      _syncReasoning(
        cur.copyWith(text: '', toolCalls: doneTools, preparing: null),
      );
      return;
    }
    _freezeThinkingTimer();
    _update(
      cur.copyWith(
        text: '',
        reasoning: '',
        toolCalls: doneTools,
        thinkingActive: false,
        preparing: null,
      ),
    );
  }

  void appendDelta(String delta) {
    if (delta.isEmpty) return;
    _freezeThinkingTimer();
    final cur = turn;
    _syncReasoning(cur.copyWith(text: cur.text + delta, preparing: null));
  }

  void _appendReasoning(String delta) {
    if (delta.isEmpty) return;
    final cur = turn;
    _reasoningStart ??= DateTime.timestamp();
    _thinkingActive = true;
    _streamingReasoning += delta;
    _syncReasoning(cur.copyWith(preparing: null));
  }

  void _applyToolStarted(String callId, String name, String argsJson) {
    final cur = turn;
    final index = cur.toolCalls.indexWhere((c) => c.callId == callId);
    if (index != -1) {
      final existing = cur.toolCalls[index];
      if (existing.argsJson == argsJson && cur.preparing == null) return;
      final updated = [...cur.toolCalls];
      updated[index] = existing.copyWith(argsJson: argsJson);
      _update(cur.copyWith(toolCalls: updated, preparing: null));
      return;
    }
    final next = cur.copyWith(
      toolCalls: [
        ...cur.toolCalls,
        AssistantToolCall(callId: callId, name: name, argsJson: argsJson),
      ],
      preparing: null,
    );
    _update(next);
  }

  void _applyToolFinished(String callId, String result) {
    final cur = turn;
    final index = cur.toolCalls.indexWhere((c) => c.callId == callId);
    if (index == -1) return;
    final updated = [...cur.toolCalls];
    updated[index] = updated[index].copyWith(result: result, done: true);
    AssistantToolRegistry.prepare(updated[index]);
    final next = cur.copyWith(toolCalls: updated);
    _update(next);
  }

  void _applyUsage(int inputTokens, int outputTokens) {
    final cur = turn;
    if (inputTokens <= 0 && outputTokens <= 0) return;
    _update(
      cur.copyWith(
        inputTokens: cur.inputTokens > 0 ? cur.inputTokens : inputTokens,
        outputTokens: outputTokens,
      ),
    );
  }

  void _freezeThinkingOnTool() {
    if (!_thinkingActive && turn.preparing == null) return;
    _freezeThinkingTimer();
    _syncReasoning(turn.copyWith(preparing: null));
  }

  void _freezeThinkingTimer() {
    if (!_thinkingActive) return;
    _thinkingActive = false;
    final start = _reasoningStart;
    if (start != null) {
      _thinkingMillis += DateTime.timestamp().difference(start).inMilliseconds;
      _reasoningStart = null;
    }
  }

  int _liveThinkingMillis() {
    final start = _reasoningStart;
    if (_thinkingActive && start != null) {
      return _thinkingMillis +
          DateTime.timestamp().difference(start).inMilliseconds;
    }
    return _thinkingMillis;
  }

  void _syncReasoning(AssistantTurn message) {
    var next = message;
    if (_streamingReasoning.isNotEmpty) {
      next = next.copyWith(
        reasoning: _streamingReasoning,
        thinkingMillis: _liveThinkingMillis(),
        thinkingActive: _thinkingActive,
      );
    }

    _update(next);
  }
}
