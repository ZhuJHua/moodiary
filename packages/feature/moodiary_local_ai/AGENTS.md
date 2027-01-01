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

## Ports and package role

Local AI is `moodiary_local_ai`, which only desktop depends on. It holds the models, semantic search and on-device assistant, and owns `sqlite3_vec` and `fast_llama`, whose crate builds llama.cpp with CMake using Metal for Apple silicon and Vulkan for Windows x64. Shared packages reach it through two ports that are null until an app binds them: `semanticSearchProvider` (`moodiary_data`) and `localAssistantProvider` (`moodiary_agent`). Cloud and on-device chats each implement `AssistantBackend`, which owns prompts, history wording, limits and requests. The shared conversation and its UI go through that interface and `AssistantTraits` and never check which backend is active. Compare against `localProviderId` only to identify the provider itself (`LlmProvider.isLocal`). MCP resolves the current semantic index per tool call so installing or deleting a model preserves the server. Tool searches fall back to keywords without usable vectors and report lower bounds during backfill.

## Local inference

- Install CMake (and the Vulkan SDK on Windows) alongside the Flutter and Rust tools. `fast_llama` builds for Apple silicon Macs (Metal) and Windows x64 (Vulkan, delay-loading `vulkan-1.dll`); `localModelsSupportedProvider` hides local models and leaves the port unavailable on unsupported hardware. Only `moodiary_local_ai` uses `fast_llama`. Keep each model's files together and pin both sources and SHA-256 in its `model_catalog.dart`. The embedder's hash identifies the vector index.
- `modelStoreProvider` owns downloads across settings, search and the assistant start page. Files live under Application Support in `model/catalog/<role>/<hash>/`. Only the verified downloader publishes final filenames. Check sizes at launch and leave partial transfers paused. The Storage page counts these files, and only Local Models deletes them. Data reset stops the sessions and removes the whole model directory.
- The embedder and reranker are one download. `rank` serves the assistant and MCP and leaves judging to the model. `related` serves the search box and results page and needs the reranker. Use a separate `InferenceRequest` for every search. `showSemanticResults` only decides whether the search box and results page list related diaries, never what the assistant or MCP can search. Keyword matches come first and never wait for a model. Related diaries follow them under their own header. Quit waits for model shutdown after flushing edits. Hiding the window keeps downloads alive.
- `QwenChat` renders and tokenizes with the installed model's template. The memory-scaled chat session (16K–128K tokens) is separate from retrieval. Only foreground switches retire another chat model. Retry out-of-memory failures once, only before publishing any generation events. Local models require Apple silicon with at least 16 GB of unified memory, or Windows x64 (AVX2/FMA/F16C + Vulkan 1.2) with at least 6 GB VRAM and 16 GB RAM (or a UMA iGPU with at least 16 GB RAM and a 6 GB Vulkan budget); unknown hardware fails closed via `localHardwareProvider`. On Windows, chat loads pin the selected Vulkan GPU and use `fit_params` for automatic GPU/CPU fitting (reserving VRAM margin for the UI, any DFlash2 draft and, from 12 GB Vulkan VRAM, installed retrieval models not loaded yet); discrete GPUs gate models on VRAM, RAM and combined memory (for MoE expert offload), and retrieval runs on CPU below 12 GB Vulkan VRAM. Chat models with a DFlash2 draft file use it; the others draft with their built-in MTP head if they have one. MoE models that overflow a discrete GPU keep their experts in RAM behind llama.cpp's VRAM expert cache. Chat and retrieval can run concurrently. Wait for retiring sessions before loading chat and cancel pending admissions on request cancellation or session close. On Apple silicon, each model's minimum memory leaves room for both retrieval models.
- A Rust thread owns each loaded model and its GPU (Metal / Vulkan) context, and frees them on `close` or when the handle is finalized, including on hot restart.
