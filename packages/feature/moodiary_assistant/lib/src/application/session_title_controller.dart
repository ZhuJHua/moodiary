import 'dart:async';
import 'dart:convert';

import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_models/moodiary_models.dart';

class SessionTitleController {
  final _active = <StreamIterator<AssistantStreamEvent>>{};
  final Set<String> _inFlight = <String>{};

  void cancel() {
    for (final stream in _active) {
      unawaited(stream.cancel());
    }
    _active.clear();
  }

  Future<ChatSession?> maybeTitle({
    required ChatSession session,
    required String firstUserText,
    required AssistantBackend backend,
    required LlmProvider provider,
    required String model,
    AssistantChatContext? chat,
    Duration timeout = assistantTitleTimeout,
  }) async {
    if (session.title.isNotEmpty) return null;
    if (_inFlight.contains(session.id)) return null;
    final seed = firstUserText.trim();
    if (seed.isEmpty) return null;

    final framed =
        'Generate the session title from this JSON array of user messages:\n'
        '${jsonEncode([seed])}';
    if (utf8.encode(framed).length > assistantTitleMaxInputBytes) return null;

    _inFlight.add(session.id);
    try {
      for (var attempt = 0; attempt <= assistantTitleRetries; attempt++) {
        final raw = await _generate(
          backend: backend,
          provider: provider,
          model: model,
          framed: framed,
          chat: chat,
          timeout: timeout,
        );
        final title = raw == null
            ? ''
            : normalizeSessionTitle(raw, maxBytes: assistantTitleMaxBytes);
        if (title.isNotEmpty) {
          return session.copyWith(title: title);
        }
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      _inFlight.remove(session.id);
    }
  }

  Future<String?> _generate({
    required AssistantBackend backend,
    required LlmProvider provider,
    required String model,
    required String framed,
    required AssistantChatContext? chat,
    required Duration timeout,
  }) async {
    final buffer = StringBuffer();
    final deadline = DateTime.timestamp().add(timeout);
    final stream = StreamIterator(
      backend.complete((
        provider: provider,
        model: model,
        systemPrompt: buildTitleSystemPrompt(),
        history: [.user(framed)],
        maxTokens: assistantTitleMaxOutputTokens,
        chat: chat,
      )),
    );
    _active.add(stream);
    try {
      while (true) {
        final remaining = deadline.difference(DateTime.timestamp());
        if (remaining <= Duration.zero) return null;
        if (!await stream.moveNext().timeout(remaining)) break;
        if (stream.current case AssistantTextDelta(:final text)) {
          buffer.write(text);
        }
      }
      if (!_active.contains(stream)) throw const AssistantCancelledException();
      return buffer.toString();
    } on TimeoutException {
      return null;
    } on AssistantCancelledException {
      rethrow;
    } on AssistantNotConfiguredException {
      rethrow;
    } catch (_) {
      if (!_active.contains(stream)) throw const AssistantCancelledException();
      return null;
    } finally {
      _active.remove(stream);
      await stream.cancel();
    }
  }
}

final RegExp _controlCharacter = RegExp(
  r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F-\u009F]',
);

final RegExp _directionalControl = RegExp(
  r'[\u200B\u200E\u200F\u202A-\u202E\u2060-\u2064\u2066-\u206F\uFEFF]',
);

final RegExp _thinkBlock = RegExp(
  r'<think>[\s\S]*?</think>',
  caseSensitive: false,
);

String normalizeSessionTitle(String input, {required int maxBytes}) {
  final body = input.replaceAll(_thinkBlock, '');
  final line = body
      .split('\n')
      .map(
        (e) => e
            .replaceAll(_controlCharacter, '')
            .replaceAll(_directionalControl, '')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim(),
      )
      .firstWhere((e) => e.isNotEmpty, orElse: () => '');
  return _truncateUtf8(line, maxBytes).trimRight();
}

String _truncateUtf8(String input, int maxBytes) {
  if (utf8.encode(input).length <= maxBytes) return input;
  final buffer = StringBuffer();
  var used = 0;
  for (final rune in input.runes) {
    final char = String.fromCharCode(rune);
    final bytes = utf8.encode(char).length;
    if (used + bytes > maxBytes) break;
    buffer.write(char);
    used += bytes;
  }
  return buffer.toString();
}
