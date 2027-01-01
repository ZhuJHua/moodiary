# moodiary_data: repositories and search index

For schema changes, use the `moodiary-db-migration` skill (`.agents/skills/moodiary-db-migration/SKILL.md`).

## Errors and tests

- Repositories throw. Callers catch where needed and at least `logger.e`, so a library failure never looks like an empty list.
- Tests that rely on cascades must enable `PRAGMA foreign_keys = ON`.

## Change notification

Choose by table and do not mix:

- **Diary and Category lists**: typed events applied in memory with `applyXxxEvent`, without re-querying. An event that arrives while loading sets a missed flag and triggers one re-query. The SQL `ORDER BY ..., id DESC` must match `diarySortComparator` field for field.
- **Small tables** (chat sessions, LLM providers): a `Stream<void>` signal plus a full re-query.
- **One object**: `diaryEvents` filtered by id.

## Writes

- User edits must bump `lastModified`. Derived writes (sync landing, migration, repair) must not, and must carry `fromSync` on the event.
- `insertDiaries` and `updateADiary` are the only way in: they normalize tiptap content and derive `heading`, `contentText` and the media lists themselves, never from the caller. Bulk imports use `insertDiaries`.
- `IndexMode` governs only derived data (backlinks and embeddings).
- `diary_media.name` is derived from the content nodes. Rename from outside the editor with `DiaryRepository.renameMedia`.
- Media names sit inside `contentText` as `opener + name + U+FDD0`, with openers from U+FDD1 in `MediaKind` order, so search finds them. U+FDD0 to U+FDEF is stripped from user text.
- Legacy `m:` audio objects are read, never written.

## Full-text search

- Triggers keep `diary_fts` in sync; never write it from Dart. Keep the `WHEN` guard on `diary_fts_au`: diary updates are whole-row upserts, and without it every `show` toggle re-tokenizes.
- The tokenizer is the git dependency `sqlite3_simple`, pinned by commit. `loadSimpleExtension` must run, with the jieba dictionary installed, before any connection opens. That state is process-wide.
- Build queries with `jieba_query(text)`, which returns a complete MATCH expression.
