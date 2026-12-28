import 'dart:async';
import 'dart:typed_data';

import 'package:fast_llama/fast_llama.dart';
import 'package:moodiary_logging/moodiary_logging.dart';

import 'chat.dart';
import 'inference.dart';
import 'inference_request.dart';
import 'local_models.dart';

class LlamaEngine {
  LlamaModel? _model;
  CancelToken? _loading;
  Future<void>? _loaded;
  bool _disposed = false;
  late QwenTemplate _template;

  Future<void> load(
    String path, {
    String? draftPath,
    bool chat = false,
    required int contextLength,
    int pendingRetrieval = 0,
    QwenTemplate? template,
    void Function(double)? onProgress,
  }) => _loaded = () async {
    await FastLlama.ensureInitialized();
    if (_disposed) {
      throw const LlamaError(kind: .disposed, message: 'Engine disposed');
    }
    if (chat) {
      _template = template ?? (throw ArgumentError.notNull('template'));
    }
    final cancel = _loading = CancelToken();
    final progress = onProgress == null ? null : RustStreamSink<double>();
    try {
      final loading = LlamaModel.load(
        path: path,
        draftPath: draftPath,
        contextLength: contextLength,
        pendingRetrieval: pendingRetrieval,
        cancel: cancel,
        progress: progress,
      );
      progress?.stream.listen(onProgress);
      _model = await loading;
    } finally {
      _loading = null;
      cancel.dispose();
    }
  }();

  Future<T> _call<T>(
    InferenceRequest request,
    Future<T> Function(LlamaModel, CancelToken) action,
  ) async {
    final cancel = CancelToken();
    request.bind(cancel.cancel);
    try {
      return await action(_model!, cancel);
    } finally {
      request.bind(null);
      cancel.dispose();
    }
  }

  List<PromptPart> _render(ChatPrompt prompt) => _template.render(
    prompt.messages,
    tools: prompt.tools,
    thinking: prompt.thinking,
    systemThinking: prompt.systemThinking,
  );

  Future<int> count(ChatPrompt prompt, InferenceRequest request) => _call(
    request,
    (model, cancel) =>
        model.countTokens(prompt: _render(prompt), cancel: cancel),
  );

  Stream<GenerationEvent> generate(
    ChatPrompt prompt,
    int maxTokens,
    InferenceRequest request, {
    bool greedy = false,
  }) async* {
    final cancel = CancelToken();
    request.bind(cancel.cancel);
    try {
      yield* _model!.generate(
        prompt: _render(prompt),
        maxTokens: maxTokens,
        greedy: greedy,
        cancel: cancel,
      );
    } finally {
      request.bind(null);
      cancel
        ..cancel()
        ..dispose();
    }
  }

  Future<List<Float32List>> embed(
    List<String> texts,
    InferenceRequest request,
  ) => _call(
    request,
    (model, cancel) => model.embed(texts: texts, cancel: cancel),
  );

  Future<List<double>> rerank(
    String query,
    List<String> texts,
    InferenceRequest request,
  ) => _call(
    request,
    (model, cancel) => model.rerank(
      query: query,
      documents: texts,
      budget: 2048,
      cancel: cancel,
    ),
  );

  Future<void> dispose() async {
    _disposed = true;
    _loading?.cancel();
    try {
      await _loaded;
    } catch (_) {}
    final model = _model;
    _model = null;
    await model?.close();
    model?.dispose();
  }
}

class LlamaSession {
  LlamaSession(
    this.path, {
    required this.releaseIdle,
    this.draftPath,
    this.chat = false,
    this.contextLength,
    this.pendingRetrieval,
    this.template,
    this.admit,
    this.create = LlamaEngine.new,
    this.idle = const Duration(minutes: 5),
  });

  final String path;
  final String? draftPath;
  final Future<void> Function() releaseIdle;
  final LlamaEngine Function() create;
  final bool chat;
  final int Function()? contextLength;
  final int Function()? pendingRetrieval;
  final QwenTemplate? template;
  final Future<void> Function(InferenceRequest)? admit;
  final Duration idle;
  LlamaEngine? _engine;
  Future<void>? _loading;
  Future<void>? _closing;
  Timer? _timer;
  final _users = <InferenceRequest>{};
  double? _loadProgress;
  int _queries = 0;
  Completer<void>? _queriesDone;
  bool _closed = false;
  bool get loaded => _engine != null && _loading == null;
  bool get busy => _users.isNotEmpty || _loading != null;

  Future<void> _load(LlamaEngine engine) async {
    _loadProgress = null;
    var active = true;
    try {
      await engine.load(
        path,
        draftPath: draftPath,
        chat: chat,
        contextLength:
            contextLength?.call() ??
            (chat ? localContextTokens : ModelRole.retrievalContextTokens),
        pendingRetrieval: pendingRetrieval?.call() ?? 0,
        template: template,
        onProgress: (fraction) {
          if (!active || _engine != engine) return;
          _loadProgress = fraction;
          for (final user in _users.toList()) {
            if (!user.cancelled) user.onLoadProgress?.call(fraction);
          }
        },
      );
    } catch (_) {
      if (_engine == engine) await _release();
      rethrow;
    } finally {
      active = false;
      if (_engine == engine) {
        _loading = null;
        _loadProgress = null;
      }
    }
  }

  Future<T> run<T>(
    Future<T> Function(LlamaEngine, InferenceRequest) action, {
    InferenceRequest? request,
    bool background = false,
    bool Function()? published,
  }) async {
    if (_closed || request?.cancelled == true) throw InferenceCancelled();
    _timer?.cancel();
    final token = InferenceRequest(onLoadProgress: request?.onLoadProgress);
    _users.add(token);
    var foreground = false;
    void check() {
      if (_closed || token.cancelled) throw InferenceCancelled();
    }

    try {
      request?.bind(() {
        token.cancel();
        // Other callers may still need this load. Retrieval models finish
        // loading, since the next keystroke cancels and asks again.
        if (chat && _loading != null && _users.every((t) => t.cancelled)) {
          unawaited(_release());
        }
      });
      if (admit case final acquire?) {
        await acquire(token);
        check();
      }
      if (!background) {
        foreground = true;
        _queries++;
      }
      for (var attempt = 0; ; attempt++) {
        LlamaEngine? running;
        try {
          if (_closing != null) await _closing;
          check();
          if (_engine == null) {
            final engine = _engine = create();
            _loading = _load(engine);
          } else if (_loading != null && _loadProgress != null) {
            token.onLoadProgress?.call(_loadProgress!);
          }
          if (_loading != null) await _loading;
          while (background && _queries > 0 && !_closed) {
            await (_queriesDone ??= Completer<void>()).future;
          }
          check();
          running = _engine;
          if (running == null) throw InferenceCancelled();
          final result = await action(running, token);
          check();
          return result;
        } on LlamaError catch (e) {
          check();
          // GPU backends can leave their context poisoned after an OOM.
          if ((e.kind == .disposed || e.kind == .outOfMemory) &&
              running != null &&
              running == _engine) {
            await _release();
          }
          if (e.kind == .cancelled) throw InferenceCancelled();
          if (e.kind != .outOfMemory) rethrow;
          if (published?.call() == true) throw InferenceOutOfMemory();
          if (attempt > 0) {
            logger.e('Local inference out of memory after retry', error: e);
            throw InferenceOutOfMemory();
          }
          await releaseIdle();
        }
      }
    } finally {
      request?.bind(null);
      if (foreground && --_queries == 0) {
        _queriesDone?.complete();
        _queriesDone = null;
      }
      _users.remove(token);
      if (_users.isEmpty && !_closed && _engine != null) {
        _timer = Timer(idle, unloadIfIdle);
      }
    }
  }

  Future<void> unloadIfIdle() async {
    if (_users.isEmpty) await _release();
  }

  Future<void> _release() {
    _timer?.cancel();
    final engine = _engine;
    if (engine == null) return _closing ?? Future.value();
    _engine = null;
    _loading = null;
    _loadProgress = null;
    return _closing = engine
        .dispose()
        .catchError((Object e, StackTrace s) {
          logger.e('Model cleanup failed', error: e, stackTrace: s);
        })
        .whenComplete(() {
          _closing = null;
        });
  }

  Future<void> close() {
    _closed = true;
    for (final user in _users.toList()) {
      user.cancel();
    }
    return _release();
  }
}

// A scalar is at most four tokens.
String _bounded(String text, int limit) =>
    text.length <= limit ? text : String.fromCharCodes(text.runes.take(limit));

class QwenEmbedder implements SemanticEmbedder {
  QwenEmbedder(this.session, this.modelId);
  final LlamaSession session;
  @override
  final String modelId;
  @override
  int get dim => 1024;

  static const _instruction =
      'Instruct: Given a search query, retrieve relevant personal diary and note passages that answer or relate to the query\nQuery:';

  @override
  Future<Float32List> embedQuery(String text, {InferenceRequest? request}) =>
      session.run((engine, token) async {
        final rows = await engine.embed([
          _instruction + _bounded(text, 480),
        ], token);
        return rows.single;
      }, request: request);

  @override
  Future<List<Float32List>> embedPassages(
    List<String> texts, {
    InferenceRequest? request,
  }) => session.run(
    (engine, token) =>
        engine.embed([for (final t in texts) _bounded(t, 960)], token),
    request: request,
    background: true,
  );
}

class QwenReranker implements Reranker {
  QwenReranker(this.session);
  final LlamaSession session;

  @override
  Future<List<double>> rerank(
    String query,
    List<String> candidates, {
    InferenceRequest? request,
  }) => session.run(
    (engine, token) => engine.rerank(_bounded(query, 400), [
      for (final doc in candidates) _bounded(doc, 960),
    ], token),
    request: request,
  );
}
