import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/data/impl/cloud_prompt.dart';

void main() {
  test('the prompt offers memory and approval rules only when they apply', () {
    final on = buildCloudSystemPrompt(tools: true, memory: true);
    expect(on, contains('recall_memory'));
    expect(on, isNot(contains(assistantToolSkippedPrefix)));

    final off = buildCloudSystemPrompt(
      tools: true,
      memory: false,
      notes: ' Be brief. ',
      confirmsWrites: true,
    );
    expect(off, isNot(contains('recall_memory')));
    expect(off, contains(assistantToolSkippedPrefix));
    expect(off, endsWith('Be brief.'));
  });

  test('the turn context reports facts only with memory on', () {
    String build(int? facts) => buildCloudTurnContext(
      now: DateTime(2026, 9, 13, 14, 5),
      factCount: facts,
      semanticSearch: true,
    );
    expect(build(23), contains('Saved facts: 23 · semantic diary search: on'));
    expect(build(null), endsWith('2026-09-13 14:05 (Sunday).'));
  });
}
