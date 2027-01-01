# Agent instructions

## Project Overview

Moodiary is a Flutter + Rust diary app. Shared packages under `packages/` form four dependency layers, consumed by `mobile/` (Android + iOS, `moodiary_mobile`) and `desktop/` (macOS + Windows, `moodiary_desktop`). The root `pubspec.yaml` coordinates the pub workspace and Melos; it contains no app code.

## Where to look

Before working in one of these areas, read its file. Skills live in `.agents/skills/<name>/SKILL.md`; `.claude/skills` links to them.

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

## Tech Stack

- **Flutter 3.50.1 / Dart 3.14.0**. `.fvmrc` pins 3.50.1; `>=3.50.0` in `mobile/pubspec.yaml` is only the lower bound.
- **Rust 1.99.1 stable** (one `rust/rust-toolchain.toml` per native package, kept identical by `tool/check_generated.dart`), `flutter_rust_bridge` 2.13.0. Native libraries are built by Native Assets build hooks (needs `rustup`).

## Commands

```bash
# Setup
fvm use
fvm dart run melos bs                  # melos bootstrap (syncs shared deps + pub get)

# Run & Build
(cd mobile && fvm flutter run --flavor production)       # Android
(cd mobile && fvm flutter run)                           # iOS; select an iOS device
(cd mobile && fvm flutter build apk --flavor production)
(cd mobile && fvm flutter build ios)
(cd desktop && fvm flutter run -d macos)
(cd desktop && fvm flutter build macos)
(cd desktop && fvm flutter run -d windows)
(cd desktop && fvm flutter build windows)

# Code Gen
fvm dart tool/task.dart build-runner   # whole workspace
fvm dart tool/task.dart gen-rust       # regenerate Rust FFI bindings after touching rust/src/api
fvm dart tool/task.dart i18n           # slang codegen after editing i18n YAML files
fvm dart tool/task.dart pigeon         # pigeon bindings after editing desktop / moodiary_native / mhaptics pigeons/*.dart
fvm dart tool/task.dart gen            # gen-rust + i18n + pigeon
(cd packages/feature_base/moodiary_data && fvm dart run drift_dev make-migrations)  # after bumping schemaVersion

# Lint & Test
fvm dart tool/task.dart analyze        # generated-binding checks + layer checks + dart format check (tracked files) + flutter analyze (whole repo; --diff=<ref> limits format and analyze to affected packages, as test does)
fvm dart tool/task.dart test           # affected packages only: changed vs --diff=<ref> (default: the merge-base with origin/develop, plus uncommitted/untracked; commit ranges like HEAD^1..HEAD inspect committed diffs only) plus transitive dependents; files under a package's rust/ crate don't count; root config/tool changes or --all run everything
(cd mobile && fvm flutter test)        # mobile/ only
(cd desktop && fvm flutter test)       # desktop/ only
for d in packages/foundation/*/rust; do (cd "$d" && cargo fmt --check && cargo clippy --all-targets -- -D warnings && cargo test); done

```

For full verification, use `test --all` alongside the analysis and Rust commands above.

**Tests are one process**: one `flutter test` at the repo root over the affected packages' `test/` dirs, so hooks and the frontend compiler run once, not once per package.

- The root dev-depends on `moodiary_data` (to pull `sqlite3_simple` into the hook tree), `sqlite3_vec` and `mui` (to pull its test assets into `build/unit_test_assets`): hooks and test assets only build for the cwd package's deps.
- cwd is the repo root, so tests read repo files through `repoRoot` (`moodiary_lint/testing.dart`), never a relative path, and write only into their own `createTempSync` directory.

**Melos**: `melos bootstrap` (`fvm dart run melos bs`) syncs shared dependencies and SDK constraints from `melos.command.bootstrap` in the root `pubspec.yaml`, runs `pub get`, and regenerates IDE module files; it runs no codegen. `melos list` / `melos exec --category <layer>` filter by layer.

Keep dependency versions pinned; match shared native pins across packages.

### Comments and docs

- Comment only what the code cannot say (a platform quirk, an ordering requirement, a contract with another file), in one line where possible.
- Describe current behavior, not history: git and `CHANGELOG.md` hold that.
- Write in English, except localized READMEs and issue templates.

## Architecture

### Layout notes

Package roles are each pubspec's `description`; layer = directory. `packages/core/moodiary_i18n/lib/src/i18n` (slang) holds app translations.

Paths are relative to the repository root unless stated otherwise.

[Desktop](desktop/AGENTS.md) targets macOS 14+ and Windows 10/11. Keep only window chrome, desktop menu bar / app menu, shortcuts, system tray, exit barrier and multi-pane workspace composition in `desktop/`; everything not tied to the platform, including features only desktop offers, lives in `packages/`. Both apps share file delivery and native file dialogs (`moodiary_files`), clipboard/location/notifications/file staging (`moodiary_native`), HEIF converter and video player adapter.

Share logic in context-free controllers and providers, and share components that suit both platforms. Share a screen only when both versions are identical. Otherwise use independent `MobileXxxPage` and `DesktopXxxPage` libraries (`mobile_xxx_page.dart` and `desktop_xxx_page.dart`). Keep each screen's UI local. Avoid cross-platform screen inheritance, `part` links, builder injection and platform switches.

In shared packages, folders under `presentation/` name features (`calendar/`, `search/`, `workspace/`), never platforms, so both versions of a screen sit side by side. Screens and panels built for one platform carry `mobile_` / `desktop_` in the file name and `Mobile` / `Desktop` in the class name. No prefix means platform-neutral: shared by both apps, or a small widget, controller or data type that either could use. `tool/check_layers.dart` enforces this.

### Layer Dependencies

The DAG is strictly `foundation -> core -> feature_base -> feature -> apps`. Features never import each other; shared logic sinks a layer, cross-feature composition happens in the app. pub only guarantees acyclicity, so **direction is enforced by `tool/check_layers.dart`** at a zero baseline. Melos `categories:` are filters only.

Within `core` and `feature_base`, dependencies may only point to an earlier tier. All names in the table have the `moodiary_` prefix.

| Tier | core | feature_base |
|---|---|---|
| 0 | i18n, router, native, http, storage | models, content |
| 1 | platform | data |
| 2 | files | components, migration, preferences |
| 3 | theme | tools, editor, startup |
| 4 | | agent |

- Mobile media pickers live in `mobile/lib/app/picker/`; shared packages consume ports rather than the mobile picker implementation.
- **`moodiary_storage` stays at tier 0**: `moodiary_startup` passes `rootDir` and `secureKv` to `MmkvKVStorage.create`; storage does not resolve the file layout.
- **`moodiary_logging` stays in foundation** because the release log path is injected via `AppLogger.configure`; reading `AppFiles` directly would float the package above core, out of reach of almost everyone.

**core knows no domain type** (`Diary` / `Category` / `Font`): domain models live in `moodiary_models`, schema tables in `moodiary_data`. `moodiary_i18n` belongs in core even though its namespaces carry feature names: that knowledge is YAML keys, not type dependencies.

### Package barrels: bare exports, visibility in the file

A barrel exports whole `src/` files without `show`. Anything a file does not need to share gets a `_` prefix; a symbol other files in the package use but nobody outside should is `@internal` plus a `hide` on the barrel (the analyzer demands the hide); a symbol only tests use is `@visibleForTesting`. `show` stays only where a file's public surface cannot be trimmed: FRB `frb_generated.dart`, slang `strings.g.dart`, third-party re-exports (`re_highlight`) and the picker skin.

### Routing: go_router, parameters via `extra`

Routes carry no path or query parameters, because the app never targets the web. A route class in `moodiary_router` holds `location` (its `static const path`) and a `params` map with snake_case keys; `push`/`go`/`replace` send it as `extra`, and each page exposes `factory X.fromRoute(GoRouterState)` reading `state.params`. Feature packages define their `xxxRoutes()` list in the package barrel; there is no `routes.dart`. Keep `params` to JSON scalars (ids, bools).

### DI and state: Riverpod 3 (details in [mobile/AGENTS.md](mobile/AGENTS.md))

- Use generated `@riverpod` / `@Riverpod` providers for DI and state. Each app’s `lib/main.dart` mounts one `ProviderScope` with `retry: (_, _) => null` and its port overrides. After changing provider definitions run `fvm dart tool/task.dart build-runner` and commit the generated files.
- Process-level facades such as `AppLogger`, `PlatformService`, `KVStore` / `SecureKVStore`, `Fast*Runtime` and `LegacyDatabaseGuard` remain outside Riverpod.
- Shared packages declare unimplemented keepAlive ports: `startupContributionsProvider`, `filePickerProvider`, `heifDecoderProvider`, `notificationPermissionProvider`, `diaryShareHandlerProvider`, `videoPlayerPortFactoryProvider`, `videoSurfaceBuilderProvider` and `videoAmbientPortFactoryProvider`. Bind them in each app’s `lib/app/di/overrides.dart` and verify them in `test/app/di/port_overrides_test.dart`.
- `tool/check_layers.dart` forbids manual `ProviderContainer` / `UncontrolledProviderScope` construction in production `lib/`.
- Construct repositories directly in tests (`XxxRepository(MoodiaryDatabase.forTesting(...))`). Above repositories, supply doubles via `ProviderContainer.test(retry: (_, _) => null, overrides: [...])` or a widget `ProviderScope(retry: (_, _) => null, overrides: [...])`.
- Handle one-off UI side effects (toasts, snackbars, navigation) at the action call site by awaiting the returned `Future` / result rather than embedding dismiss flags or implicit identity triggers in Riverpod state.

#### State classes

- **`@freezed`** (Freezed 4, with `when: false, map: false` in `build.yaml`): use for immutable Riverpod / UI state classes in `build_runner`-enabled packages where `copyWith` (especially clearing nullable fields) or deep collection equality earns its cost.
- **Dart `Record` typedefs**: use for small structural values (<= 4 fields) where every field already has value equality (no `List`/`Map`/`Set`, no `copyWith`).
- **Handwritten `sealed class` (with `final class` leaves)**: use for exhaustive state machines, unions with polymorphic methods, or transient stream events / result unions that do not need `copyWith` or value equality; use `@freezed sealed class` when value equality + `copyWith` are needed.
- **Keep handwritten / non-Freezed**: zero-codegen foundation packages (`mui`, `flutter_tiptap`), subclassable base classes (`PagedList<T>`), imperative controllers (`ChangeNotifier` / `ValueNotifier`), GPU or typed-data caches, release-validated constructors, and compact wire JSON.

### KV: MMKV, synchronous

- `IKVStorage.set` / `remove` / `clear` return `void`; `init` and SecureKV stay async. Detect "no value" with `containsKey`.
- Keys may use only int / bool / double / String / List<String>; a test guards it.
- `KVStore.instance` / `SecureKVStore.instance` hold the installed stores. Widgets watch `kvValueProvider(key)` for keys with defaults or `kvValueOrProvider(key, fallback)` otherwise; these reactive providers live in `moodiary_storage`.
- Secrets (app-lock PIN, third-party API keys) live in `MoodiarySecureKVs`. In widgets use `secretKvProvider(key)` and `ref.invalidate` after every write.
- Never touch `password` directly; go through `AppLockPin` (Argon2id PHC string). `appStartupProvider` loads the credential; widgets watch `appLockEnabledProvider`.
