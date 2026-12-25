import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../models/chat.dart';
import '../models/inference.dart';
import '../models/inference_request.dart';
import 'local_prompt.dart';

const localReplyTokens = 3072;

int localReplyTokensFor(int contextTokens) {
  if (contextTokens >= 65536) return 8192;
  if (contextTokens >= 32768) return 4096;
  return localReplyTokens;
}

class _ContextFull implements Exception {
  @override
  String toString() => l10n.assistant.localContextFull;
}

class _OutOfMemory implements Exception {
  @override
  String toString() => l10n.assistant.localOOM;
}

const _writes = {'create', 'edit', 'save_memory'};
const _answerNow =
    'Answer now using only what you have. Do not search again. Say what is missing.';
const _truncatedMarker = '[truncated to fit context]';
final _attachedFileBlock = RegExp(
  r'(Attached file "[^\n]+":\n(`{4,})[^\n]*\n)',
);

typedef LocalResult = ({String record, String content, List<String> diaries});
typedef LocalAction = ({ChatRow arguments, Future<LocalResult> Function() run});
typedef LocalDispatch = Future<LocalAction> Function(
  String name,
  ChatRow args,
  List<String> diaryIds,
  int contextTokens,
);

class LocalChatRequest {
  LocalChatRequest({
    required this.model,
    required this.systemPrompt,
    required this.history,
    this.systemContext = '',
    this.context = '',
    this.diaryIds = const [],
    this.contextTokens = localContextTokens,
    int? maxTokens,
    this.tools = const [],
    this.thinking = true,
    this.systemThinking,
    this.background = false,
    this.allowTrim = true,
    this.toolGate,
    AssistantTurnControl? control,
  }) : maxTokens = maxTokens ?? localReplyTokensFor(contextTokens),
       control = control ?? AssistantTurnControl();

  final String model;
  final String systemPrompt;
  final List<AssistantMessage> history;

  /// Appended to [systemPrompt], staying stable across turns to preserve the
  /// KV prefix cache.
  final FutureOr<String> systemContext;

  /// Placed before the last message (e.g. one-off background task framing).
  final FutureOr<String> context;

  /// What the aliases d1, d2… in [history] stand for.
  final List<String> diaryIds;
  final int contextTokens;
  final int maxTokens;

  /// Schemas shown to the model.
  final List<ChatRow> tools;
  final bool thinking;
  final bool? systemThinking;

  /// Never runs [tools]. They stay in the prompt so that it starts like the
  /// chat's and keeps its cache.
  final bool background;

  /// Whether [fit] may drop earlier turns or truncate messages to fit context.
  final bool allowTrim;
  final AssistantToolGate? toolGate;
  final AssistantTurnControl control;
}

class LocalChatService {
  LocalChatService(this.port, this.dispatch, this.installed);
  final ChatGeneration? Function() port;
  final LocalDispatch dispatch;
  final ValueListenable<List<String>> installed;

  Stream<AssistantStreamEvent> chat(LocalChatRequest request) {
    late final StreamController<AssistantStreamEvent> output;
    final stop = InferenceRequest(
      background: request.background,
      onLoadProgress: (fraction) {
        if (output.hasListener && !output.isClosed) {
          output.add(AssistantPreparing(fraction, loading: true));
        }
      },
    );
    final halted = Completer<bool>();
    void halt() {
      stop.cancel();
      if (!halted.isCompleted) halted.complete(false);
    }

    void modelsChanged() {
      if (!installed.value.contains(request.model)) request.control.stop();
    }

    request.control.cancel = halt;
    Future<void> start() async {
      try {
        final engine = port();
        if (engine == null || !installed.value.contains(request.model)) {
          throw const AssistantNotConfiguredException();
        }
        installed.addListener(modelsChanged);
        await _LocalRun(
          engine,
          dispatch,
          request,
          stop,
          halted.future,
          output.add,
        ).run();
      } catch (e, s) {
        if (!stop.cancelled) {
          output.addError(switch (e) {
            InferenceCancelled() => const AssistantCancelledException(),
            InferenceOutOfMemory() => _OutOfMemory(),
            _ => e,
          }, s);
        }
      } finally {
        installed.removeListener(modelsChanged);
        request.control.cancel = null;
        await output.close();
      }
    }

    output = StreamController(onListen: start, onCancel: halt);
    return output.stream;
  }
}

typedef _DraftedCall = ({ChatCall call, String callId});

typedef _Round = ({
  String text,
  String reasoning,
  List<_DraftedCall> batch,
  bool malformed,
  ChatUsage? usage,
});

class _LocalRun {
  _LocalRun(
    this.engine,
    this.prepare,
    this.request,
    this.stop,
    this.halted,
    this.emit,
  );
  final ChatGeneration engine;
  final LocalDispatch prepare;
  final LocalChatRequest request;
  final InferenceRequest stop;
  final Future<bool> halted;
  final void Function(AssistantStreamEvent) emit;
  final rows = <ChatRow>[];
  late int questionIndex;
  final seen = <String>{};
  final calls = <String>{};
  late final ids = [...request.diaryIds];
  late final runsTools = request.tools.isNotEmpty && !request.background;
  late final _toolSchemas = {
    for (final t in request.tools)
      ((t['function'] as Map)['name'] as String): t['function']! as ChatRow,
  };
  late final _toolsChars = request.tools.isEmpty
      ? 0
      : jsonEncode(request.tools).length;

  /// The longest prompt before trimming, which tells when to compact.
  var asked = 0;

  void check() {
    if (stop.cancelled) throw InferenceCancelled();
  }

  Future<void> run() async {
    final systemContext = await request.systemContext;
    check();
    final context = await request.context;
    check();
    final systemPrompt = systemContext.isEmpty
        ? request.systemPrompt
        : request.systemPrompt.isEmpty
        ? systemContext
        : '${request.systemPrompt}\n\n$systemContext';
    rows.add({'role': 'system', 'content': systemPrompt});
    for (final (i, m) in request.history.indexed) {
      final prefix = i == request.history.length - 1 && context.isNotEmpty
          ? '$context\n\n'
          : '';
      rows.add({'role': m.role.name, 'content': '$prefix${m.content}'});
    }
    // A forced answer can append another user row after this question.
    questionIndex = rows.lastIndexWhere((row) => row['role'] == 'user');
    var empty = 0, input = 0, output = 0;
    var warned = false, force = false;
    final budget = request.maxTokens.clamp(
      1,
      localReplyTokensFor(request.contextTokens),
    );
    rounds:
    for (var round = 1; round <= 8; round++) {
      check();
      emit(const AssistantPreparing(0));
      final finalRound = force || round == 8;
      final prompt = await fit(finalRound ? [] : request.tools, budget);
      check();
      final (:text, :reasoning, :batch, :malformed, :usage) = await _stream(
        prompt,
        budget,
        round: round,
        draftTools: runsTools && !finalRound,
        warned: warned,
      );
      if (usage case final u?) {
        asked = max(asked, u.input);
        input += u.input;
        output += u.output;
      }
      final called = batch.isNotEmpty || malformed;
      final cutCall = called && usage?.truncated == true;
      if (warned) batch.removeWhere((e) => !_writes.contains(e.call.name));
      final blocked = warned && batch.isEmpty;
      if (!cutCall && called && (blocked || finalRound || !runsTools)) {
        emit(const AssistantStreamEvent.turnDiscarded(keepsReasoning: false));
        if (!finalRound && runsTools) {
          force = true;
          rows.add({'role': 'user', 'content': _answerNow});
          continue;
        }
      }
      emit(
        AssistantStreamEvent.turn(
          finishReason: cutCall
              ? 'tool_error'
              : usage?.truncated == true
              ? 'length'
              : called
              ? 'tool_calls'
              : 'stop',
          inputTokens: asked,
        ),
      );
      if (cutCall) {
        emit(const AssistantStreamEvent.turnDiscarded(keepsReasoning: false));
        emit(AssistantStreamEvent.text(l10n.assistant.localCallTooLong));
        break;
      }
      if (!called || finalRound || !runsTools) {
        if ((called || text.trim().isEmpty) && runsTools) {
          if (!finalRound && !called) {
            force = true;
            rows.add({'role': 'user', 'content': _answerNow});
            continue;
          }
          emit(AssistantStreamEvent.text(l10n.assistant.localNoAnswer));
        }
        break;
      }
      final before = seen.length;
      final results = <ChatRow>[];
      final functions = <ChatRow>[];
      var write = false, corrected = false;
      for (final (:call, :callId) in batch) {
        check();
        try {
          final args = _parse(call);
          final key = jsonEncode([
            call.name,
            {for (final k in args.keys.toList()..sort()) k: args[k]},
          ]);
          var content = 'Already called. Use the previous result.';
          if (calls.add(key)) {
            final result = await _execute(call.name, args, callId);
            if (result == null) break rounds;
            content = result;
            write |= _writes.contains(call.name);
          }
          functions.add({'name': call.name, 'arguments': args});
          results.add({'role': 'tool', 'content': content});
        } on FormatException catch (e) {
          if (corrected) continue;
          corrected = true;
          functions.add({'name': call.name, 'arguments': call.arguments});
          results.add({'role': 'tool', 'content': 'Failed: ${e.message}'});
        }
      }
      if (malformed && !corrected) {
        functions.add({'name': 'invalid', 'arguments': {}});
        results.add({
          'role': 'tool',
          'content': 'Malformed call. Follow the tool schema.',
        });
      }
      empty = write || before != seen.length ? 0 : empty + 1;
      warned = empty >= 2 || round >= 6;
      if (warned) {
        results.last['content'] = "${results.last['content']}\n$_answerNow";
      }
      rows.add({
        'role': 'assistant',
        'content': text,
        'reasoning_content': reasoning,
        'tool_calls': functions,
      });
      rows.addAll(results);
    }
    emit(AssistantStreamEvent.usage(input, output));
  }

  Future<_Round> _stream(
    ChatPrompt prompt,
    int budget, {
    required int round,
    required bool draftTools,
    required bool warned,
  }) async {
    final text = StringBuffer(), reasoning = StringBuffer();
    final batch = <_DraftedCall>[];
    var started = false, malformed = false;
    var draftIndex = 0;
    String? pendingCallId;
    ChatUsage? usage;
    await for (final event in engine.generate(
      prompt,
      stop,
      maxTokens: budget,
    )) {
      check();
      switch (event) {
        case ChatProgress():
          emit(AssistantPreparing(event.fraction));
        case ChatReasoning():
          reasoning.write(event.text);
          emit(AssistantStreamEvent.reasoning(event.text));
        case ChatThinkingDone():
          emit(const AssistantStreamEvent.tool());
        case ChatText():
          text.write(event.text);
          final delta = started ? event.text : event.text.trimLeft();
          if (delta.isNotEmpty) {
            started = true;
            emit(AssistantStreamEvent.text(delta));
          }
        case ChatToolDrafting(:final name):
          pendingCallId = null;
          if (!draftTools) break;
          final mapped = localToolIds[name];
          if (mapped == null ||
              !_toolSchemas.containsKey(name) ||
              (warned && !_writes.contains(name))) {
            break;
          }
          final callId = 'local-$round-${draftIndex++}';
          pendingCallId = callId;
          emit(const AssistantStreamEvent.tool());
          emit(
            AssistantStreamEvent.toolStarted(
              callId: callId,
              name: mapped,
              argsJson: '',
            ),
          );
        case ChatCall():
          final callId = pendingCallId ?? 'local-$round-${draftIndex++}';
          pendingCallId = null;
          batch.add((call: event, callId: callId));
        case ChatMalformed():
          pendingCallId = null;
          malformed = true;
        case ChatUsage():
          usage = event;
      }
    }
    check();
    return (
      text: text.toString(),
      reasoning: reasoning.toString(),
      batch: batch,
      malformed: malformed,
      usage: usage,
    );
  }

  /// What the model reads back, or null when the user declined the call.
  Future<String?> _execute(String tool, ChatRow args, String callId) async {
    final action = await prepare(tool, args, ids, request.contextTokens);
    check();
    final name = localToolIds[tool]!;
    final json = jsonEncode(action.arguments);
    final isWrite = _writes.contains(tool);
    emit(const AssistantStreamEvent.tool());
    emit(
      AssistantStreamEvent.toolStarted(
        callId: callId,
        name: name,
        argsJson: json,
      ),
    );
    final allowed = await Future.any([
      request.toolGate!(callId, name, json),
      halted,
    ]);
    check();
    if (!allowed) {
      emit(
        AssistantStreamEvent.toolFinished(
          callId: callId,
          result: assistantToolSkippedResult(name),
        ),
      );
      // A model can claim success even after the user declined the change.
      emit(const AssistantStreamEvent.turnDiscarded(keepsReasoning: false));
      emit(AssistantStreamEvent.text(l10n.assistant.localSkipped));
      return null;
    }
    String record, content;
    try {
      request.control.writing = isWrite;
      final result = await action.run();
      if (!isWrite) check();
      record = result.record;
      content = result.content;
      seen.addAll(result.diaries);
    } catch (_) {
      check();
      record = content =
          'Failed: could not complete $name. Do not assume success.';
    }
    emit(AssistantStreamEvent.toolFinished(callId: callId, result: record));
    // Deliver the committed result before Stop can detach the listener.
    if (isWrite) await Future<void>.value();
    request.control.writing = false;
    check();
    return content;
  }

  ChatRow _parse(ChatCall call) {
    final fn = _toolSchemas[call.name];
    if (fn == null) {
      throw const FormatException('Unknown tool. Use a listed function.');
    }
    final schema = fn['parameters'] as Map;
    final properties = schema['properties'] as Map;
    final args = <String, Object?>{};
    final rawArguments =
        call.name == 'read' &&
            !call.arguments.containsKey('ids') &&
            call.arguments.containsKey('id')
        ? {
            for (final entry in call.arguments.entries)
              if (entry.key != 'id') entry.key: entry.value,
            'ids': jsonEncode([call.arguments['id']]),
          }
        : call.arguments;
    for (final entry in rawArguments.entries) {
      final spec = properties[entry.key] as Map?;
      if (spec == null) {
        throw FormatException('Unknown parameter ${entry.key}.');
      }
      final value = entry.value;
      if (spec['enum'] case final List allowed when !allowed.contains(value)) {
        throw FormatException('Use one of $allowed.');
      }
      args[entry.key] = switch (spec['type']) {
        'integer' =>
          int.tryParse(value) ??
              (throw const FormatException('Expected integer.')),
        'array' => switch (jsonDecode(value)) {
          final List items when items.every((x) => x is String) =>
            items.cast<String>(),
          _ => throw const FormatException('Expected an array of names.'),
        },
        _ => value,
      };
    }
    for (final key in schema['required'] as List? ?? const []) {
      if (!args.containsKey(key)) throw FormatException('Missing $key.');
    }
    return args;
  }

  Future<ChatPrompt> fit(List<ChatRow> schemas, int budget) async {
    var first = true;
    while (true) {
      check();
      final prompt = ChatPrompt(
        request.model,
        List.of(rows),
        schemas,
        request.thinking,
        systemThinking: request.systemThinking,
      );
      if (first) {
        first = false;
        final estimatedChars =
            jsonEncode(rows).length +
            (schemas.isEmpty ? 0 : _toolsChars) +
            1200;
        if (estimatedChars * 2 + budget <= request.contextTokens) return prompt;
      }
      final size = await engine.countTokens(prompt, stop);
      asked = max(asked, size);
      if (size + budget <= request.contextTokens) return prompt;
      if (!request.allowTrim) throw _ContextFull();
      if (questionIndex > 1) {
        var next = 2;
        while (next < questionIndex && rows[next]['role'] != 'user') {
          next++;
        }
        rows.removeRange(1, next);
        questionIndex -= next - 1;
        continue;
      }
      (int, String)? largest(String role) {
        (int, String)? found;
        var length = 256;
        for (var i = 2; i < rows.length; i++) {
          if (rows[i]['role'] != role) continue;
          for (final field in ['content', 'reasoning_content']) {
            final text = rows[i][field] as String?;
            if (text != null && text.length > length) {
              found = (i, field);
              length = text.length;
            }
          }
        }
        return found;
      }

      final (index, field) =
          largest('tool') ?? largest('assistant') ?? (1, 'content');
      final text = rows[index][field] as String;
      if (index == 1 && field == 'content') {
        final trimmed = _trimAttachedFiles(text);
        if (trimmed != null) {
          rows[index] = {...rows[index], field: trimmed};
          continue;
        }
      }
      if (text.length <= 256) throw _ContextFull();
      final clipped = String.fromCharCodes(
        text.runes.take(text.runes.length ~/ 3),
      );
      rows[index] = {
        ...rows[index],
        field: [
          clipped,
          _truncatedMarker,
          if (text.endsWith(_answerNow)) _answerNow,
        ].join('\n'),
      };
    }
  }

  /// Trims only fenced attached-file bodies so the trailing user question stays
  /// intact. Throws [_ContextFull] once no file body remains to trim.
  String? _trimAttachedFiles(String text) {
    final first = _attachedFileBlock
        .allMatches(text)
        .where(
          (m) =>
              m.start == 0 ||
              (m.start >= 2 && text.startsWith('\n\n', m.start - 2)),
        )
        .firstOrNull;
    if (first == null) return null;
    final files = <({String open, String body, String close})>[];
    var pos = first.start;
    while (true) {
      final match = _attachedFileBlock.matchAsPrefix(text, pos);
      if (match == null) break;
      final open = match.group(1)!;
      final close = '\n${match.group(2)!}';
      final closeStart = text.indexOf(close, match.end);
      if (closeStart < 0) return files.isEmpty ? null : throw _ContextFull();
      final closeEnd = closeStart + close.length;
      if (closeEnd != text.length && !text.startsWith('\n\n', closeEnd)) {
        return files.isEmpty ? null : throw _ContextFull();
      }
      files.add((
        open: open,
        body: text.substring(match.end, closeStart),
        close: close,
      ));
      pos = closeEnd;
      if (!text.startsWith('\n\nAttached file "', pos)) break;
      pos += 2;
    }
    if (files.isEmpty) return null;

    String untrimmed(String body) {
      if (body == _truncatedMarker) return '';
      const suffix = '\n$_truncatedMarker';
      return body.endsWith(suffix)
          ? body.substring(0, body.length - suffix.length)
          : body;
    }

    var pick = -1;
    var best = 0;
    for (var i = 0; i < files.length; i++) {
      final len = untrimmed(files[i].body).length;
      if (len > best) {
        best = len;
        pick = i;
      }
    }
    if (pick < 0) throw _ContextFull();
    final raw = untrimmed(files[pick].body);
    final keep = raw.runes.length ~/ 3;
    final nextBody = keep == 0
        ? _truncatedMarker
        : '${String.fromCharCodes(raw.runes.take(keep))}\n$_truncatedMarker';
    files[pick] = (
      open: files[pick].open,
      body: nextBody,
      close: files[pick].close,
    );
    final rebuilt = [for (final f in files) '${f.open}${f.body}${f.close}']
        .join('\n\n');
    return '${text.substring(0, first.start)}$rebuilt${text.substring(pos)}';
  }
}
