import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/application/chat_items.dart';
import 'package:moodiary_assistant/src/application/streaming_reply.dart';

void main() {
  StreamingReply createReply(List<AssistantTurn> published) => StreamingReply(
    AssistantTurn.assistant('', streaming: true),
    published.add,
  );

  test('clears preparing on reasoning, thinking-done tool event, tool start, and text delta', () {
    for (final event in <AssistantStreamEvent>[
      const AssistantStreamEvent.reasoning('plan'),
      const AssistantStreamEvent.tool(),
      const AssistantStreamEvent.toolStarted(
        callId: 'local-1-0',
        name: 'create_diary',
        argsJson: '',
      ),
      const AssistantStreamEvent.text('Hello'),
    ]) {
      final published = <AssistantTurn>[];
      final reply = createReply(published);
      reply.add(const AssistantPreparing(1.0));
      expect(reply.turn.preparing, (loading: false, percent: 100));

      reply.add(event);
      expect(reply.turn.preparing, isNull, reason: 'event=$event');
    }
  });

  test('stops thinkingActive immediately on tool event after reasoning', () {
    final published = <AssistantTurn>[];
    final reply = createReply(published);

    reply
      ..add(const AssistantPreparing(0.8))
      ..add(const AssistantStreamEvent.reasoning('Step 1'));
    expect(reply.turn.preparing, isNull);
    expect(reply.turn.thinkingActive, isTrue);

    reply.add(const AssistantStreamEvent.tool());
    expect(reply.turn.thinkingActive, isFalse);
    expect(reply.turn.reasoning, 'Step 1');
  });

  test('updates drafted tool call argsJson in place when execution starts', () {
    final published = <AssistantTurn>[];
    final reply = createReply(published);

    reply
      ..add(const AssistantPreparing(1.0))
      ..add(
        const AssistantStreamEvent.toolStarted(
          callId: 'local-1-0',
          name: 'create_diary',
          argsJson: '',
        ),
      );
    expect(reply.turn.preparing, isNull);
    expect(reply.turn.toolCalls, hasLength(1));
    expect(reply.turn.toolCalls.single.argsJson, '');
    expect(reply.turn.toolCalls.single.done, isFalse);

    reply.add(
      const AssistantStreamEvent.toolStarted(
        callId: 'local-1-0',
        name: 'create_diary',
        argsJson: '{"content":"Hiking notes"}',
      ),
    );
    expect(reply.turn.toolCalls, hasLength(1));
    expect(reply.turn.toolCalls.single.callId, 'local-1-0');
    expect(reply.turn.toolCalls.single.name, 'create_diary');
    expect(reply.turn.toolCalls.single.argsJson, '{"content":"Hiking notes"}');
    expect(reply.turn.toolCalls.single.done, isFalse);

    reply.add(
      const AssistantStreamEvent.toolFinished(
        callId: 'local-1-0',
        result: '{"results":[{"ok":true}]}',
      ),
    );
    expect(reply.turn.toolCalls.single.done, isTrue);
  });

  test('discardTurn and next-round preparing remove unfinished drafted tool calls while keeping completed ones', () {
    final published = <AssistantTurn>[];
    final reply = createReply(published);

    reply
      ..add(
        const AssistantStreamEvent.toolStarted(
          callId: 'local-1-0',
          name: 'search_diaries',
          argsJson: '{"query":"hike"}',
        ),
      )
      ..add(
        const AssistantStreamEvent.toolFinished(
          callId: 'local-1-0',
          result: '{"entries":[]}',
        ),
      )
      ..add(
        const AssistantStreamEvent.toolStarted(
          callId: 'local-2-0',
          name: 'create_diary',
          argsJson: '',
        ),
      );
    expect(reply.turn.toolCalls, hasLength(2));

    // Discard drops the unfinished draft while preserving the finished tool call.
    reply.add(const AssistantStreamEvent.turnDiscarded(keepsReasoning: false));
    expect(reply.turn.toolCalls.map((c) => c.callId), ['local-1-0']);
    expect(reply.turn.preparing, isNull);

    // Next-round preparing also clears any stale unexecuted draft (e.g. malformed/duplicate).
    reply
      ..add(
        const AssistantStreamEvent.toolStarted(
          callId: 'local-2-1',
          name: 'get_diary',
          argsJson: '',
        ),
      )
      ..add(const AssistantPreparing(0));
    expect(reply.turn.toolCalls.map((c) => c.callId), ['local-1-0']);
    expect(reply.turn.preparing, (loading: false, percent: 0));
  });
}
