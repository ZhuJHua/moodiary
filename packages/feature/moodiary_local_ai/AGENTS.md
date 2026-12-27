# moodiary_local_ai: on-device AI conventions

- `src/models`: catalog, downloads, the llama.cpp runtime and the embedding, reranking and chat contracts. It imports none of the other folders.
- `src/search`: chunking, the vector index, its queue and `HybridSearch`. It imports only `models`.
- `src/assistant` and `src/presentation`: the assistant backend and the settings pages.

Other packages test against the `SemanticSearch` port. Tests of the index and ranking live here.

## Assistant

`DeviceAssistant` is the on-device `AssistantBackend`. It words the prompt, turn context and history itself (`local_prompt.dart`) and runs the tool loop in `LocalChatService`.

## Models and chats

- `moodiary.local` is synthesized from installed chat models supported on this device. Keep it out of the provider table. A chat that moved here stays local.
- Replies default to thinking on all chat roles, and every chat role can toggle thinking off. Titles and compaction run after replies with the same model, without thinking or tool calls, and a new message cancels them. A title keeps the chat's system prompt, session context, and schemas, so the next message reuses its cache. Compaction uses its own prompt: under the chat's, summaries lose the user's preferences.
- Use the current semantic index for both tools and turn context.

## Prompt and context

- Keep the system prompt and eight schemas within 1,500 tokens. Pin session turn context (date, memory/search status, and category/tag priors) in the system prompt per conversation and local day to preserve the KV prefix cache. The clock time goes with each user message as its own send time, never in the system prompt, where it would go stale.
- Context window (16K–128K), reply budget (3,072–8,192 tokens, including reasoning), and per-entry read cap scale with hardware memory (`localHardwareProvider`: unified RAM on macOS, VRAM and RAM on Windows) and model role. Skip pre-flight token counting when character length is well inside the window (using generation's prompt token count); near the limit, count rendered tokens through the chat port, drop only complete earlier turns, then clip large tool results before shortening the current question. Report the length before trimming, or a trimmed chat never compacts. Never dispatch or retry a truncated tool call.

## Tools

- `LocalTools` maps conversation-scoped diary aliases and names to the shared tool definitions. Persist canonical arguments and results for cards and citations.
- Memory writes require approval in every mode except full. Removing the active model stops the batch. Stop cancels queued writes and preserves committed tool results. A decline ends the turn with an app-generated acknowledgement so the model cannot report a skipped write as successful.
- Deduplicate calls within a turn. After two read rounds without new diaries or at round six, ask for a final answer. Allow requested writes through the gate and finish within eight rounds.
