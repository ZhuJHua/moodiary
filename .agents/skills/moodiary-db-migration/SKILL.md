---
name: moodiary-db-migration
description: Change the Moodiary drift schema or write a database migration. Use before editing a .drift file, a trigger or schemaVersion.
---

# Moodiary database migrations

Work in `packages/feature_base/moodiary_data`. The schema is `src/db/*_tables.drift`. Each released schema is a committed snapshot, `drift_schemas/moodiary/drift_schema_vN.json`, never edited by hand.

1. Edit the `.drift` file.
2. Bump `schemaVersion` only if the latest release tag already ships the current one. Otherwise fold the change into the unreleased step and regenerate its snapshot.
3. Run `fvm dart run drift_dev make-migrations` in the package, then delete the generated `test/drift/moodiary/migration_test.dart`.
4. Write the step against `schema.*`, the frozen tables of that version, never the live tables. `onUpgrade` stays one transaction.
5. Run `fvm dart tool/task.dart build-runner`.

Triggers are missing from the snapshots, and the verifier never compares them. Only the latest step may `m.create` the live `diaryFtsXx` triggers. Older steps create their own version's triggers from frozen SQL, and a step that replaces triggers drops them with `IF EXISTS`.

Done when `test/db_migration_test.dart` passes for every version path, with real rows seeded through the `DatabaseAtVN` classes to show the data survives.
