import 'chat.dart';

/// [thinking] accounts for the opening think tag already in the prompt.
Stream<ChatOutput> parseChat(
  Stream<String> pieces, {
  bool thinking = false,
}) async* {
  const open = '<tool_call>',
      close = '</tool_call>',
      start = '<think>',
      end = '</think>';
  var pending = '';
  var inCall = false;
  var drafted = false;
  ChatOutput content(String s) => thinking ? ChatReasoning(s) : ChatText(s);
  await for (final piece in pieces) {
    pending += piece;
    while (pending.isNotEmpty) {
      if (inCall) {
        if (!drafted) {
          final match = _functionOpen.firstMatch(
            pending.substring(open.length),
          );
          if (match != null) {
            drafted = true;
            yield ChatToolDrafting(match[1]!);
          }
        }
        final i = pending.indexOf(close);
        if (i < 0) break;
        final raw = pending.substring(0, i + close.length);
        yield _parse(pending.substring(open.length, i)) ?? ChatMalformed();
        pending = pending.substring(raw.length);
        inCall = false;
        drafted = false;
        continue;
      }
      final tags = thinking ? [start, end] : [start, end, open];
      final index = pending.indexOf('<');
      if (index < 0) {
        yield content(pending);
        pending = '';
        break;
      }
      if (index > 0) {
        yield content(pending.substring(0, index));
        pending = pending.substring(index);
      }
      if (pending.startsWith(start)) {
        thinking = true;
        pending = pending.substring(start.length);
      } else if (pending.startsWith(end)) {
        if (thinking) {
          thinking = false;
          yield ChatThinkingDone();
        }
        pending = pending.substring(end.length);
      } else if (!thinking && pending.startsWith(open)) {
        inCall = true;
        drafted = false;
      } else if (tags.any((s) => s.startsWith(pending))) {
        break;
      } else {
        yield content('<');
        pending = pending.substring(1);
      }
    }
  }
  if (inCall) {
    yield ChatMalformed();
  } else if (pending.isNotEmpty) {
    yield content(pending);
  }
}

final _functionOpen = RegExp(r'^\s*<function=([\w.:-]+)>');
final _function = RegExp(
  r'^\s*<function=([\w.:-]+)>\s*([\s\S]*?)</function>\s*$',
);
final _parameter = RegExp(
  r'<parameter=([\w.:-]+)>\r?\n?([\s\S]*?)\r?\n?</parameter>\s*',
);
final _nested = RegExp(r'</?(?:tool_call|parameter|function)(?:=|>)');

ChatCall? _parse(String body) {
  final fn = _function.firstMatch(body);
  if (fn == null) return null;
  final input = fn[2]!;
  final args = <String, String>{};
  var i = 0;
  while (i < input.length) {
    final match = _parameter.matchAsPrefix(input, i);
    if (match == null ||
        args.containsKey(match[1]) ||
        _nested.hasMatch(match[2]!)) {
      return null;
    }
    args[match[1]!] = match[2]!;
    i = match.end;
  }
  return ChatCall(fn[1]!, Map.unmodifiable(args));
}
