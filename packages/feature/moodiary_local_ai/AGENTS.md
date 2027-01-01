# moodiary_local_ai: on-device AI

Only desktop depends on this package. Shared packages reach it through two ports that are null until an app binds them: `semanticSearchProvider` (`moodiary_data`) and `localAssistantProvider` (`moodiary_agent`). `src/models` imports no other folder, and `src/search` imports only `models`.

## Models

- Keep each model's files together and pin both download sources and the SHA-256 in `model_catalog.dart`. The embedder's hash identifies the vector index.
- Only the verified downloader publishes final filenames. Partial transfers stay paused at launch. Only the Local Models page and a data reset delete model files.
- Unsupported or unknown hardware fails closed through `localHardwareProvider`.
- Retry an out-of-memory failure once, and only before any generation event is published.
- Wait for retiring sessions before loading a chat model. Cancel pending admissions when a request is cancelled or a session closes. Only foreground switches retire another chat model.
- Quit flushes edits first, then waits for model shutdown.

## Search

- `rank` serves the assistant and MCP and leaves judging to the model. `related` serves the search UI and needs the reranker. Use a new `InferenceRequest` for every search.
- Keyword matches come first and never wait for a model. Without usable vectors, tools fall back to keywords; during backfill they report lower bounds.
- `showSemanticResults` affects only the search UI, never what the assistant or MCP can search.
- MCP resolves the current index on every tool call, so installing or deleting a model does not restart the server.

## Assistant

- `moodiary.local` is synthesized from the installed models; keep it out of the provider table. A chat that moved here stays local.
- Keep the system prompt and tool schemas within 1,500 tokens. Per-conversation context is pinned there for each local day to keep the KV prefix cache. The clock time goes with each user message, or it would go stale.
- Titles reuse the chat's system prompt and schemas so the next message hits the cache. Compaction uses its own prompt, because under the chat's prompt summaries lose the user's preferences.
- Near the context limit, drop complete earlier turns, then clip tool results, then shorten the question. Report the length before trimming, or a trimmed chat never compacts. Never dispatch or retry a truncated tool call.
- Memory writes need approval in every mode except full. A decline ends the turn with an app-written reply, so the model cannot claim the write succeeded.
- Stop cancels queued writes and keeps committed tool results. Tool rounds are bounded: two rounds without new diaries, or round six, asks for a final answer, and eight is the limit.
