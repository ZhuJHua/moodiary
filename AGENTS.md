# Agent instructions

## Project Overview

Moodiary is a Flutter + Rust diary monorepo (paths relative to repo root). `packages/` holds four layers (`foundation -> core -> feature_base -> feature`), consumed by `mobile/` (Android + iOS, `moodiary_mobile`) and `desktop/` (macOS 14+ + Windows 10/11, `moodiary_desktop`). Root `pubspec.yaml` coordinates the pub workspace and Melos only (no app code).

## Tech Stack Traps

- **Flutter / Dart**: `.fvmrc` pins the SDK; `>=3.50.0` in `mobile/pubspec.yaml` is only the lower bound.
- **Rust / FRB**: Native libraries build via Native Assets hooks (requires `rustup`). Per-crate `rust/rust-toolchain.toml` and crate/FRB/ffigen pins must stay identical (`tool/check_generated.dart`).
- **Android**: Built-in Kotlin (`android.builtInKotlin=true`), new DSL (`android.newDsl=true`), daemon JVM pinned to 21 (`gradle-daemon-jvm.properties`).

## Commands & Verification

```bash
fvm dart run melos bs                  # sync shared deps/SDK constraints + pub get (runs no codegen)
fvm dart tool/task.dart build-runner   # Riverpod / Freezed / Drift / JSON codegen (commit outputs)
fvm dart tool/task.dart gen            # gen-rust + i18n + pigeon (or run each subcommand individually)
(cd packages/feature_base/moodiary_data && fvm dart run drift_dev make-migrations)  # after schemaVersion bump
fvm dart tool/task.dart analyze        # check_generated + check_layers + format + analyze (--diff=<ref> scopes to affected)
fvm dart tool/task.dart test           # single root flutter test over affected packages (--all for full verification)
for d in packages/foundation/*/rust; do (cd "$d" && cargo fmt --check && cargo clippy --all-targets -- -D warnings && cargo test); done
(cd mobile && fvm flutter run --flavor production)   # Android (omit --flavor for iOS)
(cd desktop && fvm flutter run -d macos)             # or -d windows
```

- **Single-process tests**: `flutter test` runs from repo root so hooks/frontend run once. Root dev-depends on `moodiary_data` (`sqlite3_simple`), `sqlite3_vec`, and `mui` (`build/unit_test_assets`) because hooks/test assets only build for cwd deps. Read repo files via `repoRoot` (`moodiary_lint/testing.dart`), never relative paths; write only inside `createTempSync`. Changes under a package's `rust/` crate do not trigger Dart package tests.
- **Dependencies**: Keep dependency versions pinned; match shared native pins across packages.
- **CI & Releases**: `quality.yml` skips draft PRs. `Changelog: skip` in the squashed body or `chore(deps|readme|pr|pull)` skips changelog entry. Use the `moodiary-release` skill for `tool/release.dart`, App Store/TestFlight, installers, and squash merges.
- **Language & comments**: Write code comments and docs in English, except localized READMEs and issue templates. Comment only what code cannot say (platform quirks, ordering requirements, cross-file contracts) in one line where possible, describing current behavior rather than history.

## Architecture & Invariants

- **Layer DAG** (enforced at zero baseline by `tool/check_layers.dart`; Melos categories are filters only): `foundation -> core -> feature_base -> feature -> apps`, with strict intra-layer tiers inside `core` and `feature_base`. Features never import each other.
  - `core` knows no domain types (`Diary`/`Category`/`Font` live in `moodiary_models`, tables in `moodiary_data`; `moodiary_i18n` YAML keys carry no type deps).
  - `moodiary_storage` stays tier 0 (`moodiary_startup` injects `rootDir` and `secureKv`); `moodiary_logging` stays in `foundation` (release log path injected via `AppLogger.configure`).
- **App vs shared packages**: Keep only window chrome, menu bar, shortcuts, system tray, exit barrier, and multi-pane workspace composition in `desktop/`; platform-independent features (including desktop-only `moodiary_local_ai`, plus shared `moodiary_files`, `moodiary_native`, HEIF converter, video player adapter) live in `packages/`. Mobile media pickers live in `mobile/lib/app/picker/` behind shared ports.
- **Cross-platform UI**: Share logic in context-free controllers/providers and share components suited to both platforms; share screens only when identical. Single-platform screens and panels carry `mobile_` / `desktop_` in the filename and `Mobile` / `Desktop` in the class name (side by side under feature-named `presentation/<feature>/` folders, never platform folders; no prefix means platform-neutral). Keep screen UI local—no cross-platform screen inheritance, `part` links, builder injection, or platform switches. Package roles live in each `pubspec.yaml` `description`.
- **Package barrels**: Export whole `src/` files without `show`. File-private = `_`; package-internal = `@internal` + barrel `hide`; test-only = `@visibleForTesting`. `show` is permitted only on FRB `frb_generated.dart`, slang `strings.g.dart`, third-party re-exports (`re_highlight`), and picker skin.
- **Routing (`go_router`)**: No path or query parameters (`extra` map with snake_case JSON scalars only; `xxxRoutes()` in package barrel, no `routes.dart`; see `packages/core/moodiary_router/AGENTS.md`).
- **DI & state (Riverpod 3)**: Use generated `@riverpod`/`@Riverpod` providers. Shared packages declare unimplemented `keepAlive` ports bound in each app's `lib/app/di/overrides.dart` (verified in `test/app/di/port_overrides_test.dart`) under one root `ProviderScope(retry: (_, _) => null, overrides: ...)`. Process-level facades (`AppLogger`, `PlatformService`, `KVStore`/`SecureKVStore`, `Fast*Runtime`, `LegacyDatabaseGuard`) stay outside Riverpod. Construct repos directly in tests (`MoodiaryDatabase.forTesting(...)`); above repos use `ProviderContainer.test` / `ProviderScope` with `retry: (_, _) => null`. Await returned `Future`/result at action call sites for toasts, snackbars, and navigation rather than state flags.
- **State classes**: `@freezed` (Freezed 4, `when: false, map: false`) when nullable-clearing `copyWith` or deep collection equality earns its cost; `Record` typedefs for <=4 value-equal fields without collections/`copyWith`; handwritten `sealed class` (`final class` leaves) for state machines/events (`@freezed sealed class` when `copyWith` + equality are needed); handwritten in zero-codegen foundation (`mui`, `flutter_tiptap`), `PagedList<T>`, `ChangeNotifier`/`ValueNotifier`, GPU/typed-data caches, release-validated constructors, and compact wire JSON.
- **Scoped subsystem traps** (full rules load automatically on matching paths):
  - **UI (`mui`)**: Import `package:mui/mui.dart` (no Material/Cupertino); follow semantic tokens, G2 superellipse radii, and component rules in `.agents/rules/mui-usage.md` and `packages/foundation/mui/AGENTS.md`.
  - **i18n (`slang`)**: Widgets read `context.l10n.xxx`, services/callbacks top-level `l10n.xxx` (named params, written in full); model-facing prompts/tool text are hardcoded English, user text uses slang; check `packages/core/moodiary_i18n/AGENTS.md` before translating intentional Chinese literals.
  - **KV (`MMKV`)**: `set`/`remove`/`clear` are sync `void` (check unset via `containsKey`); `ref.invalidate` after `secretKvProvider` writes; **never touch `password` directly—use `AppLockPin`** (`packages/core/moodiary_storage/AGENTS.md`).
  - **Native & Rust**: App-level native calls use Pigeon in `moodiary_native` (`desktop/` only for window lifecycle; `packages/core/moodiary_native/AGENTS.md`). In-repo crates use FRB in `packages/foundation/fast_*`; initialize each runtime before constructing opaque handles (`CancelToken`), which cannot cross native libraries (`packages/foundation/AGENTS.md`).
