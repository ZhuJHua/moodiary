# Agent instructions

Moodiary is a Flutter + Rust diary app. `packages/` holds four dependency layers used by `mobile/` (Android, iOS) and `desktop/` (macOS 14+, Windows 10/11). The root `pubspec.yaml` only coordinates the pub workspace and Melos. Each package's role is its pubspec `description`.

## Where to look

Task skills (UI, translations, database migrations, native builds, releases) live in `.agents/skills/<name>/SKILL.md`, linked from `.claude/skills/`. Read the matching guide before working in these areas:

| Area | Guide |
|---|---|
| Desktop windowing and exit writes | `desktop/AGENTS.md` |
| Diary data, search index, repositories | `packages/feature_base/moodiary_data/AGENTS.md` |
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

`foundation -> core -> feature_base -> feature -> apps`. Features never import each other: shared logic sinks a layer, and the app composes features. `core` knows no domain type (`Diary`, `Category`, `Font`), and packages inside `core` and `feature_base` depend only on earlier tiers; `tool/check_layers.dart` enforces the exact tier order, platform naming, native package owners and theme tokens.

### Apps and shared packages

- `mobile/` and `desktop/` hold only what depends on the platform. Everything else lives in `packages/`, including features only desktop offers.
- Share a screen only when both versions are identical. Otherwise write independent `MobileXxxPage` and `DesktopXxxPage` side by side in the feature's folder, sharing controllers and components. No cross-platform inheritance, `part` links, builder injection or platform switches.
- Barrels export whole `src/` files. Limit visibility in the file with `_`, `@visibleForTesting`, or `@internal` plus a `hide` on the barrel (use `show` only for generated or third-party exports).
- Routes carry no path or query parameters. Route classes in `moodiary_router` send a `params` map of JSON scalars as `extra`, and pages read it in `fromRoute(GoRouterState)`.

### State: Riverpod 3

- Use generated providers. Automatic retry is off everywhere: pass `retry: (_, _) => null` to scopes and test containers.
- Apps bind shared packages' ports in `lib/app/di/overrides.dart`, covered by `test/app/di/port_overrides_test.dart`.
- Process-level facades (`AppLogger`, `PlatformService`, `KVStore`, `SecureKVStore`, `Fast*Runtime`, `LegacyDatabaseGuard`) stay outside Riverpod.
- Trigger toasts, snackbars and navigation where the action is called, from its awaited result, not from flags in state.

### Key-value storage and secrets

- Widgets read settings through `kvValueProvider(key)`, or `kvValueOrProvider(key, fallback)` for keys without a default.
- Secrets live in `MoodiarySecureKVs`. Widgets read them with `secretKvProvider(key)` and call `ref.invalidate` after every write.
- Never touch the app-lock `password` key directly; go through `AppLockPin`.
