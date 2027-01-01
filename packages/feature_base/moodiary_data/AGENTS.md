# moodiary_data: repository and state boundary conventions

## Three rules

1. **Riverpod owns the database and repositories.** `moodiaryDatabaseAsyncProvider` opens and owns the database; `moodiaryDatabaseProvider` exposes it synchronously after startup. Repository providers in `data_providers.dart` watch it and inject it through constructors. Define narrow ports on the consumer side when a second implementation is needed.
2. **Give cross-page state the right lifetime.** `openDiaryRegistryProvider`, `syncPendingStateProvider` and `syncDirtyDiaryIdsProvider` are keepAlive providers/notifiers in the app scope. Widgets watch providers or receive values from the host; do not read global KV imperatively in a shared widget.
3. **Place providers with their responsibility.** Infrastructure, database, repository, service and cross-feature domain providers belong in `data/`, `application/` or directly under `src/`. Page controllers and view-local state belong in `presentation/` or `application/`.

Before changing the schema, read the `moodiary-db-migration` skill (`.agents/skills/moodiary-db-migration/SKILL.md`).

## Hard facts

- Generated providers auto-dispose by default. Use keepAlive for app-lifetime resources; register cleanup with `ref.onDispose`.
- Capture `final operationRef = ref;` before an `await`. Check `operationRef.mounted` before using the result; in `LoadMoreMixin`, check again after reading `state`, since that read can flush a rebuild.
- Enable `PRAGMA foreign_keys = ON` in repository tests that rely on cascades.
- The `key` column must be written `"key"`. The memories body column is `content`.
- Automatic provider retry is off in both apps; surface failures instead.
- **Error convention: repositories throw, callers catch as needed and at least `logger.e`**, so a library failure never masquerades as an empty list.

## Three shapes of change notification (pick by table, do not mix)

- **Large lists / paging / offsets that must track the DB** (Diary/Category): typed domain events plus in-memory `applyXxxEvent` increments, no re-query. A subscription that receives an event while state is still loading must set a missed flag and re-query once after the first query (`LoadMoreMixin.markMissedEvent`). Aggregate consumers debounce by 200ms. **Paging alignment contract**: the SQL `ORDER BY ..., id DESC` must match `diarySortComparator`'s field order field for field (id = uuid v7, ordered by creation time).
- **Small tables** (ChatSession/LlmProvider scale): a `Stream<void>` signal plus a full re-query; do not build event types and in-memory increments for them.
- **Following a single object**: subscribe to `diaryEvents` filtered by id (EditController), because SQLite has no row-level watch.

## Write-path discipline

- **The FTS5 index is not written from Dart.** `diary_fts` is external content over `diaries` and three triggers (`diary_fts_ai/ad/au`) keep it in sync, so any write that touches the row indexes itself, inside whatever transaction it ran in. `diary_fts_au` carries a `WHEN old.content_text IS NOT new.content_text OR old.tags_text IS NOT new.tags_text` guard because `_upsertRow` is a whole-row upsert: without it every `show` toggle would re-tokenize. Full rebuild is one statement, `INSERT INTO diary_fts(diary_fts) VALUES('rebuild')`.
- The tokenizer is **not in this repo**: [`sqlite3_simple`](https://github.com/ZhuJHua/sqlite3_simple), a pure Dart package that compiles [wangfenjin/simple](https://github.com/wangfenjin/simple)'s C++ sources through a build hook, pinned by commit sha.
- `loadSimpleExtension(jiebaDictDir: ...)` runs in `MoodiaryDatabase.open` (and `installJiebaDict()` in `.forTesting`) before any connection is created; the `sqlite3_auto_extension` registration and the dictionary path are process-level native state, so one call covers the background isolate and every connection in `readPool`. **The dictionary install is not optional.**
- Han text is indexed per character with pinyin variants as colocated tokens, which lets full pinyin and initials match Chinese words. Queries go through `jieba_query(text)`, which returns a finished MATCH expression — word phrases for Han, pinyin candidate groups for latin, **AND between terms**.
- `updateADiary`'s `IndexMode` only governs **derived** data: `inline` rewrites backlinks and queues the diary for embedding once an index exists, while `skip` skips backlink rewrites and only queues embeddings when visibility or embedded header/text fields (`time`, `categoryId`, `tagIds`, `contentText`) change.
- Bulk entry points (cloud pull / import) use `insertDiaries`: one transaction, and the triggers tokenize row by row inside it.
- `insertDiaries` / `updateADiary` are the schema funnel: tiptap content is normalized to v3 (`TiptapContent.normalize`) and, when that changed it, the four media lists are recomputed. `heading` and `contentText` are always re-derived from the content there, never taken from the caller (sync and import included). `upgradeContentSchema` is the one-time backfill behind the `contentSchemaV2` KV flag.
- Media names sit inside `contentText` as `opener + name + U+FDD0` (openers from U+FDD1 in `MediaKind` order; the whole U+FDD0–U+FDEF range is stripped from user text), so they are searchable. `TiptapContent.countCharacters` skips them, `MediaMarkedText` renders them as icon + name, `MediaMarkup.forModel` turns them into `[image: name]` for the assistant.
- Media names live only on the content nodes; durations are never stored (the editor and media library probe and cache them in memory). `diary_media.name` is derived from the nodes (first non-empty name per file) so the media library lists names without parsing content. Renaming from outside the editor is `DiaryRepository.renameMedia`, which rewrites the node name in every referencing diary as a user edit.
- Pulled or restored diaries in the legacy content shape (`TiptapContent.isLegacy`) take their audio names from the legacy `m:` objects in `ArchiveApplier`, which are read but never written.
- User edits must bump `lastModified`; derived writes such as sync landing, migration and repair **must not** bump it and must carry `fromSync` on the event.
