import 'package:moodiary_assistant/src/application/chat_items.dart';
import 'package:moodiary_assistant/src/data/assistant.dart';
import 'package:moodiary_assistant/src/data/assistant_tools.dart';
import 'package:moodiary_models/moodiary_models.dart';

class StreamingReply {
  StreamingReply(this.turn, this._publish);
  AssistantTurn turn;
  final void Function(AssistantTurn) _publish;
  int inputTokens = 0;
  bool truncated = false;
  DateTime? _reasoningStart;
  String _streamingReasoning = '';
  int _thinkingMillis = 0;
  bool _thinkingActive = false;

  void add(AssistantStreamEvent event) {
    switch (event) {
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
      case AssistantTurnDiscardedEvent():
        _discardTurn();
    }
  }

  void _update(AssistantTurn next) {
    turn = next;
    _publish(next);
  }

  void _applyTurn(AssistantTurnEvent event) {
    truncated = event.finishReason == 'length';
    if (event.inputTokens > 0) inputTokens = event.inputTokens;
  }

  void _discardTurn() {
    final cur = turn;
    _streamingReasoning = '';
    _syncReasoning(cur.copyWith(text: ''));
  }

  void appendDelta(String delta) {
    if (delta.isEmpty) return;
    _freezeThinkingTimer();
    final cur = turn;
    _syncReasoning(cur.copyWith(text: cur.text + delta));
  }

  void _appendReasoning(String delta) {
    if (delta.isEmpty) return;
    final cur = turn;
    _reasoningStart ??= DateTime.timestamp();
    _thinkingActive = true;
    _streamingReasoning += delta;
    _syncReasoning(cur);
  }

  void _applyToolStarted(String callId, String name, String argsJson) {
    final cur = turn;
    if (cur.toolCalls.any((c) => c.callId == callId)) return;
    final next = cur.copyWith(
      toolCalls: [
        ...cur.toolCalls,
        AssistantToolCall(callId: callId, name: name, argsJson: argsJson),
      ],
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
    final next = cur.copyWith(
      inputTokens: this.inputTokens > 0 ? this.inputTokens : inputTokens,
      outputTokens: outputTokens,
    );
    _update(next);
  }

  void _freezeThinkingOnTool() {
    if (!_thinkingActive) return;
    _freezeThinkingTimer();
    final cur = turn;
    _syncReasoning(cur);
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
