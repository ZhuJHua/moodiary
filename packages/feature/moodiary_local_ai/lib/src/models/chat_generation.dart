import 'dart:async';

import 'package:fast_llama/fast_llama.dart';

import 'chat.dart';
import 'chat_parser.dart';
import 'inference_request.dart';
import 'llama_runtime.dart';

class QwenChat implements ChatGeneration {
  QwenChat(this.session);
  final Future<LlamaSession> Function(String, bool) session;

  @override
  Future<int> countTokens(ChatPrompt prompt, InferenceRequest request) async =>
      (await session(
        prompt.model,
        request.background,
      )).run((engine, token) => engine.count(prompt, token), request: request);

  @override
  Stream<ChatOutput> generate(
    ChatPrompt prompt,
    InferenceRequest request, {
    required int maxTokens,
  }) {
    late final StreamController<ChatOutput> out;
    Future<void> run() async {
      try {
        final s = await session(prompt.model, request.background);
        var published = false;
        await s.run(
          (engine, token) async {
            ChatUsage? usage;
            Stream<String> pieces() async* {
              await for (final e in engine.generate(
                prompt,
                maxTokens,
                token,
                greedy: request.background,
              )) {
                switch (e) {
                  case GenerationEvent_Text(:final text):
                    yield text;
                  case GenerationEvent_Progress(:final processed, :final total):
                    out.add(ChatProgress(processed / total));
                  case GenerationEvent_Finished():
                    usage = ChatUsage(
                      e.promptTokens,
                      e.generatedTokens,
                      truncated: e.truncated,
                    );
                  case GenerationEvent_Failed(:final error):
                    throw error;
                }
              }
            }

            await for (final e in parseChat(
              pieces(),
              thinking: prompt.thinking,
            )) {
              published = true;
              out.add(e);
            }
            if (usage != null) out.add(usage!);
          },
          request: request,
          published: () => published,
        );
      } catch (e, s) {
        out.addError(e, s);
      } finally {
        await out.close();
      }
    }

    out = StreamController(
      onListen: run,
      onCancel: () {
        if (!out.isClosed) request.cancel();
      },
    );
    return out.stream;
  }
}
