# Agent instructions

Moodiary is a Flutter + Rust diary app. `packages/` holds four dependency layers used by `mobile/` (Android, iOS) and `desktop/` (macOS 14+, Windows 10/11). The root `pubspec.yaml` only coordinates the pub workspace and Melos. Each package's role is its pubspec `description`.

## Where to look

Read the matching file before working in an area. Skills live in `.agents/skills/<name>/SKILL.md`; `.claude/skills` links to them.

| Work | Read |
|---|---|
| Any UI | skill `moodiary-ui` |
| User-visible strings | skill `moodiary-i18n` |
| Database schema | skill `moodiary-db-migration` |
| Rust, Pigeon, build hooks, Windows toolchain | skill `moodiary-native` |
| Releases and CI | skill `moodiary-release` |
| `mobile/`, `desktop/` | their `AGENTS.md` |
| Diary data, search index, repositories | `packages/feature_base/moodiary_data/AGENTS.md` |
| Startup and data reset | `packages/feature_base/moodiary_startup/AGENTS.md` |
| Sync and LAN transfer | `packages/feature/moodiary_sync/AGENTS.md` |
| Assistant | `packages/feature/moodiary_assistant/AGENTS.md` |
| On-device AI | `packages/feature/moodiary_local_ai/AGENTS.md` |
| mui internals | `packages/foundation/mui/AGENTS.md` |

## Commands

Run Flutter and Dart through `fvm`; `.fvmrc` is the version in use.

```bash
fvm dart run melos bs                  # setup: sync shared dependencies and run pub get, no codegen
(cd mobile && fvm flutter run --flavor production)   # Android needs the flavor; iOS and desktop do not

fvm dart tool/task.dart build-runner   # after changing providers, freezed classes or drift files
fvm dart tool/task.dart gen            # gen-rust + i18n + pigeon, each also runs on its own
fvm dart tool/task.dart analyze        # generated files, layers, format, flutter analyze
fvm dart tool/task.dart test           # affected packages; --all for everything, --diff=<ref> for another base
(cd packages/foundation/<crate>/rust && cargo fmt --check && cargo clippy --all-targets -- -D warnings && cargo test)
```

- Commit generated files. Change shared dependency versions in the root `pubspec.yaml` and keep every version pinned.
- `test` runs as one process from the repo root, so tests locate repo files with `repoRoot` (`moodiary_lint/testing.dart`) and write only to their own `createTempSync` directory. It ignores changes under a package's `rust/`.

## Working style

- Cover the main path and cases that can really happen; rare ones get a simple guard. Prefer standard architecture over custom checks or CI gates.
- Skip new tests for small settings or UI changes.
- Comment only what the code cannot say. Docs describe current behavior, in English except localized READMEs and issue templates.
- Squash-merge with the PR title and an empty body, except for a `Changelog: skip` line.

## Architecture

`tool/check_layers.dart` enforces the layers, platform naming, native package owners and theme tokens.

### Layers

`foundation -> core -> feature_base -> feature -> apps`. Features never import each other: shared logic sinks a layer, and the app composes features. Within `core` and `feature_base`, packages depend only on earlier tiers (names without the `moodiary_` prefix):

| Tier | core | feature_base |
|---|---|---|
| 0 | i18n, router, native, http, storage | models, content |
| 1 | platform | data |
| 2 | files | components, migration, preferences |
| 3 | theme | tools, editor, startup |
| 4 | | agent |

- core knows no domain type (`Diary`, `Category`, `Font`).
- `moodiary_storage` and `moodiary_logging` receive their paths by injection. Resolving paths themselves would push them up the layers.

### Apps and shared packages

- `mobile/` and `desktop/` hold only what depends on the platform. Everything else lives in `packages/`, including features only desktop offers.
- Share a screen only when both versions are identical. Otherwise write independent `MobileXxxPage` and `DesktopXxxPage` side by side in the feature's folder, sharing controllers and components. No cross-platform inheritance, `part` links, builder injection or platform switches.
- Barrels export whole `src/` files. Limit visibility in the file with `_`, `@visibleForTesting`, or `@internal` plus a `hide` on the barrel. Use `show` only for generated or third-party exports.
- Routes carry no path or query parameters. Route classes in `moodiary_router` send a `params` map of JSON scalars as `extra`, and pages read it in `fromRoute(GoRouterState)`.

### State: Riverpod 3

- Use generated providers. Automatic retry is off everywhere: pass `retry: (_, _) => null` to scopes and test containers.
- Apps bind shared packages' ports in `lib/app/di/overrides.dart`, covered by `test/app/di/port_overrides_test.dart`.
- Process-level facades (`AppLogger`, `PlatformService`, `KVStore`, `SecureKVStore`, `Fast*Runtime`, `LegacyDatabaseGuard`) stay outside Riverpod.
- Trigger toasts, snackbars and navigation where the action is called, from its awaited result, not from flags in state.
- Use `@freezed` where `copyWith` or deep collection equality is needed, records for up to four plain values, and handwritten `sealed` classes for state machines and events. `mui` and `flutter_tiptap` use no build_runner.

### Key-value storage and secrets

- Widgets read settings through `kvValueProvider(key)`, or `kvValueOrProvider(key, fallback)` for keys without a default.
- Secrets live in `MoodiarySecureKVs`. Widgets read them with `secretKvProvider(key)` and call `ref.invalidate` after every write.
- Never touch the app-lock `password` key directly; go through `AppLockPin`.
