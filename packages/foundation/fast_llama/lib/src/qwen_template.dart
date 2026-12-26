import 'dart:convert';

import 'rust/api/llama.dart';

typedef ChatMap = Map<String, Object?>;

enum QwenTemplate {
  qwen35,
  qwen38,
  qwen4;

  List<PromptPart> render(
    List<ChatMap> messages, {
    List<ChatMap> tools = const [],
    bool thinking = false,
    bool? systemThinking,
  }) {
    final parts = <PromptPart>[];
    void tag(String text) => parts.add(PromptPart(text: text, special: true));
    void data(String text) => parts.add(PromptPart(text: text, special: false));
    final four = this == qwen4;
    final dropsPastThinking = this == qwen35;
    final hasSystem = messages.first['role'] == 'system';
    final system = hasSystem
        ? (messages.first['content'] as String).trim()
        : '';
    final rows = hasSystem && !four ? messages.sublist(1) : messages;
    final headerThinking = systemThinking ?? thinking;
    final effort = this == qwen38 && headerThinking;
    if (four || effort || tools.isNotEmpty || system.isNotEmpty) {
      tag('<|im_start|>system\n');
      if (four) {
        tag('Reasoning effort is set to ${headerThinking ? 'high' : 'off'}.');
      }
      if (effort) tag(_effort);
      if (tools.isNotEmpty) {
        if (effort || four) tag('\n\n');
        tag(four ? _tools4 : _tools3);
        for (final tool in tools) {
          tag('\n');
          data(_json(tool));
        }
        tag(four ? _format4 : _format3);
      }
      if (!four && system.isNotEmpty) {
        if (effort || tools.isNotEmpty) tag('\n\n');
        data(system);
      }
      tag(_end);
    }
    final lastUser = rows.lastIndexWhere((row) => row['role'] == 'user');
    for (final (i, row) in rows.indexed) {
      var text = row['content'] as String;
      if (!four) text = text.trim();
      switch (row['role']) {
        case 'system' || 'user':
          tag('<|im_start|>${row['role']}\n');
          data(text);
          tag(_end);
        case 'assistant':
          tag('<|im_start|>assistant\n');
          text = text.trim();
          if (!dropsPastThinking || i > lastUser) {
            tag(four ? '<think>' : '<think>\n');
            data((row['reasoning_content'] as String? ?? '').trim());
            tag(four ? '</think>' : '\n</think>\n\n');
          }
          data(text);
          final calls = (row['tool_calls'] as List? ?? const [])
              .cast<ChatMap>();
          for (final (index, call) in calls.indexed) {
            if (!four) {
              if (index > 0) {
                tag('\n');
              } else if (text.trim().isNotEmpty) {
                tag('\n\n');
              }
            }
            tag('<tool_call>\n<function=');
            data(call['name'] as String);
            tag('>\n');
            for (final e in (call['arguments'] as ChatMap).entries) {
              tag('<parameter=');
              data(e.key);
              tag('>\n');
              data(switch (e.value) {
                final String s => s,
                final value => _json(value),
              });
              tag('\n</parameter>\n');
            }
            tag('</function>\n</tool_call>');
          }
          tag(_end);
        case 'tool':
          if (four) {
            tag('<|im_start|>tool\n');
            data(text);
            tag('\n$_end');
          } else {
            if (i > 0 && rows[i - 1]['role'] != 'tool') tag('<|im_start|>user');
            tag('\n<tool_response>\n');
            data(text);
            tag('\n</tool_response>');
            if (i + 1 == rows.length || rows[i + 1]['role'] != 'tool') {
              tag(_end);
            }
          }
        default:
          throw ArgumentError('Unexpected chat role');
      }
    }
    tag('<|im_start|>assistant\n');
    tag(four ? '<think>' : '<think>\n');
    if (!thinking) tag(four ? '</think>' : '\n</think>\n\n');
    return parts;
  }
}

String _json(Object? value) => switch (value) {
  Map m =>
    '{${m.entries.map((e) => '${jsonEncode(e.key)}: ${_json(e.value)}').join(', ')}}',
  List l => '[${l.map(_json).join(', ')}]',
  _ => jsonEncode(value),
};

const _end = '<|im_end|>\n';
const _effort =
    '''Reasoning effort is set to xhigh. Please think carefully through the task, validate key assumptions, consider plausible alternatives, and prioritize correctness, consistency, and clarity in the final answer.''';
const _tools3 = '''# Tools

You have access to the following functions:

<tools>''';
const _format3 = '''

</tools>

If you choose to call a function ONLY reply in the following format with NO suffix:

<tool_call>
<function=example_function_name>
<parameter=example_parameter_1>
value_1
</parameter>
<parameter=example_parameter_2>
This is the value for the second parameter
that can span
multiple lines
</parameter>
</function>
</tool_call>

<IMPORTANT>
Reminder:
- Function calls MUST follow the specified format: an inner <function=...></function> block must be nested within <tool_call></tool_call> XML tags
- Required parameters MUST be specified
- You may provide optional reasoning for your function call in natural language BEFORE the function call, but NOT after
- If there is no function call available, answer the question like normal with your current knowledge and do not tell the user about function calls
</IMPORTANT>''';
const _tools4 = '''# Tools

You may call one or more functions to assist with the user query.

You are provided with function signatures within <tools></tools> XML tags:
<tools>''';
const _format4 = '''

</tools>

If you choose to call a function, use exactly this format:
<tool_call>
<function={function-name}>
<parameter={parameter-name}>
{parameter-value}
</parameter>
</function>
</tool_call>''';
