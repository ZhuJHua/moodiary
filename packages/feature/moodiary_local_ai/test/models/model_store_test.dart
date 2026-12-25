import 'dart:async';
import 'dart:convert';
import 'dart:io' hide HttpException;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:fast_llama/fast_llama.dart' hide CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_local_ai/src/models/chat.dart';
import 'package:moodiary_local_ai/src/models/inference.dart';
import 'package:moodiary_local_ai/src/models/inference_request.dart';
import 'package:moodiary_local_ai/src/models/llama_runtime.dart';
import 'package:moodiary_local_ai/src/models/local_models.dart';
import 'package:moodiary_local_ai/src/models/model_catalog.dart';
import 'package:moodiary_local_ai/src/models/model_store.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:path/path.dart' as p;

class _Token extends Fake implements CancelToken {
  final cancelled = Completer<void>();
  @override
  void cancel() {
    if (!cancelled.isCompleted) cancelled.complete();
  }
}

class _Http extends Fake implements IHttpClient {
  final urls = <String>[];
  final started = Completer<void>();
  bool block = false;
  final errors = <HttpErrorType>[];
  late String dest;
  int previous = 0;

  @override
  Future<void> downloadFile(
    String url,
    String destPath, {
    required int size,
    required String sha256,
    Map<String, dynamic>? headers,
    void Function(int, int)? onProgress,
    Duration? timeout,
    bool silent = false,
    CancelToken? cancel,
  }) async {
    dest = destPath;
    urls.add(url);
    expect((size, sha256), (10, 'a' * 64));
    final part = File('$dest.part');
    if (part.existsSync()) previous = part.lengthSync();
    part.writeAsStringSync('123');
    if (!started.isCompleted) started.complete();
    if (block) {
      await (cancel! as _Token).cancelled.future;
      throw const HttpException(.unknown, 'cancelled');
    }
    if (errors.isNotEmpty) throw HttpException(errors.removeAt(0), 'test');
    part.writeAsStringSync('1234567890');
    onProgress!(10, 10);
    part.renameSync(dest);
  }
}

class _ChatEngine extends Fake implements LlamaEngine {
  _ChatEngine(
    this.events, {
    this.disposing,
    this.draftPaths,
    this.contextLengths,
    this.loadedPaths,
    this.onLoad,
    this.onDispose,
  });
  final Completer<void>? disposing;
  final List<String> events;
  final List<String?>? draftPaths;
  final List<int?>? contextLengths;
  final List<String>? loadedPaths;
  final void Function(String path)? onLoad;
  final void Function()? onDispose;
  @override
  Future<void> load(
    String path, {
    String? draftPath,
    bool chat = false,
    int? contextLength,
    QwenTemplate? template,
    void Function(double)? onProgress,
  }) async {
    loadedPaths?.add(path);
    draftPaths?.add(draftPath);
    contextLengths?.add(contextLength);
    events.add(
      chat
          ? 'chat'
          : path.contains('rerank')
          ? 'rerank'
          : 'embed',
    );
    onLoad?.call(path);
  }

  @override
  Future<int> count(ChatPrompt prompt, InferenceRequest token) async => 10;

  @override
  Future<List<Float32List>> embed(
    List<String> texts,
    InferenceRequest token,
  ) async {
    return [
      for (final _ in texts) Float32List.fromList([1, 0]),
    ];
  }

  @override
  Future<List<double>> rerank(
    String query,
    List<String> texts,
    InferenceRequest token,
  ) async => List.filled(texts.length, .8);

  @override
  Future<void> dispose() async {
    events.add('dispose');
    onDispose?.call();
    await disposing?.future;
  }
}

class _Engine extends Fake implements LlamaEngine {
  final started = Completer<void>();
  final stopped = Completer<void>();
  @override
  Future<void> load(
    String path, {
    String? draftPath,
    bool chat = false,
    int? contextLength,
    QwenTemplate? template,
    void Function(double)? onProgress,
  }) async {}
  @override
  Future<List<Float32List>> embed(
    List<String> texts,
    InferenceRequest token,
  ) async {
    started.complete();
    await stopped.future;
    throw const LlamaError(kind: .cancelled, message: 'stopped');
  }

  @override
  Future<void> dispose() async => stopped.complete();
}

void main() {
  late Directory temp;
  late _Http http;
  late _Engine engine;
  int available = 100;
  ModelStore create({
    LlamaEngine Function()? factory,
    int gb = 24,
    Duration chatIdle = const Duration(minutes: 10),
    List<CatalogModel>? catalog,
  }) {
    final models = ModelStore(
      root: temp.path,
      http: http,
      prepare: (_) async => available,
      tokenFactory: () async => _Token(),
      engineFactory: factory ?? () => engine,
      chatIdle: chatIdle,
      memory: gb << 30,
      catalog:
          catalog ??
          [
            for (final role in ModelRole.values)
              CatalogModel(role, [
                for (final name in [
                  'weights',
                  if (role == .retrieval) 'reranker',
                ])
                  (
                    name: '$name.gguf',
                    bytes: 10,
                    sha256: 'a' * 64,
                    sources: {.huggingFace: 'first', .modelScope: 'second'},
                  ),
              ]),
          ],
    );
    addTearDown(models.close);
    return models;
  }

  setUp(() {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    available = 100;
    http = _Http();
    engine = _Engine();
    temp = Directory.systemTemp.createTempSync('local-models-');
    addTearDown(() => temp.delete(recursive: true));
  });

  test('switching models retires chat and keeps retrieval loaded', () async {
    final events = <String>[];
    final models = create(factory: () => _ChatEngine(events));
    expect(models.port.value.chat, isNull);
    await models.download(.chat9);
    await models.download(.chat9q6);
    await models.download(.chat27);
    await models.download(.retrieval);
    final port = models.port.value;
    await port.embedder!.embedQuery('query');
    expect(models.installedChats.value, [
      ModelRole.chat9.model,
      ModelRole.chat9q6.model,
    ]);
    for (final id in models.installedChats.value) {
      await port.chat!.countTokens(
        ChatPrompt(id, [], [], true),
        InferenceRequest(),
      );
    }
    await port.embedder!.embedQuery('query');
    expect(events, ['embed', 'chat', 'dispose', 'chat']);
    await models.delete(.chat9);
    await models.delete(.chat9q6);
    expect(models.port.value.chat, isNull);
    expect(models.status(.chat27).value.phase, ModelPhase.installed);
  });

  test(
    'cancelling a switch keeps the next load waiting for retirement',
    () async {
      final events = <String>[];
      final disposing = Completer<void>();
      final models = create(
        factory: () => _ChatEngine(events, disposing: disposing),
      );
      await models.download(.chat9);
      await models.download(.chat9q6);
      final chat = models.port.value.chat!;
      await chat.countTokens(
        ChatPrompt(ModelRole.chat9.model, [], [], true),
        InferenceRequest(),
      );
      final request = InferenceRequest();
      final prompt = ChatPrompt(ModelRole.chat9q6.model, [], [], true);
      final cancelled = expectLater(
        chat.countTokens(prompt, request),
        throwsA(isA<InferenceCancelled>()),
      );
      await Future<void>.delayed(Duration.zero);
      request.cancel();
      await cancelled;
      final retry = chat.countTokens(prompt, InferenceRequest());
      await Future<void>.delayed(Duration.zero);
      expect(events, ['chat', 'dispose']);
      disposing.complete();
      expect(await retry, 10);
      expect(events, ['chat', 'dispose', 'chat']);
    },
  );

  test('retrieval is usable once both files are verified', () async {
    final models = create();
    final state = models.status(.retrieval);
    final phases = [state.value.phase];
    state.addListener(() => phases.add(state.value.phase));
    await Future.wait([
      models.download(.retrieval),
      models.download(.retrieval),
    ]);
    expect(http.urls, ['first', 'first']);
    expect(
      phases,
      orderedEquals(<ModelPhase>[
        .absent,
        .waiting,
        .downloading,
        .verifying,
        .downloading,
        .verifying,
        .installed,
      ]),
    );
    final embedder = models.port.value.embedder!;
    expect(embedder.modelId, 'a' * 64);
    expect(models.port.value.reranker, isNotNull);
    await models.download(.chat9);
    expect(models.port.value.embedder, same(embedder));
    await models.delete(.retrieval);
    expect(models.port.value.embedder, isNull);
    expect(models.port.value.reranker, isNull);
  });

  test('interrupted transfer is inert until manual resume, then uses the same partial', () async {
    final first = create();
    http.block = true;
    final task = first.download(.retrieval);
    await http.started.future;
    await first.pause(.retrieval);
    await task;
    expect(first.status(.retrieval).value.phase, ModelPhase.paused);
    await first.close();
    final resumed = create();
    expect(resumed.status(.retrieval).value.received, 3);
    expect(resumed.status(.retrieval).value.phase, ModelPhase.paused);
    expect(http.urls, hasLength(1));
    expect(resumed.port.value.embedder, isNull);
    http.block = false;
    await resumed.download(.retrieval);
    expect(http.previous, 3);
    await resumed.close();
    final restored = create();
    expect(restored.port.value.embedder, isNotNull);
    expect(http.urls, hasLength(3));
    await restored.close();
    File(http.dest).writeAsStringSync('short');
    expect(create().port.value.embedder, isNull);
  });

  test('disk shortage and damaged files do not try the other source', () async {
    final models = create();
    available = 6;
    await models.download(.retrieval);
    final state = models.status(.retrieval);
    expect(state.value.phase, ModelPhase.diskFull);
    expect(state.value.missing, 14);
    expect(http.urls, isEmpty);
    available = 100;
    http.errors.add(.hashMismatch);
    await models.download(.retrieval);
    expect(state.value.phase, ModelPhase.damaged);
    expect(http.urls, ['first']);
    expect(models.port.value.embedder, isNull);
    await models.delete(.retrieval);
    expect(File('${http.dest}.part').existsSync(), isFalse);
    expect(state.value.phase, ModelPhase.absent);
  });

  test(
    'unknown memory fails closed and dynamic tiering picks recommended role',
    () {
      expect(ModelRole.available(null), isEmpty);
      expect(ModelRole.available(15 << 30), isEmpty);
      expect(ModelRole.available(16 << 30), [ModelRole.chat4, ModelRole.chat9]);

      expect(ModelRole.recommendedFor(null), ModelRole.chat9);
      expect(ModelRole.recommendedFor(16 << 30), ModelRole.chat9);
      expect(ModelRole.recommendedFor(24 << 30), ModelRole.chat9q6);
      expect(ModelRole.recommendedFor(36 << 30), ModelRole.chat27);
      expect(ModelRole.recommendedFor(48 << 30), ModelRole.chat35);
      expect(ModelRole.recommendedFor(64 << 30), ModelRole.chat35q6);
    },
  );

  test('ModelRole scales contextTokens and peakGBAt by physical memory', () {
    expect(ModelRole.retrieval.contextTokens(null), 4096);
    expect(ModelRole.retrieval.contextTokens(64 << 30), 4096);
    expect(ModelRole.chat9.contextTokens(null), 16384);

    // 16 GB
    expect(ModelRole.chat4.contextTokens(16 << 30), 32768);
    expect(ModelRole.chat9.contextTokens(16 << 30), 16384);

    // 24 GB
    expect(ModelRole.chat4.contextTokens(24 << 30), 65536);
    expect(ModelRole.chat9.contextTokens(24 << 30), 65536);
    expect(ModelRole.chat9q6.contextTokens(24 << 30), 32768);

    // 32 GB
    expect(ModelRole.chat4.contextTokens(32 << 30), 65536);
    expect(ModelRole.chat9.contextTokens(32 << 30), 65536);
    expect(ModelRole.chat9q6.contextTokens(32 << 30), 65536);

    // 36 GB
    expect(ModelRole.chat4.contextTokens(36 << 30), 131072);
    expect(ModelRole.chat9.contextTokens(36 << 30), 131072);
    expect(ModelRole.chat9q6.contextTokens(36 << 30), 65536);
    expect(ModelRole.chat27.contextTokens(36 << 30), 32768);

    // 48 GB
    expect(ModelRole.chat4.contextTokens(48 << 30), 131072);
    expect(ModelRole.chat9.contextTokens(48 << 30), 131072);
    expect(ModelRole.chat9q6.contextTokens(48 << 30), 131072);
    expect(ModelRole.chat27.contextTokens(48 << 30), 65536);
    expect(ModelRole.chat35q4.contextTokens(48 << 30), 65536);
    expect(ModelRole.chat35.contextTokens(48 << 30), 65536);

    // 64 GB
    for (final role in ModelRole.chats) {
      expect(role.contextTokens(64 << 30), 131072);
    }

    expect(ModelRole.retrieval.peakGBAt(4096), 0);
    expect(ModelRole.chat4.peakGBAt(16384), closeTo(2.95, 1e-9));
    expect(ModelRole.chat4.peakGBAt(32768), closeTo(2.95 + 0.27, 1e-9));
    expect(ModelRole.chat27.peakGBAt(65536), closeTo(18.5 + 3 * 0.55, 1e-9));
    expect(ModelRole.chat35.peakGBAt(65536), closeTo(27.32 + 3 * 0.28, 1e-9));
    expect(ModelRole.chat35q6.peakGBAt(131072), closeTo(29.9 + 7 * 0.28, 1e-9));
  });

  test(
    'ModelStore passes dynamic contextLength by physical memory tier',
    () async {
      final events = <String>[];
      final contextLengths = <int?>[];
      final models = create(
        gb: 48,
        factory: () => _ChatEngine(events, contextLengths: contextLengths),
      );
      await models.download(.retrieval);
      await models.download(.chat35);
      expect(models.contextTokens(.retrieval), 4096);
      expect(models.contextTokens(.chat35), 65536);
      expect(models.contextTokensFor(ModelRole.chat35.model), 65536);
      expect(models.contextTokensFor('unknown'), localContextTokens);

      final port = models.port.value;
      await port.embedder!.embedQuery('q');
      await port.chat!.countTokens(
        ChatPrompt(ModelRole.chat35.model, [], [], true),
        InferenceRequest(),
      );
      expect(contextLengths, [4096, 65536]);
    },
  );

  test('ModelSource defaults to ModelScope for zh locale and Hugging Face otherwise', () {
    expect(ModelSource.of(null, languageCode: 'zh'), ModelSource.modelScope);
    expect(ModelSource.of('', languageCode: 'zh'), ModelSource.modelScope);
    expect(
      ModelSource.of('huggingFace', languageCode: 'zh'),
      ModelSource.huggingFace,
    );

    expect(ModelSource.of(null, languageCode: 'en'), ModelSource.huggingFace);
    expect(ModelSource.of('', languageCode: 'en'), ModelSource.huggingFace);
    expect(
      ModelSource.of('modelScope', languageCode: 'en'),
      ModelSource.modelScope,
    );
  });

  test(
    'catalog defines draft only on chat27 and templates on all chat models',
    () {
      final byRole = {for (final m in modelCatalog) m.role: m};
      expect(byRole.keys, containsAll(ModelRole.values));
      expect(byRole[ModelRole.chat4]!.template, QwenTemplate.qwen35);
      expect(byRole[ModelRole.chat4]!.draft, isNull);
      expect(byRole[ModelRole.chat27]!.template, QwenTemplate.qwen38);
      expect(byRole[ModelRole.chat27]!.draft, isNotNull);
      expect(byRole[ModelRole.chat27]!.files, hasLength(2));
      expect(byRole[ModelRole.chat35]!.template, QwenTemplate.qwen4);
      expect(byRole[ModelRole.chat35]!.draft, isNull);
      expect(byRole[ModelRole.chat35]!.files, hasLength(2));
    },
  );

  test('48GB Mac keeps retrieval loaded when running chat35 and passes draft only for chat27', () async {
    final events = <String>[];
    final draftPaths = <String?>[];
    ModelFile file(String name) => (
      name: name,
      bytes: 10,
      sha256: 'a' * 64,
      sources: {.huggingFace: 'first', .modelScope: 'second'},
    );
    final models = create(
      gb: 48,
      factory: () => _ChatEngine(events, draftPaths: draftPaths),
      catalog: [
        for (final role in ModelRole.values)
          switch (role) {
            .retrieval => CatalogModel(role, [
              file('embed.gguf'),
              file('rerank.gguf'),
            ]),
            .chat27 => CatalogModel(
              role,
              [file('main27.gguf')],
              draft: file('draft27.gguf'),
              template: .qwen38,
            ),
            .chat35 => CatalogModel(role, [
              file('part1.gguf'),
              file('part2.gguf'),
            ], template: .qwen4),
            _ => CatalogModel(role, [file('weights.gguf')], template: .qwen35),
          },
      ],
    );
    await models.download(.retrieval);
    await models.download(.chat27);
    await models.download(.chat35);
    final port = models.port.value;
    await port.embedder!.embedQuery('q');
    await port.reranker!.rerank('q', ['doc']);
    await port.chat!.countTokens(
      ChatPrompt(ModelRole.chat27.model, [], [], true),
      InferenceRequest(),
    );
    expect(draftPaths.last, endsWith('draft27.gguf'));
    // 28.16 (64K Q8_0 KV) + 1 + 2 * 0.7 = 30.56 GB fits 48 GiB - 10 GiB (40.80 GB),
    // so neither retrieval session is evicted.
    await port.chat!.countTokens(
      ChatPrompt(ModelRole.chat35.model, [], [], true),
      InferenceRequest(),
    );
    expect(draftPaths.last, isNull);
    await port.embedder!.embedQuery('q');
    await port.reranker!.rerank('q', ['doc']);
    expect(events, ['embed', 'rerank', 'chat', 'dispose', 'chat']);
  });

  test('startup cleans stale hash dirs and stranded .importing files', () {
    final stale = Directory(p.join(temp.path, ModelRole.chat9.name, 'old-hash'))
      ..createSync(recursive: true);
    File(p.join(stale.path, 'stale.gguf')).writeAsStringSync('stale');
    final current9 = Directory(
      p.join(temp.path, ModelRole.chat9.name, 'a' * 64),
    )..createSync(recursive: true);
    final stranded = File(p.join(current9.path, 'weights.gguf.importing'))
      ..writeAsStringSync('crashed');

    final models = create(gb: 36);

    expect(stale.existsSync(), isFalse);
    expect(stranded.existsSync(), isFalse);
    expect(models.status(.chat9).value.phase, ModelPhase.absent);
    expect(models.status(.chat9).value.received, 0);
  });

  test(
    'importFiles matches by size and sha256, handles partial/existing/busy',
    () async {
      final payloadMain = utf8.encode('main-model-bytes-27b');
      final payloadDraft = utf8.encode('draft-bytes-dflash2');
      final payload4b = utf8.encode('small-4b-model-payload');
      ModelFile mf(String name, List<int> data) => (
        name: name,
        bytes: data.length,
        sha256: sha256.convert(data).toString(),
        sources: {.huggingFace: 'first', .modelScope: 'second'},
      );
      final models = create(
        gb: 48,
        catalog: [
          for (final role in ModelRole.values)
            switch (role) {
              .chat4 => CatalogModel(role, [
                mf('chat4.gguf', payload4b),
              ], template: .qwen35),
              .chat27 => CatalogModel(
                role,
                [mf('main27.gguf', payloadMain)],
                draft: mf('draft27.gguf', payloadDraft),
                template: .qwen38,
              ),
              _ => CatalogModel(role, [
                (
                  name: 'other.gguf',
                  bytes: 10,
                  sha256: 'a' * 64,
                  sources: {.huggingFace: 'first', .modelScope: 'second'},
                ),
              ]),
            },
        ],
      );

      final srcDir = Directory.systemTemp.createTempSync('import-src-');
      addTearDown(() => srcDir.deleteSync(recursive: true));
      final mainFile = File(p.join(srcDir.path, 'a.gguf'))
        ..writeAsBytesSync(payloadMain);
      final draftFile = File(p.join(srcDir.path, 'b.gguf'))
        ..writeAsBytesSync(payloadDraft);
      final badHashFile = File(p.join(srcDir.path, 'bad.gguf'))
        ..writeAsBytesSync(List.filled(payload4b.length, 0x42));
      final wrongSizeFile = File(p.join(srcDir.path, 'wrong.gguf'))
        ..writeAsBytesSync([1, 2, 3]);

      // Unmatched files are ignored.
      expect(await models.importFiles([badHashFile.path, wrongSizeFile.path]), (
        imported: 0,
        existing: 0,
        failed: 0,
        cancelled: false,
      ));
      expect(models.status(.chat4).value.phase, ModelPhase.absent);

      // Importing 1 of 2 files for chat27 transitions to paused with partial bytes.
      expect(await models.importFiles([mainFile.path]), (
        imported: 1,
        existing: 0,
        failed: 0,
        cancelled: false,
      ));
      expect(models.status(.chat27).value.phase, ModelPhase.paused);
      expect(models.status(.chat27).value.received, payloadMain.length);
      expect(models.installedChats.value, isEmpty);

      // Re-importing main + importing draft reports 1 existing and 1 imported, completing chat27.
      expect(await models.importFiles([mainFile.path, draftFile.path]), (
        imported: 1,
        existing: 1,
        failed: 0,
        cancelled: false,
      ));
      expect(models.status(.chat27).value.phase, ModelPhase.installed);
      expect(models.installedChats.value, [ModelRole.chat27.model]);

      // Busy role is skipped during importFiles; missing path increments failed without aborting batch.
      final chat4File = File(p.join(srcDir.path, 'c.gguf'))
        ..writeAsBytesSync(payload4b);
      http.block = true;
      final dl = models.download(.chat9);
      await http.started.future;
      final dummy9 = File(p.join(srcDir.path, 'd.gguf'))
        ..writeAsBytesSync(List.filled(10, 0x30));
      expect(
        await models.importFiles([
          p.join(srcDir.path, 'missing.gguf'),
          dummy9.path,
          chat4File.path,
        ]),
        (imported: 1, existing: 0, failed: 1, cancelled: false),
      );
      expect(models.status(.chat4).value.phase, ModelPhase.installed);
      await models.pause(.chat9);
      await dl;
    },
  );

  test('importFiles skips unsupported RAM models, detects source mutation, and cancels cleanly on delete', () async {
    final payload4b = utf8.encode('chat4-authentic-bytes');
    final payload27b = utf8.encode('chat27-authentic-bytes-too-big');
    ModelFile mf(String name, List<int> data) => (
      name: name,
      bytes: data.length,
      sha256: sha256.convert(data).toString(),
      sources: {.huggingFace: 'first', .modelScope: 'second'},
    );
    final catalog = [
      for (final role in ModelRole.values)
        switch (role) {
          .chat4 => CatalogModel(role, [
            mf('chat4.gguf', payload4b),
          ], template: .qwen35),
          .chat27 => CatalogModel(role, [
            mf('chat27.gguf', payload27b),
          ], template: .qwen38),
          _ => CatalogModel(role, [
            (
              name: 'other.gguf',
              bytes: 10,
              sha256: 'a' * 64,
              sources: {.huggingFace: 'first', .modelScope: 'second'},
            ),
          ]),
        },
    ];

    final srcDir = Directory.systemTemp.createTempSync('import-edge-');
    addTearDown(() => srcDir.deleteSync(recursive: true));
    final file27 = File(p.join(srcDir.path, '27b.gguf'))
      ..writeAsBytesSync(payload27b);
    final file4 = File(p.join(srcDir.path, '4b.gguf'))
      ..writeAsBytesSync(payload4b);

    Future<int> Function(String)? onPrepare;
    final store16 = ModelStore(
      root: temp.path,
      http: http,
      prepare: (path) =>
          onPrepare != null ? onPrepare(path) : Future.value(1000),
      tokenFactory: () async => _Token(),
      engineFactory: () => engine,
      memory: 16 << 30,
      catalog: catalog,
    );
    addTearDown(store16.close);

    // 1. 16GB Mac ignores chat27 GGUF instead of copying an unusable model.
    expect(await store16.importFiles([file27.path]), (
      imported: 0,
      existing: 0,
      failed: 0,
      cancelled: false,
    ));
    expect(store16.status(.chat27).value.phase, ModelPhase.absent);

    // 2. Source mutation after stat() is caught by single-pass staging hash.
    onPrepare = (_) async {
      file4.writeAsBytesSync(List.filled(payload4b.length, 0x7f));
      return 1000;
    };
    expect(await store16.importFiles([file4.path]), (
      imported: 0,
      existing: 0,
      failed: 0,
      cancelled: false,
    ));
    expect(store16.status(.chat4).value.phase, ModelPhase.absent);

    // 3. Delete called during import cancels staging and leaves model absent.
    file4.writeAsBytesSync(payload4b);
    final inPrepare = Completer<void>();
    final unblockPrepare = Completer<int>();
    onPrepare = (_) {
      inPrepare.complete();
      return unblockPrepare.future;
    };
    final importing = store16.importFiles([file4.path]);
    await inPrepare.future;
    final deleting = store16.delete(.chat4);
    unblockPrepare.complete(1000);
    expect(await importing, (
      imported: 0,
      existing: 0,
      failed: 0,
      cancelled: true,
    ));
    await deleting;
    expect(store16.status(.chat4).value.phase, ModelPhase.absent);
    expect(
      Directory(p.join(temp.path, ModelRole.chat4.name)).existsSync(),
      isFalse,
    );

    // 4. Pausing mid-chunk during a multi-MiB copy aborts isolate cooperatively and cleans temp file.
    final bigBytes = Uint8List(16 << 20);
    for (var i = 0; i < bigBytes.length; i += 4096) {
      bigBytes[i] = i & 0xff;
    }
    final bigSha = sha256.convert(bigBytes).toString();
    final bigSrc = File(p.join(srcDir.path, 'big4b.gguf'))
      ..writeAsBytesSync(bigBytes);
    onPrepare = null;
    final storeMidCancel = ModelStore(
      root: temp.path,
      http: http,
      prepare: (_) async => 1 << 30,
      tokenFactory: () async => _Token(),
      engineFactory: () => engine,
      memory: 16 << 30,
      catalog: [
        for (final role in ModelRole.values)
          CatalogModel(role, [
            (
              name: '${role.name}.gguf',
              bytes: role == .chat4 ? bigBytes.length : 10,
              sha256: role == .chat4 ? bigSha : 'a' * 64,
              sources: {.huggingFace: 'first', .modelScope: 'second'},
            ),
          ]),
      ],
    );
    addTearDown(storeMidCancel.close);
    final hashDir = Directory(p.join(temp.path, ModelRole.chat4.name, bigSha));
    var finished = false;
    final midImport = storeMidCancel
        .importFiles([bigSrc.path])
        .whenComplete(() => finished = true);
    while (!finished &&
        (!hashDir.existsSync() ||
            !hashDir.listSync().any((e) => e.path.endsWith('.importing')))) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    await storeMidCancel.pause(.chat4);
    expect(await midImport, (
      imported: 0,
      existing: 0,
      failed: 0,
      cancelled: true,
    ));
    expect(storeMidCancel.status(.chat4).value.phase, ModelPhase.absent);
    expect(
      hashDir.listSync().where(
        (e) => e.path.endsWith('.importing') || e.path.endsWith('.gguf'),
      ),
      isEmpty,
    );

    // 5. First-time import creates non-existent model/catalog root before prepare(root) runs.
    final freshRoot = p.join(temp.path, 'fresh', 'catalog');
    expect(Directory(freshRoot).existsSync(), isFalse);
    var rootExistedOnPrepare = false;
    final freshStore = ModelStore(
      root: freshRoot,
      http: http,
      prepare: (path) async {
        rootExistedOnPrepare = Directory(path).existsSync();
        return 1 << 30;
      },
      tokenFactory: () async => _Token(),
      engineFactory: () => engine,
      memory: 16 << 30,
      catalog: catalog,
    );
    addTearDown(freshStore.close);
    file4.writeAsBytesSync(payload4b);
    expect(await freshStore.importFiles([file4.path]), (
      imported: 1,
      existing: 0,
      failed: 0,
      cancelled: false,
    ));
    expect(rootExistedOnPrepare, isTrue);
    expect(freshStore.status(.chat4).value.phase, ModelPhase.installed);
  });

  test('warmUpChat loads an installed model once and skips when already loaded or another model is active', () async {
    final events = <String>[];
    final models = create(gb: 24, factory: () => _ChatEngine(events));
    // Uninstalled model is a silent no-op.
    models.warmUpChat(ModelRole.chat4.model);
    await Future<void>.delayed(Duration.zero);
    expect(events, isEmpty);

    await models.download(.chat4);
    await models.download(.chat9);

    // First warmUpChat loads chat4 in background; repeated calls no-op.
    models.warmUpChat(ModelRole.chat4.model);
    models.warmUpChat(ModelRole.chat4.model);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(events, ['chat']);

    // Already-loaded chat4 stays a no-op; warming a different model does not evict chat4.
    models.warmUpChat(ModelRole.chat4.model);
    models.warmUpChat(ModelRole.chat9.model);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(events, ['chat']);
  });

  test('warmUpChat warms a newly selected model after an earlier model unloaded on idle', () async {
    final events = <String>[];
    final loadedPaths = <String>[];
    final firstLoaded = Completer<void>();
    final firstDisposed = Completer<void>();
    final secondLoaded = Completer<void>();
    final models = create(
      gb: 24,
      chatIdle: const Duration(milliseconds: 80),
      factory: () => _ChatEngine(
        events,
        loadedPaths: loadedPaths,
        onLoad: (_) {
          if (!firstLoaded.isCompleted) {
            firstLoaded.complete();
          } else if (!secondLoaded.isCompleted) {
            secondLoaded.complete();
          }
        },
        onDispose: () {
          if (!firstDisposed.isCompleted) firstDisposed.complete();
        },
      ),
    );
    await models.download(.chat4);
    await models.download(.chat9);

    models.warmUpChat(ModelRole.chat4.model);
    await firstLoaded.future;
    expect(events, ['chat']);
    expect(loadedPaths.single, contains(ModelRole.chat4.name));

    // While chat4 is still loaded, warming chat9 is skipped.
    models.warmUpChat(ModelRole.chat9.model);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(events, ['chat']);

    // Once chat4 unloads on idle, warming chat9 succeeds despite the idle session entry.
    await firstDisposed.future;
    expect(events, ['chat', 'dispose']);

    models.warmUpChat(ModelRole.chat9.model);
    await secondLoaded.future;
    expect(events, ['chat', 'dispose', 'chat']);
    expect(loadedPaths, [
      contains(ModelRole.chat4.name),
      contains(ModelRole.chat9.name),
    ]);
  });
}
