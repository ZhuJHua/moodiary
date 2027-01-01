---
name: moodiary-db-migration
description: Change the Moodiary drift schema or write a database migration. Use before editing a .drift file, a trigger or schemaVersion.
---

# Moodiary database migrations

- The schema source of truth is split by domain in `src/db/*_tables.drift`; named queries exist only for SQL the DSL cannot express (`diary.drift` — the FTS5 search itself is Dart, via `package:drift/extensions/fts5.dart`). Changes need build_runner.
- **Migrations are drift's step-by-step kind**: every released schema is a snapshot in `drift_schemas/moodiary/drift_schema_vN.json` (committed, never edited by hand), `database.steps.dart` is generated from them, and `onUpgrade` is one `transaction()` around `m.runMigrationSteps(steps: migrationSteps(fromNToN+1: ...))`. Steps are written against `schema.*`, the frozen table shapes of that version, never the live tables.
- To change the schema: edit the `.drift`, bump `schemaVersion` only if the latest release tag already ships the current one (otherwise fold the change into the unreleased step and regenerate its snapshot), run `fvm dart run drift_dev make-migrations` in `packages/feature_base/moodiary_data`, write the new step, then `fvm dart tool/task.dart build-runner`. Remove the generated `test/drift/moodiary/migration_test.dart` scaffold; `test/db_migration_test.dart` verifies every version path lands exactly on the next snapshot and seeds real rows through the generated `DatabaseAtVN` classes to check the data survived.
- Triggers are in neither the versioned schema nor the generated test schemas: the verifier never compares them and a snapshot-built test database has none. So only the latest step may `m.create` the live `diaryFtsXx` triggers; an older step creates its own version's triggers from frozen SQL, and a step that replaces triggers drops them with `IF EXISTS`.
