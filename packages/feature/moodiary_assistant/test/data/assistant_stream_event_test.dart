import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_assistant/moodiary_assistant.dart';

void main() {
  group('AssistantStreamEvent', () {
    test(
      'retains identity equality so duplicate text deltas stay distinct',
      () {
        // Non-const runtime strings mirror real streamed deltas.
        final chunk = String.fromCharCodes('hi'.codeUnits);
        final first = AssistantStreamEvent.text(chunk);
        final second = AssistantStreamEvent.text(chunk);

        expect(first, isA<AssistantTextDelta>());
        expect(second, isA<AssistantTextDelta>());
        expect(first, isNot(equals(second)));
      },
    );

    test('covers all 8 sealed variants with typed payloads', () {
      const events = <AssistantStreamEvent>[
        AssistantStreamEvent.text('hello'),
        AssistantStreamEvent.reasoning('thinking'),
        AssistantStreamEvent.tool('search'),
        AssistantStreamEvent.toolStarted(
          callId: 'c1',
          name: 'search',
          argsJson: '{"q":"diary"}',
        ),
        AssistantStreamEvent.toolFinished(callId: 'c1', result: 'ok'),
        AssistantStreamEvent.usage(
          10,
          20,
          cachedInputTokens: 3,
          cacheWriteTokens: 4,
        ),
        AssistantStreamEvent.turn(
          turn: 1,
          finishReason: 'stop',
          inputTokens: 10,
          outputTokens: 20,
          cachedInputTokens: 3,
        ),
        AssistantStreamEvent.turnDiscarded(2),
      ];

      final tags = [
        for (final event in events)
          switch (event) {
            AssistantTextDelta(:final text) => 'text:$text',
            AssistantReasoningDelta(:final text) => 'reasoning:$text',
            AssistantToolCallEvent(:final name) => 'tool:$name',
            AssistantToolStartedEvent(
              :final callId,
              :final name,
              :final argsJson,
            ) =>
              'started:$callId:$name:$argsJson',
            AssistantToolFinishedEvent(:final callId, :final result) =>
              'finished:$callId:$result',
            AssistantUsageEvent(
              :final inputTokens,
              :final outputTokens,
              :final cachedInputTokens,
              :final cacheWriteTokens,
            ) =>
              'usage:$inputTokens/$outputTokens/$cachedInputTokens/$cacheWriteTokens',
            AssistantTurnEvent(
              :final turn,
              :final finishReason,
              :final inputTokens,
              :final outputTokens,
              :final cachedInputTokens,
            ) =>
              'turn:$turn:$finishReason:$inputTokens/$outputTokens/$cachedInputTokens',
            AssistantTurnDiscardedEvent(:final turn) => 'discarded:$turn',
          },
      ];

      expect(tags, [
        'text:hello',
        'reasoning:thinking',
        'tool:search',
        'started:c1:search:{"q":"diary"}',
        'finished:c1:ok',
        'usage:10/20/3/4',
        'turn:1:stop:10/20/3',
        'discarded:2',
      ]);
    });
  });
}
