import 'dart:async';
import 'dart:typed_data';

import 'package:fast_llama/fast_llama.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_local_ai/src/models/chat.dart';
import 'package:moodiary_local_ai/src/models/chat_generation.dart';
import 'package:moodiary_local_ai/src/models/inference.dart';
import 'package:moodiary_local_ai/src/models/inference_request.dart';
import 'package:moodiary_local_ai/src/models/llama_runtime.dart';

class _Engine extends Fake implements LlamaEngine {
  int attempts = 0;
  final greedyCalls = <bool>[];
  String? lastDraftPath;
  int? lastContextLength;
  QwenTemplate? lastTemplate;
  bool failOnGenerate = true;

  @override
  Stream<GenerationEvent> generate(
    ChatPrompt prompt,
    int maxTokens,
    InferenceRequest token, {
    bool greedy = false,
  }) async* {
    attempts++;
    greedyCalls.add(greedy);
    yield const GenerationEvent.text(text: 'partial answer');
    if (failOnGenerate) {
      throw const LlamaError(kind: .outOfMemory, message: 'test');
    }
  }

  int loads = 0, disposals = 0;
  int failures = 0;
  Completer<void>? loading;
  Completer<void>? work;
  void Function(double)? onLoadProgress;
  final tokens = <InferenceRequest>[];
  final inputs = <String>[];

  @override
  Future<void> load(
    String path, {
    String? draftPath,
    bool chat = false,
    int? contextLength,
    QwenTemplate? template,
    void Function(double)? onProgress,
  }) async {
    loads++;
    lastDraftPath = draftPath;
    lastContextLength = contextLength;
    lastTemplate = template;
    onLoadProgress = onProgress;
    await loading?.future;
    if (failures-- > 0) {
      throw const LlamaError(kind: .outOfMemory, message: 'test');
    }
  }

  @override
  Future<List<Float32List>> embed(
    List<String> texts,
    InferenceRequest token,
  ) async {
    inputs.addAll(texts);
    tokens.add(token);
    await work?.future;
    return [
      for (final _ in texts) Float32List.fromList([1, 0]),
    ];
  }

  @override
  Future<List<double>> rerank(
    String query,
    List<String> texts,
    InferenceRequest token,
  ) async {
    tokens.add(token);
    await work?.future;
    return [.8];
  }

  @override
  Future<void> dispose() async {
    disposals++;
    if (loading?.isCompleted == false) loading!.complete();
    if (work?.isCompleted == false) work!.complete();
  }
}

void main() {
  late _Engine engine;
  late QwenEmbedder embedder;
  late int releases;
  setUp(() {
    engine = _Engine();
    releases = 0;
    embedder = QwenEmbedder(
      LlamaSession(
        'file',
        create: () => engine,
        releaseIdle: () async {
          releases++;
        },
        idle: const Duration(minutes: 5),
      ),
      'test',
    );
    addTearDown(embedder.session.close);
  });

  test('published chat output is never replayed after OOM', () async {
    final session = LlamaSession(
      'test',
      create: () => engine,
      releaseIdle: () async {},
    );
    addTearDown(session.close);
    final chat = QwenChat((_, _) async => session);
    final output = <String>[];
    await expectLater(
      chat
          .generate(
            const ChatPrompt('test', [], [], false),
            InferenceRequest(),
            maxTokens: 10,
          )
          .forEach((event) {
            if (event is ChatText) output.add(event.text);
          }),
      throwsA(isA<InferenceOutOfMemory>()),
    );
    expect(output, ['partial answer']);
    expect(engine.attempts, 1);
    expect(engine.disposals, 1);
    expect(session.loaded, isFalse);
  });

  test(
    'OOM during inference disposes poisoned engine and retries on a fresh one',
    () async {
      final created = <_Engine>[];
      var releases = 0;
      final session = LlamaSession(
        'file',
        create: () {
          final e = _Engine();
          created.add(e);
          return e;
        },
        releaseIdle: () async => releases++,
      );
      addTearDown(session.close);

      var runs = 0;
      final result = await session.run((e, _) async {
        if (runs++ == 0) {
          throw const LlamaError(kind: .outOfMemory, message: 'metal OOM');
        }
        return e;
      });

      expect(releases, 1);
      expect(created, hasLength(2));
      expect(created.first.disposals, 1);
      expect(result, same(created.last));
      expect(session.loaded, isTrue);
    },
  );
  test(
    'simultaneous requests share load but cancellation is per request',
    () async {
      engine.loading = Completer();
      engine.work = Completer();
      final request = InferenceRequest();
      final passage = embedder.embedPassages(['passage']);
      final query = embedder.embedQuery('query', request: request);
      expect(engine.loads, 1);
      engine.loading!.complete();
      await Future<void>.delayed(Duration.zero);
      request.cancel();
      expect(engine.tokens.single.cancelled, isTrue);
      engine.work!.complete();
      await expectLater(query, throwsA(isA<InferenceCancelled>()));
      expect((await passage).single, [1, 0]);
      expect(engine.tokens.last.cancelled, isFalse);
      expect(engine.inputs, [endsWith('\nQuery:query'), 'passage']);
    },
  );

  testWidgets('idle cleanup unloads and the next query reloads', (
    tester,
  ) async {
    await embedder.embedQuery('query');
    await tester.pump(const Duration(minutes: 4));
    expect(embedder.session.loaded, isTrue);
    await tester.pump(const Duration(minutes: 1));
    expect(embedder.session.loaded, isFalse);
    expect(engine.disposals, 1);
    await embedder.embedQuery('🐈' * 10000);
    expect(engine.inputs.last.split('Query:').last.runes.length, 480);
    expect(engine.loads, 2);
    await embedder.session.close();
  });

  test(
    'OOM releases idle peers once, failed loads do not poison the session',
    () async {
      engine.failures = 2;
      await expectLater(
        embedder.embedQuery('query'),
        throwsA(isA<InferenceOutOfMemory>()),
      );
      expect(releases, 1);
      expect(engine.loads, 2);
      expect(embedder.session.loaded, isFalse);
      await embedder.embedQuery('again');
      expect(engine.loads, 3);
    },
  );

  test('only a chat model stops loading once every caller has left', () async {
    for (final chat in [true, false]) {
      final engine = _Engine()..loading = Completer();
      final session = LlamaSession(
        'file',
        chat: chat,
        create: () => engine,
        releaseIdle: () async {},
      );
      addTearDown(session.close);
      final first = InferenceRequest();
      final second = InferenceRequest();
      final results = [
        for (final request in [first, second])
          expectLater(
            session.run((_, _) async {}, request: request),
            throwsA(isA<InferenceCancelled>()),
          ),
      ];
      first.cancel();
      expect(engine.disposals, 0);
      second.cancel();
      if (!chat) engine.loading!.complete();
      await Future.wait(results);
      expect(engine.disposals, chat ? 1 : 0);
      await session.run((_, _) async {});
      expect(engine.loads, chat ? 2 : 1);
    }
  });

  test('shutdown interrupts load and rejects later calls', () async {
    engine.loading = Completer();
    final load = expectLater(
      embedder.embedQuery('query'),
      throwsA(isA<InferenceCancelled>()),
    );
    await embedder.session.close();
    await load;
    await expectLater(
      embedder.embedQuery('query'),
      throwsA(isA<InferenceCancelled>()),
    );
    expect(engine.disposals, 1);
  });

  test('chat forwards draftPath, contextLength, template, and greedy from request.background', () async {
    engine.failOnGenerate = false;
    var targetContext = 65536;
    final session = LlamaSession(
      'main.gguf',
      draftPath: 'draft.gguf',
      chat: true,
      contextLength: () => targetContext,
      template: .qwen38,
      create: () => engine,
      releaseIdle: () async {},
    );
    addTearDown(session.close);
    final chat = QwenChat((_, _) async => session);
    await chat
        .generate(
          const ChatPrompt('test', [], [], false),
          InferenceRequest(),
          maxTokens: 10,
        )
        .drain<void>();
    expect(engine.lastContextLength, 65536);
    await chat
        .generate(
          const ChatPrompt('test', [], [], false),
          InferenceRequest(background: true),
          maxTokens: 10,
        )
        .drain<void>();
    expect(engine.lastDraftPath, 'draft.gguf');
    expect(engine.lastTemplate, QwenTemplate.qwen38);
    expect(engine.greedyCalls, [false, true]);

    await session.unloadIfIdle();
    targetContext = 131072;
    await chat
        .generate(
          const ChatPrompt('test', [], [], false),
          InferenceRequest(),
          maxTokens: 10,
        )
        .drain<void>();
    expect(engine.lastContextLength, 131072);
  });

  test('embedQuery uses personal diary and note instruction', () async {
    await embedder.embedQuery('hiking');
    expect(
      engine.inputs.single,
      'Instruct: Given a search query, retrieve relevant personal diary and note passages that answer or relate to the query\nQuery:hiking',
    );
  });

  test('broadcasts load progress to foreground requests joining an in-flight warmup', () async {
    engine.loading = Completer();
    final session = LlamaSession(
      'chat.gguf',
      chat: true,
      create: () => engine,
      releaseIdle: () async {},
    );
    addTearDown(session.close);

    // Background warmup kicks off load without a request or progress callback.
    final warmup = session.run((_, _) async {}, background: true);
    expect(engine.loads, 1);
    expect(engine.onLoadProgress, isNotNull);

    // Progress emitted before foreground joins is replayed immediately on join.
    engine.onLoadProgress!(0.35);

    final fgProgress = <double>[];
    final cancelledProgress = <double>[];
    final fg = InferenceRequest(onLoadProgress: fgProgress.add);
    final cancelled = InferenceRequest(onLoadProgress: cancelledProgress.add);

    final fgRun = session.run((_, _) async => 'ok', request: fg);
    final cancelledRun = expectLater(
      session.run((_, _) async => 'nope', request: cancelled),
      throwsA(isA<InferenceCancelled>()),
    );

    expect(fgProgress, [0.35]);
    expect(cancelledProgress, [0.35]);

    cancelled.cancel();
    engine.onLoadProgress!(0.7);
    engine.onLoadProgress!(1.0);
    engine.loading!.complete();

    expect(await fgRun, 'ok');
    await warmup;
    await cancelledRun;
    expect(fgProgress, [0.35, 0.7, 1.0]);
    expect(cancelledProgress, [0.35]);
  });
}
