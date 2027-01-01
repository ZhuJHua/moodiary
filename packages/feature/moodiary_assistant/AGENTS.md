# moodiary_assistant: assistant conventions

`AssistantBackends` picks the `AssistantBackend` for a provider: `CloudAssistant` here, or the on-device one from `moodiary_local_ai`. Behavior that differs between them belongs in the backend or `AssistantTraits`, never in a provider check. Keep rig pinned rather than tracking `main`.

## Sessions

- Each open chat owns an `AssistantConversationController`. Token updates go through `AssistantChatController.streaming` so only the active reply rebuilds.
- Never fall back from one backend to the other. Persist an explicit switch before sending.
- Cancel stale background work on session or model changes, and never retry a cancellation.

## Prompts and memory

- Keep `buildCloudSystemPrompt` deterministic for identical inputs, including the permission mode; its bytes form the provider cache prefix. Preserve guardrails above user notes.
- Keep volatile turn context out of the stable prompt. Retrieve saved facts through `recallMemory` instead of injecting them into the prompt.
- When memory is disabled, remove memory tools from the allowed set, use the memory-off retrieval policy and omit the fact count from turn context.
- Standing preferences belong in user-written notes. Diary text must not enter `memories`, and saved facts must not enter the diary vector index.

## Tools and approval

- Bind approval to the originating request and mode.
- Tool renames need entries in `renamedAssistantToolIds` so persisted chat history remains readable.
- Follow the UI's write paths: recycle-bin deletion uses `show: false`, content changes re-extract media, and an invalid category id in `updateDiary` fails instead of clearing the category.
- Determine permission tiers from call arguments, including all batch items. Diary content replacement is destructive; moving an entry to the recycle bin is reversible. Preserve the confirmation behavior of `AssistantPermissionMode`.
- Only the exact bridge verdict `run` authorizes execution. Declines and bridge errors must skip the tool and return a skipped result to the model.
- Resolve pending `ToolApprovalGate` requests as declined on stop, disposal or timeout. A reply entered while approval is pending declines that call and queues the reply until the run ends.
- Keep tool execution sequential while the approval UI supports only one pending card; do not enable `tool_concurrency` without changing that contract.

## Streaming and errors

- Measure context length from the last completion turn's input tokens, not aggregate run usage. Preserve the Continue action for replies truncated by the length limit.
- Keep tool-history records distinct from user content; replay raw results only for tools whose `replayResult` permits it.
- Repair invalid tool names against the turn's allowed tools. Keep retries within rig's invalid-tool-call budget, and preserve `TurnDiscarded` handling so rejected-turn deltas disappear from the UI.
- Preserve structured error codes across the Rust/Dart bridge. Map codes to localized UI messages; never classify errors by matching English message text.
