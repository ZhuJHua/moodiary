import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:fast_llama/fast_llama.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_local_ai/src/assistant/device_assistant.dart';
import 'package:moodiary_local_ai/src/assistant/local_chat.dart';
import 'package:moodiary_local_ai/src/assistant/local_prompt.dart';
import 'package:moodiary_local_ai/src/assistant/local_tools.dart';
import 'package:moodiary_local_ai/src/models/chat.dart';
import 'package:moodiary_local_ai/src/models/inference_request.dart';
import 'package:moodiary_local_ai/src/models/local_models.dart';
import 'package:moodiary_local_ai/src/models/model_store.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_tools/moodiary_tools.dart';

class _Port implements ChatGeneration {
  _Port(this.script, {this.block});
  final List<List<ChatOutput>> script;
  final String? block;
  int Function(ChatPrompt)? measure;
  int countCalls = 0;
  bool truncated = false;
  final limits = <int>[];
  final entered = Completer<void>();
  final resume = Completer<void>();
  final prompts = <ChatPrompt>[];
  late InferenceRequest current;

  Future<void> pause(String stage) async {
    if (stage != block) return;
    entered.complete();
    await resume.future;
  }

  @override
  Future<int> countTokens(ChatPrompt prompt, InferenceRequest request) async {
    countCalls++;
    current = request;
    return measure?.call(prompt) ?? jsonEncode(prompt.messages).length;
  }

  @override
  Stream<ChatOutput> generate(
    ChatPrompt prompt,
    InferenceRequest request, {
    required int maxTokens,
  }) async* {
    current = request;
    limits.add(maxTokens);
    prompts.add(prompt);
    yield ChatProgress(.62);
    yield ChatReasoning('thinking');
    await pause('generation');
    yield* Stream.fromIterable(script.removeAt(0));
    yield ChatUsage(20, 10, truncated: truncated);
  }
}

LocalChatRequest _request({
  AssistantToolGate? gate,
  List<AssistantMessage>? history,
  AssistantTurnControl? control,
}) => LocalChatRequest(
  model: 'test',
  history: history ?? [const AssistantMessage.user('question')],
  systemPrompt: buildLocalSystemPrompt(),
  context: 'Today',
  tools: localTools(),
  toolGate: gate ?? (_, name, _) async => name != 'create_diary',
  control: control,
);

void main() {
  final search = ChatCall('search_diaries', {});
  final create = ChatCall('create', {'content': 'test'});
  final answer = ChatText('done');
  final executed = <String>[];
  LocalChatService service(_Port port, {String content = '{}'}) {
    executed.clear();
    return LocalChatService(
      () => port,
      (name, args, ids, _) async => (
        arguments: args,
        run: () async {
          executed.add(name);
          await port.pause('tool');
          return (content: content, record: '{}', diaries: <String>[]);
        },
      ),
      ValueNotifier(['test']),
    );
  }

  test(
    'duplicate calls stop after two empty rounds and a discarded attempt',
    () async {
      final port = _Port([
        [search],
        [search],
        [search],
        [answer],
      ]);
      final events = await service(port).chat(_request()).toList();
      expect(executed, ['search_diaries']);
      expect(port.prompts[2].messages.last['content'], contains('Answer now'));
      expect(port.prompts.last.tools, isEmpty);
      expect(events.whereType<AssistantTurnDiscardedEvent>(), hasLength(1));
      expect(events.whereType<AssistantTextDelta>().single.text, 'done');
      expect(events.whereType<AssistantUsageEvent>().single.outputTokens, 40);
      expect(
        events.whereType<AssistantPreparing>().any((e) => e.fraction == .62),
        isTrue,
      );
    },
  );

  test('round six ends even a productive search within eight rounds', () async {
    final port = _Port([
      for (var i = 0; i < 8; i++)
        [
          ChatCall('search_diaries', {'query': 'q$i'}),
        ],
    ]);
    final local = LocalChatService(
      () => port,
      (name, args, ids, _) async => (
        arguments: args,
        run: () async =>
            (content: '{}', record: '{}', diaries: [args['query']! as String]),
      ),
      ValueNotifier(['test']),
    );
    final events = await local.chat(_request()).toList();
    expect(events.whereType<AssistantToolFinishedEvent>(), hasLength(6));
    expect(port.prompts, hasLength(8));
    expect(port.prompts[6].messages.last['content'], contains('Answer now'));
    expect(port.prompts.last.tools, isEmpty);
    expect(
      events.whereType<AssistantTextDelta>().single.text,
      l10n.assistant.localNoAnswer,
    );
  });

  test('malformed and unknown calls get one correction per round', () async {
    final port = _Port([
      [ChatMalformed()],
      [ChatCall('unknown', {}), ChatCall('read', {}), ChatMalformed()],
      [answer],
    ]);
    await service(port).chat(_request()).drain<void>();
    expect(executed, isEmpty);
    expect(
      port.prompts.last.messages.where((r) => r['role'] == 'tool'),
      hasLength(2),
    );
  });

  for (final allow in [true, false]) {
    test(
      'requested write after warning still reaches gate, approval $allow',
      () async {
        final port = _Port([
          [search],
          [search],
          [
            ChatCall('search_diaries', {'query': 'extra'}),
            create,
          ],
          [answer],
        ]);
        final gates = <String>[];
        final events = await service(port)
            .chat(
              _request(
                gate: (_, name, args) async {
                  gates.add(name);
                  return name != 'create_diary' || allow;
                },
              ),
            )
            .toList();
        expect(gates, ['search_diaries', 'create_diary']);
        expect(port.prompts.length, allow ? 4 : 3);
        expect(
          events.whereType<AssistantTextDelta>().single.text,
          allow ? 'done' : l10n.assistant.localSkipped,
        );
        expect(
          events.whereType<AssistantUsageEvent>().single.outputTokens,
          allow ? 40 : 30,
        );
        expect(executed, ['search_diaries', if (allow) 'create']);
        expect(
          events.whereType<AssistantToolFinishedEvent>().last.result,
          allow ? '{}' : assistantToolSkippedResult('create_diary'),
        );
      },
    );
  }

  test('forced answer keeps the current question and clips the largest tool output first', () async {
    final question = 'current' * 1200;
    final port =
        _Port([
            [search],
            [search],
            [search],
            [answer],
          ])
          ..measure = (p) {
            if (p.tools.isNotEmpty) return 5000;
            return jsonEncode(p.messages).length + 1000;
          };
    final events = await service(port, content: 'result' * 820)
        .chat(
          _request(
            history: [
              const AssistantMessage.user('old'),
              const AssistantMessage.assistant('previous'),
              AssistantMessage.user(question),
            ],
          ),
        )
        .toList();
    expect(port.limits, everyElement(3072));
    final rows = port.prompts.last.messages;
    expect(rows[1]['content'], 'Today\n\n$question');
    expect(rows.last['content'], contains('Answer now'));
    final results = rows.where((m) => m['role'] == 'tool').toList();
    expect(results, hasLength(2));
    expect(results.first['content'], contains('[truncated to fit context]'));
    expect(results.last['content'], contains('Already called'));
    expect(events.whereType<AssistantTextDelta>().single.text, 'done');
  });

  test(
    'history uses aliases for diaries and drops memory records when off',
    () {
      AssistantToolRecord ran(String name, List<String> ids) => (
        call: AssistantToolCall(callId: name, name: name, done: true),
        summary: 'ok',
        diaryIds: ids,
      );
      final (:history, :diaryIds) = localHistory(
        AssistantTurnRequest(
          provider: LlmProvider.create(
            name: '',
            type: .openaiCompletions,
            baseUrl: '',
            defaultModel: 'test',
            sortOrder: 0,
          ),
          model: 'test',
          level: null,
          history: [
            (
              fromUser: true,
              sentAt: null,
              text: 'Why?',
              files: const [],
              citedDiaryId: 'a',
              imagePath: null,
              tools: [],
            ),
            (
              fromUser: false,
              sentAt: null,
              text: 'Because.',
              files: const [],
              citedDiaryId: null,
              imagePath: null,
              tools: [
                ran('get_diary', ['b', 'a']),
                ran('remember_fact', []),
              ],
            ),
          ],
          tools: true,
          memory: false,
          factCount: null,
          semanticSearch: false,
          notes: '',
          mode: .confirm,
          toolGate: (_, _, _) async => true,
          control: AssistantTurnControl(),
        ),
      );
      expect(diaryIds, ['a', 'b']);
      expect(history.map((m) => m.content), [
        'Read d1 before answering.\n\nWhy?',
        '[tools already run]\nget_diary: ok d2, d1\nBecause.',
      ]);
    },
  );

  test('removing the model ends a turn that waits for approval', () async {
    final port = _Port([
      [create],
    ]);
    final installed = ValueNotifier(['test']);
    final asked = Completer<void>();
    final control = AssistantTurnControl();
    final done =
        LocalChatService(
              () => port,
              (name, args, ids, _) async =>
                  (arguments: args, run: () async => fail('declined')),
              installed,
            )
            .chat(
              _request(
                control: control,
                gate: (_, _, _) {
                  asked.complete();
                  return Completer<bool>().future;
                },
              ),
            )
            .drain<void>();
    await asked.future;
    installed.value = [];
    await done;
    expect(control.stopped, isTrue);
  });

  test('output limit rejects the whole tool batch without retry', () async {
    final port = _Port([
      [create],
    ])..truncated = true;
    final events = await service(port)
        .chat(_request(gate: (_, _, _) async => true))
        .toList();
    expect(executed, isEmpty);
    expect(events.whereType<AssistantToolStartedEvent>(), isEmpty);
    expect(
      events.whereType<AssistantTextDelta>().single.text,
      l10n.assistant.localCallTooLong,
    );
    expect(events.whereType<AssistantUsageEvent>().single.outputTokens, 10);
    expect(port.prompts, hasLength(1));
  });

  test('context drops old turns before truncating a long read', () async {
    final port = _Port([
      [
        ChatCall('read', {'id': 'd1'}),
      ],
      [answer],
    ]);
    await service(port, content: '字' * 25000)
        .chat(
          _request(
            history: [
              AssistantMessage.user('old' * 8000),
              const AssistantMessage.assistant('old answer'),
              const AssistantMessage.user('latest'),
            ],
          ),
        )
        .drain<void>();
    expect(port.prompts.first.messages, hasLength(2));
    expect(port.prompts.first.messages.last['content'], 'Today\n\nlatest');
    expect(
      port.prompts.last.messages.last['content'],
      endsWith('[truncated to fit context]'),
    );
    expect(
      jsonEncode(port.prompts.last.messages).length + 3072,
      lessThanOrEqualTo(16384),
    );
  });

  for (final stage in ['generation', 'tool']) {
    test(
      'cancel during $stage stops this request before subsequent calls',
      () async {
        final port = _Port([
          [search, create],
          [answer],
        ], block: stage);
        final sub = service(port)
            .chat(_request(gate: (_, _, _) async => true))
            .listen((_) {});
        await port.entered.future;
        await sub.cancel();
        expect(port.current.cancelled, isTrue);
        port.resume.complete();
        await Future<void>.delayed(Duration.zero);
        expect(executed, [if (stage == 'tool') 'search_diaries']);
      },
    );
  }

  group('local tool mapping', () {
    late LocalTools tools;
    late DiaryRepository diaries;
    late Category category;
    late List<String> ids;
    setUp(() async {
      final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final tags = TagRepository(db);
      final categories = CategoryRepository(db);
      category = Category.create(categoryName: 'Outdoors');
      await categories.insertACategory(category);
      await tags.ensureTags(['Trail']);
      diaries = DiaryRepository(db);
      tools = LocalTools(
        AssistantToolContext(
          diaries: diaries,
          tags: tags,
          categories: categories,
          insights: MoodInsightsRepository(db),
          memory: MemoryRepository(db),
          semantic: null,
          heifDecoder: null,
        ),
      );
      ids = [];
    });

    test(
      'real arguments and records survive compact aliases across turns',
      () async {
        final action = await tools.prepare('create', {
          'content': 'hike',
          'category': 'Outdoors',
          'tags': ['Trail'],
        }, ids);
        expect(jsonEncode(action.arguments), contains(category.id));
        final created = await action.run();
        final id = (await diaries.getAllDiaries()).single.id;
        expect(created.record, contains(id));
        expect(created.content, contains('d1'));
        expect(ids, [id]);
        final hits = await (await tools.prepare('search_diaries', {
          'tag': 'Trail',
        }, ids)).run();
        expect(hits.content, contains('totalIsLowerBound'));
        expect(hits.content, contains('hike'));
        expect(ids, [id]);
        final read = await tools.prepare(
          'read',
          {
            'ids': ['d1'],
          },
          [...ids],
        );
        expect(read.arguments['ids'], [id]);
        expect((await read.run()).content, isNot(contains(id)));
        final edit = await tools.prepare(
          'edit',
          {'id': 'd1', 'append': 'again'},
          [...ids],
        );
        await edit.run();
        expect(
          (await diaries.getAllDiaries()).single.contentText,
          contains('again'),
        );
      },
    );

    test(
      'report unknown category and tag names and reject invented ids',
      () async {
        for (final (key, expected) in [
          ('category', 'Outdoors'),
          ('tag', 'Trail'),
          ('id', 'Unknown ID'),
        ]) {
          await expectLater(
            tools.prepare('search_diaries', {key: 'absent'}, ids),
            throwsA(
              isA<FormatException>().having(
                (e) => e.message,
                'names',
                contains(expected),
              ),
            ),
          );
        }
      },
    );

    test('a mood match is found behind a full page of other moods', () async {
      await diaries.insertDiaries([
        for (var i = 0; i < 60; i++)
          Diary.empty(type: .markdown).copyWith(
            content: 'trees',
            contentText: 'trees',
            time: DateTime.utc(2026, 1, 1, 0, i),
            mood: i == 0 ? .bad : .good,
          ),
      ]);
      for (final query in ['trees', null]) {
        final result = await (await tools.prepare('search_diaries', {
          'query': ?query,
          'mood': 'bad',
          'limit': 5,
        }, ids)).run();
        final data = jsonDecode(result.content) as Map;
        expect(data['total'], 1);
        expect(data['entries'], hasLength(1));
      }
    });

    test(
      'every monthly figure uses the same local calendar boundaries',
      () async {
        final now = DateTime.now();
        final first = DateTime(now.year, now.month);
        await diaries.insertDiaries([
          Diary.empty(
            type: .markdown,
          ).copyWith(time: first.toUtc(), mood: .good, categoryId: category.id),
          Diary.empty(type: .markdown).copyWith(
            time: first.subtract(const Duration(seconds: 1)).toUtc(),
            mood: .bad,
          ),
        ]);
        final result = await (await tools.prepare('stats', {
          'months': 1,
        }, ids)).run();
        final data = jsonDecode(result.content) as Map;
        expect(data['start'], first.toIso8601String().substring(0, 10));
        expect(data['visibleDiaries'], 1);
        expect(data['uncategorizedDiaries'], 0);
        expect(data['categories'], {'Outdoors': 1});
        expect(data['moods'], {'good': 1});
        final all = await (await tools.prepare('stats', {}, ids)).run();
        expect(jsonDecode(all.content)['visibleDiaries'], 2);
      },
    );

    test(
      'create and edit auto-create new tags instead of rejecting them',
      () async {
        final createAction = await tools.prepare('create', {
          'content': 'Started learning Rust',
          'tags': ['Trail', 'RustLang'],
        }, ids);
        final created = jsonDecode((await createAction.run()).content) as List;
        expect(created.single['ok'], isTrue);
        expect(created.single['entry']['tags'], ['Trail', 'RustLang']);

        final editAction = await tools.prepare('edit', {
          'id': 'd1',
          'tags': ['Systems'],
        }, ids);
        final edited = jsonDecode((await editAction.run()).content) as List;
        expect(edited.single['ok'], isTrue);
        expect(edited.single['entry']['tags'], ['Systems']);
      },
    );

    test(
      'multi-diary read and bidirectional links map entries to dN aliases',
      () async {
        final first = Diary.empty(type: .tiptap).copyWith(
          content: TiptapContent.wrapPlainText('Target note'),
          contentText: 'Target note',
        );
        await diaries.insertADiary(first);
        final secondDoc = MarkdownToTiptap.convert(
          'Links to [target](moodiary://diary/${first.id})',
        )!;
        final second = Diary.empty(type: .tiptap).copyWith(
          content: secondDoc,
          contentText: TiptapContent.parse(secondDoc).plainText,
        );
        await diaries.insertADiary(second);

        ids.add(second.id);
        final linkAction = await tools.prepare('links', {'id': 'd1'}, ids);
        final linkResult = await linkAction.run();
        final linkData = jsonDecode(linkResult.content) as Map;
        expect(linkData['id'], 'd1');
        expect((linkData['forward'] as List).single['id'], 'd2');
        expect(linkResult.content, isNot(contains(first.id)));
        expect(ids, [second.id, first.id]);

        final backAction = await tools.prepare('links', {'id': 'd2'}, ids);
        final backData = jsonDecode((await backAction.run()).content) as Map;
        expect((backData['backlinks'] as List).single['id'], 'd1');

        final batchRead = await tools.prepare('read', {
          'ids': ['d1', 'd2'],
        }, ids);
        expect(batchRead.arguments['ids'], [second.id, first.id]);
        final readData = jsonDecode((await batchRead.run()).content) as Map;
        expect((readData['entries'] as List).map((e) => (e as Map)['id']), [
          'd1',
          'd2',
        ]);

        await diaries.setVisibility(first, show: false);
        final withMissing = await tools.prepare('read', {
          'ids': ['d1', 'd2'],
        }, ids);
        final missingData =
            jsonDecode((await withMissing.run()).content) as Map;
        expect((missingData['entries'] as List).map((e) => (e as Map)['id']), [
          'd1',
        ]);
        expect(missingData['missing'], ['d2']);
      },
    );
  });

  test('DeviceAssistant keeps KV prefix identical across Turn 1, Title-Gen, and Turn 2', () async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    final fakeStore = _FakeModelStore(['Qwen4 35B-A3B Q5']);
    final port = _Port([
      [ChatText('Turn 1 reply')],
      [ChatText('Short Title')],
      [ChatText('Turn 2 reply')],
      [ChatText('Next-day reply')],
      [ChatText('Fresh chat reply')],
    ]);
    final localChat = LocalChatService(
      () => port,
      (name, args, ids, _) async => (
        arguments: args,
        run: () async => (content: '{}', record: '{}', diaries: <String>[]),
      ),
      fakeStore.installedChats,
    );
    var clock = DateTime(2026, 5, 1, 9, 30);
    var priorLoads = 0;
    final assistant = DeviceAssistant(
      fakeStore,
      localChat,
      now: () => clock,
      loadPriors: () async {
        priorLoads++;
        return switch (priorLoads) {
          1 => (
            categories: ['Outdoors', 'Work'],
            tags: [for (var i = 1; i <= 25; i++) 'tag$i'],
          ),
          2 => (categories: ['NextDay'], tags: ['day2Tag']),
          _ => (categories: ['Mutated'], tags: ['laterTag']),
        };
      },
    );
    addTearDown(assistant.dispose);
    final provider = (await assistant.providers()).single;

    // Turn 1
    await assistant
        .reply(
          AssistantTurnRequest(
            provider: provider,
            model: provider.defaultModel,
            level: reasoningOnValue,
            history: [
              (
                fromUser: true,
                sentAt: DateTime(2026, 5, 1, 9, 30),
                text: 'How was my hike?',
                files: const [],
                citedDiaryId: null,
                imagePath: null,
                tools: const [],
              ),
            ],
            tools: true,
            memory: true,
            factCount: 3,
            semanticSearch: true,
            notes: 'Be concise.',
            mode: .confirm,
            toolGate: (_, _, _) async => true,
            control: AssistantTurnControl(),
          ),
        )
        .drain<void>();

    final turn1System = port.prompts[0].messages.first['content'] as String;
    final turn1User = port.prompts[0].messages[1]['content'] as String;
    expect(turn1System, contains('Categories: ["Outdoors","Work"].'));
    expect(turn1System, contains('"tag20"'));
    expect(turn1System, isNot(contains('"tag21"')));
    expect(turn1System, contains('Today: 2026-05-01 (Friday).'));
    expect(turn1User, '[2026-05-01 09:30 (Friday)]\n\nHow was my hike?');
    expect(priorLoads, 1);

    // Title generation after Turn 1 (appends after Turn 1 user + assistant)
    final turn1History = <AssistantHistoryTurn>[
      (
        fromUser: true,
        sentAt: DateTime(2026, 5, 1, 9, 30),
        text: 'How was my hike?',
        files: const [],
        citedDiaryId: null,
        imagePath: null,
        tools: const [],
      ),
      (
        fromUser: false,
        sentAt: null,
        text: 'Turn 1 reply',
        files: const [],
        citedDiaryId: null,
        imagePath: null,
        tools: const [],
      ),
    ];
    await assistant.complete((
      provider: provider,
      model: provider.defaultModel,
      systemPrompt: 'Write a short title.',
      history: [const .user('["How was my hike?"]')],
      maxTokens: 64,
      chat: AssistantChatContext(
        history: turn1History,
        level: reasoningOnValue,
        tools: true,
        memory: true,
        notes: 'Be concise.',
        mode: .confirm,
      ),
    )).drain<void>();

    // Turn 2 (even if priors changed in DB, cached session context stays stable!)
    await assistant
        .reply(
          AssistantTurnRequest(
            provider: provider,
            model: provider.defaultModel,
            level: reasoningOnValue,
            history: [
              ...turn1History,
              (
                fromUser: true,
                sentAt: DateTime(2026, 5, 1, 14, 5),
                text: 'And the week before?',
                files: const [],
                citedDiaryId: null,
                imagePath: null,
                tools: const [],
              ),
            ],
            tools: true,
            memory: true,
            factCount: 4,
            semanticSearch: true,
            notes: 'Be concise.',
            mode: .confirm,
            toolGate: (_, _, _) async => true,
            control: AssistantTurnControl(),
          ),
        )
        .drain<void>();

    expect(priorLoads, 1);
    final turn1Prompt = port.prompts[0];
    final titlePrompt = port.prompts[1];
    final turn2Prompt = port.prompts[2];
    expect(titlePrompt.thinking, isFalse);
    expect(titlePrompt.systemThinking, isTrue);
    expect(turn2Prompt.thinking, isTrue);
    expect(turn2Prompt.systemThinking, isTrue);
    expect(turn1Prompt.tools, titlePrompt.tools);
    expect(titlePrompt.tools, turn2Prompt.tools);
    // [System+SessionCtx, User 1] is 100% identical across Turn 1, Title-Gen, and Turn 2!
    expect(turn1Prompt.messages, titlePrompt.messages.sublist(0, 2));
    expect(turn1Prompt.messages, turn2Prompt.messages.sublist(0, 2));
    // [System+SessionCtx, User 1, Assistant 1] is 100% identical between Title-Gen and Turn 2!
    expect(
      titlePrompt.messages.sublist(0, 3),
      turn2Prompt.messages.sublist(0, 3),
    );
    expect(
      titlePrompt.messages[3]['content'],
      'Write a short title.\n\n["How was my hike?"]',
    );
    expect(
      turn2Prompt.messages[3]['content'],
      '[2026-05-01 14:05 (Friday)]\n\nAnd the week before?',
    );

    // Verify byte-for-byte rendered prefix across every QwenTemplate variant.
    List<(String, bool)> renderParts(
      QwenTemplate template,
      ChatPrompt prompt,
    ) => [
      for (final part in template.render(
        prompt.messages,
        tools: prompt.tools,
        thinking: prompt.thinking,
        systemThinking: prompt.systemThinking,
      ))
        (part.text, part.special),
    ];
    for (final template in QwenTemplate.values) {
      final p1 = renderParts(template, turn1Prompt);
      final pTitle = renderParts(template, titlePrompt);
      final p2 = renderParts(template, turn2Prompt);
      // Turn 1 ends with `<|im_start|>assistant\n` + `<think>\n` (2 trailing parts).
      final user1End = p1.length - 2;
      expect(pTitle.sublist(0, user1End), p1.sublist(0, user1End));
      expect(p2.sublist(0, user1End), p1.sublist(0, user1End));
      // Title-Gen and Turn 2 match all the way through Assistant 1 (`<|im_end|>\n` before the 2nd user turn).
      final secondUserIdx = pTitle.lastIndexWhere(
        (part) => part == ('<|im_start|>user\n', true),
      );
      expect(secondUserIdx, greaterThan(user1End));
      expect(pTitle.sublist(0, secondUserIdx), p2.sublist(0, secondUserIdx));
    }

    // Crossing midnight refreshes date and priors even on the same conversation.
    clock = DateTime(2026, 5, 2, 8, 15);
    await assistant
        .reply(
          AssistantTurnRequest(
            provider: provider,
            model: provider.defaultModel,
            level: reasoningOnValue,
            history: [
              ...turn1History,
              (
                fromUser: true,
                sentAt: DateTime(2026, 5, 1, 14, 5),
                text: 'And the week before?',
                files: const [],
                citedDiaryId: null,
                imagePath: null,
                tools: const [],
              ),
              (
                fromUser: false,
                sentAt: null,
                text: 'Turn 2 reply',
                files: const [],
                citedDiaryId: null,
                imagePath: null,
                tools: const [],
              ),
              (
                fromUser: true,
                sentAt: null,
                text: 'Good morning, any updates?',
                files: const [],
                citedDiaryId: null,
                imagePath: null,
                tools: const [],
              ),
            ],
            tools: true,
            memory: true,
            factCount: 5,
            semanticSearch: true,
            notes: 'Be concise.',
            mode: .confirm,
            toolGate: (_, _, _) async => true,
            control: AssistantTurnControl(),
          ),
        )
        .drain<void>();
    expect(priorLoads, 2);
    final nextDaySystem = port.prompts[3].messages.first['content'] as String;
    expect(nextDaySystem, contains('Today: 2026-05-02 (Saturday).'));
    expect(nextDaySystem, contains('Categories: ["NextDay"].'));
    expect(nextDaySystem, contains('Saved facts: 5'));

    // Starting a brand-new conversation (history.length == 1) refreshes priors.
    await assistant
        .reply(
          AssistantTurnRequest(
            provider: provider,
            model: provider.defaultModel,
            level: reasoningOnValue,
            history: [
              (
                fromUser: true,
                sentAt: null,
                text: 'How was my hike?',
                files: const [],
                citedDiaryId: null,
                imagePath: null,
                tools: const [],
              ),
            ],
            tools: true,
            memory: true,
            factCount: 4,
            semanticSearch: true,
            notes: 'Be concise.',
            mode: .confirm,
            toolGate: (_, _, _) async => true,
            control: AssistantTurnControl(),
          ),
        )
        .drain<void>();
    expect(priorLoads, 3);
    expect(
      port.prompts[4].messages.first['content'],
      contains('Categories: ["Mutated"].'),
    );

    // Oversized category and tag lists are bounded to valid JSON arrays <= 400 chars.
    final bounded = buildLocalTurnContext(
      now: DateTime(2026, 5, 1, 9),
      factCount: 1,
      semanticSearch: true,
      categories: [for (var i = 0; i < 60; i++) 'VeryLongCategoryName_$i'],
      tags: [for (var i = 0; i < 60; i++) 'VeryLongTagName_$i'],
    );
    final catLine = bounded
        .split('\n')
        .singleWhere((line) => line.startsWith('Categories: '));
    final tagLine = bounded
        .split('\n')
        .singleWhere((line) => line.startsWith('Tags: '));
    final catJson = catLine.substring(
      'Categories: '.length,
      catLine.length - 1,
    );
    final tagJson = tagLine.substring('Tags: '.length, tagLine.length - 1);
    expect(catJson.length, lessThanOrEqualTo(400));
    expect(tagJson.length, lessThanOrEqualTo(400));
    expect(jsonDecode(catJson), isA<List<dynamic>>());
    expect(jsonDecode(tagJson), isA<List<dynamic>>());

    // An oversized control-escaped first item (>400 JSON chars) is skipped cleanly
    // without emitting a fake truncated name, while packing later valid items.
    final withHugeFirst = buildLocalTurnContext(
      now: DateTime(2026, 5, 1, 9),
      factCount: 1,
      semanticSearch: true,
      categories: ['\u0000' * 100, 'Work', 'Life'],
      tags: ['\u0000' * 100],
    );
    expect(withHugeFirst, contains('Categories: ["Work","Life"].'));
    expect(withHugeFirst, isNot(contains('Tags:')));
    expect(withHugeFirst, isNot(contains('…')));
  });

  test('context scaling adjusts describe, reply budget, fit window, and read bodyChars', () async {
    expect(localReplyTokensFor(16384), 3072);
    expect(localReplyTokensFor(32768), 4096);
    expect(localReplyTokensFor(65536), 8192);
    expect(localReplyTokensFor(131072), 8192);

    expect(localBodyCharsFor(16384), assistantBodyChars);
    expect(localBodyCharsFor(32768), 40000);
    expect(localBodyCharsFor(65536), 80000);
    expect(localBodyCharsFor(131072), mcpResultChars);

    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    final fakeStore = _FakeModelStore([
      ModelRole.chat4.model,
      ModelRole.chat35.model,
    ], memory: 48 << 30);
    final dispatchedContexts = <int>[];
    final port = _Port([
      [
        ChatCall('read', {'id': 'd1'}),
      ],
      [answer],
      [ChatText('Short Title')],
    ]);
    final localChat = LocalChatService(() => port, (
      name,
      args,
      ids,
      contextTokens,
    ) async {
      dispatchedContexts.add(contextTokens);
      return (
        arguments: args,
        run: () async =>
            (content: 'x' * 30000, record: '{}', diaries: <String>[]),
      );
    }, fakeStore.installedChats);
    final assistant = DeviceAssistant(fakeStore, localChat);
    addTearDown(assistant.dispose);
    final provider = (await assistant.providers()).single;

    expect(
      assistant.describe(provider, ModelRole.chat4.model).contextLimit,
      131072,
    );
    expect(
      assistant.describe(provider, ModelRole.chat35.model).contextLimit,
      65536,
    );

    // 64K model keeps a 30,000-token tool response intact and reserves 8,192 reply tokens.
    await assistant
        .reply(
          AssistantTurnRequest(
            provider: provider,
            model: ModelRole.chat35.model,
            level: reasoningOnValue,
            history: [
              (
                fromUser: true,
                sentAt: null,
                text: 'Read my long note',
                files: const [],
                citedDiaryId: 'diary-1',
                imagePath: null,
                tools: const [],
              ),
            ],
            tools: true,
            memory: false,
            factCount: null,
            semanticSearch: false,
            notes: '',
            mode: .confirm,
            toolGate: (_, _, _) async => true,
            control: AssistantTurnControl(),
          ),
        )
        .drain<void>();

    expect(dispatchedContexts, [65536]);
    expect(port.limits, [8192, 8192]);
    final toolMsg = port.prompts[1].messages.last['content'] as String;
    expect(toolMsg, isNot(contains('[truncated to fit context]')));
    expect(toolMsg.length, 30000);

    // complete() keeps task.maxTokens (64) while using the model's scaled context window.
    await assistant.complete((
      provider: provider,
      model: ModelRole.chat35.model,
      systemPrompt: 'Write a short title.',
      history: [const .user('hello')],
      maxTokens: 64,
      chat: null,
    )).drain<void>();
    expect(port.limits.last, 64);

    // AssistantToolContext forwards scaled bodyChars so long diaries aren't cut at 20K.
    final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final diaries = DiaryRepository(db);
    final longText = 'a' * 50000;
    final diary = Diary.empty(type: .markdown)
        .copyWith(content: longText, contentText: longText);
    await diaries.insertADiary(diary);

    final tools128k = LocalTools(
      AssistantToolContext(
        diaries: diaries,
        tags: TagRepository(db),
        categories: CategoryRepository(db),
        insights: MoodInsightsRepository(db),
        memory: MemoryRepository(db),
        semantic: null,
        heifDecoder: null,
        bodyChars: localBodyCharsFor(131072),
      ),
    );
    final readAction = await tools128k.prepare(
      'read',
      {
        'ids': ['d1'],
      },
      [diary.id],
    );
    final readData = jsonDecode((await readAction.run()).content) as Map;
    final entry = (readData['entries'] as List).single as Map;
    expect(entry['truncated'], isFalse);
    expect((entry['content'] as String).length, 50000);
  });

  test('DeviceAssistant enables thinking toggle on 4B/9B models and forwards warmUp', () async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    final fakeStore = _FakeModelStore([
      ModelRole.chat4.model,
      ModelRole.chat9.model,
      ModelRole.chat9q6.model,
    ], memory: 24 << 30);
    final port = _Port([
      [ChatText('default on')],
      [ChatText('explicit off')],
    ]);
    final localChat = LocalChatService(
      () => port,
      (name, args, ids, _) async => (
        arguments: args,
        run: () async => (content: '{}', record: '{}', diaries: <String>[]),
      ),
      fakeStore.installedChats,
    );
    final assistant = DeviceAssistant(fakeStore, localChat);
    addTearDown(assistant.dispose);
    final provider = (await assistant.providers()).single;

    for (final option in assistant.options(provider)) {
      expect(option.levels, [reasoningOnValue]);
      expect(assistant.describe(provider, option.id).levels, [
        reasoningOnValue,
      ]);
    }

    // Default (null level) keeps thinking ON; reasoningOffValue switches it OFF.
    for (final level in [null, reasoningOffValue]) {
      await assistant
          .reply(
            AssistantTurnRequest(
              provider: provider,
              model: ModelRole.chat9.model,
              level: level,
              history: const [
                (
                  fromUser: true,
                  sentAt: null,
                  text: 'Summarize',
                  files: [],
                  citedDiaryId: null,
                  imagePath: null,
                  tools: [],
                ),
              ],
              tools: false,
              memory: false,
              factCount: null,
              semanticSearch: false,
              notes: '',
              mode: .confirm,
              toolGate: (_, _, _) async => true,
              control: AssistantTurnControl(),
            ),
          )
          .drain<void>();
    }
    expect(port.prompts[0].thinking, isTrue);
    expect(port.prompts[0].systemThinking, isTrue);
    expect(port.prompts[1].thinking, isFalse);
    expect(port.prompts[1].systemThinking, isFalse);

    assistant.warmUp(provider, ModelRole.chat9.model);
    assistant.warmUp(provider, 'not-installed');
    expect(fakeStore.warmedModels, [ModelRole.chat9.model]);
  });

  test('LocalChatService emits tool event on ChatThinkingDone and drafts tool start before execution', () async {
    final port = _Port([
      [
        ChatThinkingDone(),
        ChatToolDrafting('unknown_tool'),
        ChatToolDrafting('create'),
        create,
      ],
      [ChatThinkingDone(), answer],
    ]);
    final events = await service(port)
        .chat(_request(gate: (_, _, _) async => true))
        .toList();

    final started = events.whereType<AssistantToolStartedEvent>().toList();
    expect(started, hasLength(2));
    // First event is the early draft with empty argsJson; second updates the exact same callId.
    expect(started[0].callId, 'local-1-0');
    expect(started[0].name, 'create_diary');
    expect(started[0].argsJson, '');
    expect(started[1].callId, 'local-1-0');
    expect(started[1].name, 'create_diary');
    expect(started[1].argsJson, '{"content":"test"}');
    // At least one AssistantToolCallEvent precedes the draft (from ChatThinkingDone + ChatToolDrafting).
    expect(
      events.whereType<AssistantToolCallEvent>().length,
      greaterThanOrEqualTo(3),
    );
    expect(
      events.whereType<AssistantToolFinishedEvent>().single.callId,
      'local-1-0',
    );
  });

  test(
    'fit fast-paths short prompts without countTokens and reports usage.input',
    () async {
      final port = _Port([
        [answer],
      ]);
      final events = await service(port).chat(_request()).toList();
      expect(port.countCalls, 0);
      expect(events.whereType<AssistantTurnEvent>().single.inputTokens, 20);
      expect(events.whereType<AssistantUsageEvent>().single.inputTokens, 20);
    },
  );

  test('oversized local attachment trims file bodies while preserving the trailing question', () async {
    final port = _Port([
      [answer],
    ]);
    const question = 'What is the exact deadline mentioned in this doc?';
    AssistantMessage message(AttachedTextFile file, String text) =>
        .user(attachedFilesForModel([file], text), files: [file]);
    final events = await service(port)
        .chat(
          _request(
            history: [
              message((name: 'notes.md', content: 'x' * 20000), question),
            ],
          ),
        )
        .toList();
    expect(events.whereType<AssistantTextDelta>().single.text, 'done');
    final content = port.prompts.single.messages[1]['content'] as String;
    expect(content, contains('Attached file "notes.md":\n````md\n'));
    expect(content, contains('[truncated to fit context]\n````'));
    expect(content, endsWith('\n\n$question'));
    expect(
      jsonEncode(port.prompts.single.messages).length + 3072,
      lessThanOrEqualTo(16384),
    );

    // When the question itself exceeds context even after emptying the file,
    // fail with context-full instead of deleting the question.
    final fullPort = _Port([
      [answer],
    ]);
    await expectLater(
      service(fullPort)
          .chat(
            _request(
              history: [
                message((name: 'small.md', content: 'short body'), 'q' * 20000),
              ],
            ),
          )
          .drain<void>(),
      throwsA(
        predicate((e) => e.toString() == l10n.assistant.localContextFull),
      ),
    );
    expect(fullPort.prompts, isEmpty);
  });

  test('DeviceAssistant.complete with chat null rejects oversized compaction instead of dropping turns', () async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    final fakeStore = _FakeModelStore(['custom-16k']);
    final port = _Port([
      [ChatText('should not run')],
    ]);
    final localChat = LocalChatService(
      () => port,
      (name, args, ids, _) async => (
        arguments: args,
        run: () async => (content: '{}', record: '{}', diaries: <String>[]),
      ),
      fakeStore.installedChats,
    );
    final assistant = DeviceAssistant(fakeStore, localChat);
    addTearDown(assistant.dispose);
    final provider = (await assistant.providers()).single;

    await expectLater(
      assistant.complete((
        provider: provider,
        model: 'custom-16k',
        systemPrompt: 'Summarize this chat.',
        history: [
          const AssistantMessage.user('[Earlier summary]\nOld facts.'),
          const AssistantMessage.assistant('OK.'),
          AssistantMessage.user('turn ' * 4000),
          const AssistantMessage.user(
            'Summarize the conversation above following your instructions.',
          ),
        ],
        maxTokens: 768,
        chat: null,
      )).drain<void>(),
      throwsA(
        predicate((e) => e.toString() == l10n.assistant.localContextFull),
      ),
    );
    expect(port.prompts, isEmpty);
  });
}

class _FakeModelStore extends Fake implements ModelStore {
  _FakeModelStore(List<String> initial, {this.memory})
    : installedChats = ValueNotifier(initial);

  final int? memory;
  final warmedModels = <String>[];

  @override
  final ValueNotifier<List<String>> installedChats;

  @override
  int contextTokens(ModelRole role) => role.contextTokens(memory);

  @override
  int contextTokensFor(String model) =>
      ModelRole.forModel(model)?.contextTokens(memory) ?? localContextTokens;

  @override
  int size(ModelRole role) => 1000000000;

  @override
  void warmUpChat(String model) => warmedModels.add(model);
}
