import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_local_ai/src/models/chat.dart';
import 'package:moodiary_local_ai/src/models/chat_parser.dart';

void main() {
  const call =
      '<tool_call>\n<function=read>\n<parameter=id>\nd1\n</parameter>\n<parameter=q>\n 一\n二\n</parameter>\n</function>\n</tool_call>';
  const second = '<tool_call><function=stats></function></tool_call>';
  test(
    'every tag boundary, reasoning, multiple calls and partial text',
    () async {
      const input =
          '<think>想<tool_call>test</tool_call></think>x<y$call$second!<thi';
      for (var i = 0; i < input.length; i++) {
        final events = await parseChat(
          Stream.fromIterable([input.substring(0, i), input.substring(i)]),
        ).toList();
        expect(
          events.whereType<ChatReasoning>().map((e) => e.text).join(),
          '想<tool_call>test</tool_call>',
        );
        expect(events.whereType<ChatThinkingDone>(), hasLength(1));
        expect(
          events.whereType<ChatText>().map((e) => e.text).join(),
          'x<y!<thi',
        );
        expect(
          events.whereType<ChatToolDrafting>().map((e) => e.name).toList(),
          ['read', 'stats'],
        );
        final calls = events.whereType<ChatCall>().toList();
        expect(calls.map((c) => c.name), ['read', 'stats']);
        expect(calls.first.arguments, {'id': 'd1', 'q': ' 一\n二'});
        expect(calls.last.arguments, isEmpty);
      }
    },
  );
  test(
    'thinking already started by template emits ChatThinkingDone once',
    () async {
      final events = await parseChat(
        Stream.fromIterable('why</think>yes</think>'.split('')),
        thinking: true,
      ).toList();
      expect(
        events.whereType<ChatReasoning>().map((e) => e.text).join(),
        'why',
      );
      expect(events.whereType<ChatThinkingDone>(), hasLength(1));
      expect(events.whereType<ChatText>().map((e) => e.text).join(), 'yes');
    },
  );
  test(
    'ChatToolDrafting fires before tool arguments finish streaming',
    () async {
      final stream = Stream.fromIterable([
        '<tool_call>\n<function=cre',
        'ate>\n<parameter=content>\n',
        'long diary body...',
        '\n</parameter>\n</function>\n</tool_call>',
      ]);
      final events = await parseChat(stream).toList();
      expect(events, hasLength(2));
      expect(events.first, isA<ChatToolDrafting>());
      expect((events.first as ChatToolDrafting).name, 'create');
      expect(events.last, isA<ChatCall>());
      expect((events.last as ChatCall).name, 'create');
    },
  );
  test('malformed, duplicate and unfinished calls cannot execute', () async {
    for (final (bad, drafted) in [
      ('<tool_call>oops</tool_call>', null),
      (call.replaceFirst('=q>', '=id>'), 'read'),
      (call.replaceFirst('</parameter>', ''), 'read'),
      ('<tool_call><function=x>', 'x'),
    ]) {
      final events = await parseChat(Stream.fromIterable(bad.split('')))
          .toList();
      expect(events.whereType<ChatCall>(), isEmpty);
      expect(events.last, isA<ChatMalformed>());
      expect(events.whereType<ChatToolDrafting>().map((e) => e.name).toList(), [
        ?drafted,
      ]);
    }
  });
}
