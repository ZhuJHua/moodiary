# Agent instructions

## Project Overview

Moodiary is a Flutter + Rust diary app. Shared packages under `packages/` form four dependency layers, consumed by `mobile/` (Android + iOS, `moodiary_mobile`) and `desktop/` (macOS + Windows, `moodiary_desktop`). The root `pubspec.yaml` coordinates the pub workspace and Melos; it contains no app code.

## Tech Stack

- **Flutter 3.50.1 / Dart 3.14.0**. `.fvmrc` pins 3.50.1; `>=3.50.0` in `mobile/pubspec.yaml` is only the lower bound.
- **Rust 1.99.1 stable** (one `rust/rust-toolchain.toml` per native package, kept identical by `tool/check_generated.dart`), `flutter_rust_bridge` 2.13.0. Native libraries are built by Native Assets build hooks (needs `rustup`).
- **Android**: AGP 9.3.1 / Gradle 9.5.0 / KGP 2.4.20, built-in Kotlin (`android.builtInKotlin=true`) and new DSL (`android.newDsl=true`); daemon JVM pinned to 21 in `gradle-daemon-jvm.properties`.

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

# Release (run on develop, clean tree, in sync with origin)
fvm dart tool/release.dart --bump patch     # prepare release/X.Y.Z PR (or explicit X.Y.Z)
fvm dart tool/release.dart publish          # verify & publish the Android/macOS/Windows draft release (creates tag vX.Y.Z)
fvm dart tool/release.dart ios-beta         # optional iOS-only TestFlight rebuild (--ref ios-fix/X.Y.Z)
fvm dart tool/release.dart ios-submit <N>   # submit TestFlight build N to App Store (--ref ios-fix/X.Y.Z)
```

For full verification, use `test --all` alongside the analysis and Rust commands above. CI (`quality.yml`) skips draft PRs and runs once they are marked ready for review. On PRs, `Dart` runs `analyze` and `test` with `--diff=HEAD^1..HEAD` (`--all` on `workflow_dispatch`), and `Rust` runs fmt, clippy and test over changed crates with a shared `CARGO_TARGET_DIR`.

**Tests are one process**: one `flutter test` at the repo root over the affected packages' `test/` dirs, so hooks and the frontend compiler run once, not once per package.

- The root dev-depends on `moodiary_data` (to pull `sqlite3_simple` into the hook tree), `sqlite3_vec` and `mui` (to pull its test assets into `build/unit_test_assets`): hooks and test assets only build for the cwd package's deps.
- cwd is the repo root, so tests read repo files through `repoRoot` (`moodiary_lint/testing.dart`), never a relative path, and write only into their own `createTempSync` directory.

**Melos**: `melos bootstrap` (`fvm dart run melos bs`) syncs shared dependencies and SDK constraints from `melos.command.bootstrap` in the root `pubspec.yaml`, runs `pub get`, and regenerates IDE module files; it runs no codegen. `melos list` / `melos exec --category <layer>` filter by layer.

Keep dependency versions pinned; match shared native pins across packages.

### Release

- **Prepare**: `tool/release.dart` bumps both app versions, prepends a git-cliff section to `CHANGELOG.md` for review and opens the `chore(release): X.Y.Z` PR. Changelog generation never runs in CI.
- **Build**: merging that PR fires `publish-release.yml`, which runs `android-release.yml`, `ios-release.yml`, `macos-release.yml` and `windows-release.yml` on `merge_commit_sha`.
- **Draft**: published releases are immutable, so `create-draft` creates the untagged draft only after the Android, macOS and Windows builds all succeed. If one fails, re-run the failed jobs.
- **Publish**: publishing the draft creates tag `vX.Y.Z` at `merge_commit_sha`, so the tag and APK match for F-Droid reproducible builds, and triggers `telegram-bot.yml`.
- **iOS** releases independently: test TestFlight, then `ios-submit <build_number>`. The two fastlane `release_notes.txt` hold a generic bug-fix line; list significant changes there before submitting (App Review 2.3.12) and restore it afterwards. Submit the first version by hand with `skip_metadata`.
- **iOS fix** after a rejection: branch `ios-fix/X.Y.Z` from `vX.Y.Z`, push the fix, run `ios-beta` and `ios-submit <N>` with `--ref ios-fix/X.Y.Z`, then cherry-pick it to `develop`.
- **macOS**: `desktop/fastlane` exports one universal archive twice: a notarized Developer ID DMG (window layout in `desktop/macos/dmg`) and a signed Mac App Store package kept as a workflow artifact. Local builds keep the development signing in `AppInfo.xcconfig`.
- **Windows**: `desktop/windows/installer/moodiary.iss` packages an unsigned per-user x64 installer with Inno Setup 7.1.1, pinned in `windows-release.yml`. `ui.iss` draws the setup window over the native wizard and the uninstall window with its opt-in to delete user data. Silent runs skip both and keep the data.
- **Secrets**: `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`, `IOS_DIST_CERT_P12`, `DEVELOPER_ID_CERT_P12`, `MAC_INSTALLER_CERT_P12` and the three `_PASSWORD`s; keys and certificates are base64.
- **Changelog**: `Changelog: skip` in the squashed commit body, or the scopes `chore(deps|readme|pr|pull)`, keep a PR out of it.

### Comments and docs

- Comment only what the code cannot say (a platform quirk, an ordering requirement, a contract with another file), in one line where possible.
- Describe current behavior, not history: git and `CHANGELOG.md` hold that.
- Write in English, except localized READMEs and issue templates.

## Architecture

### Layout notes

Package roles are each pubspec's `description`; layer = directory. `packages/core/moodiary_i18n/lib/src/i18n` (slang) holds shared cross-platform app translations; `mui`, `mobile` (`lib/app/picker/i18n`), and `desktop` (`lib/app/i18n`) each own their own physically isolated slang catalog. Local AI is `moodiary_local_ai`, which only desktop depends on. It holds the models, semantic search and on-device assistant, and owns `sqlite3_vec` and `fast_llama`, whose crate builds llama.cpp with CMake using Metal for Apple silicon and Vulkan for Windows x64. Shared packages reach it through two ports that are null until an app binds them: `semanticSearchProvider` (`moodiary_data`) and `localAssistantProvider` (`moodiary_agent`). Cloud and on-device chats each implement `AssistantBackend`, which owns prompts, history wording, limits and requests. The shared conversation and its UI go through that interface and `AssistantTraits` and never check which backend is active. Compare against `localProviderId` only to identify the provider itself (`LlmProvider.isLocal`). MCP resolves the current semantic index per tool call so installing or deleting a model preserves the server. Tool searches fall back to keywords without usable vectors and report lower bounds during backfill. Window-level Pigeon bridges tied to host windowing or app lifecycle belong in `desktop/` (`pigeons/window_events.dart`, `macos/Runner`, `windows/runner`). All other app-level Flutter-to-native calls use Pigeon APIs in `moodiary_native` (clipboard, location, reminder notifications and permission, file staging, keyboard height, background keep-alive; `windows/` implements the desktop APIs in C++). Avoid ad-hoc MethodChannels and native feature code in app runners. `sharedDarwinSource: true` shares Swift sources between iOS and macOS. The `mhaptics` plugin in `foundation` belongs exclusively to `mui`. One pigeon file per feature, generating only the platforms it needs, all into one Kotlin package and one Swift module; each platform's error class comes from the first file that targets it (in `moodiary_native`, Kotlin and Swift: `html_clipboard.dart`), and every later file sets `includeErrorClass: false` for that platform, while Windows C++ outputs use `moodiary_native::<feature>` namespaces.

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

### mui: the widgets-layer component library (internals in [mui/AGENTS.md](packages/foundation/mui/AGENTS.md))

- Business UI imports `package:mui/mui.dart` for components and Flutter widgets. mui and the app import neither Material nor Cupertino; `tool/check_layers.dart` enforces it (`flutter_tiptap` keeps Cupertino's selection controls). Third-party packages that draw Material themselves get their colors from our side: `AssistantMarkdown` sets every gpt_markdown color, the picker delegate overrides wechat_assets_picker's theme, and `PickerScope` supplies the strings it reads. Use `MuiTestApp` from `package:mui/testing.dart` for widget tests.
- Read fonts, color roles, density, radii and motion from `context.theme`; use `MuiTheme` for a local override.
- Surfaces, overlays and non-pill controls (>4px) use G2 continuous corners via `MuiShape` (`RoundedSuperellipseBorder` / `ShapeDecoration`) and `MClip` (`ClipRSuperellipse`); circles, true pills (`StadiumBorder`) and micro-radii (<=4px) stay circular/stadium. Derive container radii from `theme.containerRadius(.group | .modal)`, control radii from `MuiRadius.forHeight(...)`, and nested inner radii concentrically with `MuiRadius.inside(outer, inset)` (reading the enclosing container's radius via `MuiRadius.of(context)` / `MSurface.radiusOf(context)` when inside `MSurface`, `MSheet`, `MPopover`, `MMenu`, `MListGroup` or `MGlassContainer`).
- Density mode is the app's fixed component style (mobile touch, desktop pointer); every component still takes touch, mouse and keyboard, and live input only changes feedback (axes in [mui/AGENTS.md](packages/foundation/mui/AGENTS.md)).
- Tactile feedback goes through `MHaptics` (controlled by `MuiApp.hapticsEnabled` / `MHapticsScope`, backed by `mhaptics` Android LRA / iOS Taptic Engine by default with a pluggable `MHapticsDriver`, silent on desktop and mouse input) instead of calling `HapticFeedback` directly.
- Use `MField` for text input and search, with `errorText` for validation. The six-cell LAN PIN owns its hidden editor. Limit read-only selection to assistant messages, with one `MSelectionArea` per selectable message.
- Give each setting row a single action. Put options that depend on another row under it with `MListSubgroup`, and leave them out while that row is off or not configured.
- Use `MSheet` for forms and multi-field flows, `MSelect` / `MListTile.select` for single-choice values, `MMenu` (with `MMenuHeader` / `MMenu.showBuilder` for grouped live selection) for anchored actions and value menus, `MAlert` for confirmations (at most 2 actions), `MPopover` for anchored custom panels, and `MTooltip` for control hints. Value selection menus (`MSelect`, `MListTile.select`, filter/sort/view menus) are text-only with a trailing `accentText` check mark (`MSelectOption` carries no `icon`); command/action `MMenu`s may use semantic verb icons consistently across a group, never decorative or repeated icons. Use `toast` (mounted via `MToastHost`) for passive feedback and `MSnackbar` for actionable/undoable feedback. Build route pages with `MPage` and imperative routes with `MPageRoute`.
- Business UI reads semantic tokens from `MuiColors`. `MuiAccent` offers only the 18 Radix presets whose solid fill reaches about 3:1 on page backgrounds and does not read as a tinted gray, defaults to `gray` (also for unknown stored names), and determines the paired gray scale. Raw Radix steps stay inside mui's theme engine and come from the official Radix 12-step tables. Accent and status solid fills and their contrast foregrounds use those values as-is. The high-contrast theme strengthens text and boundaries.
- Use `background` for pages, `fillSubtle` for low surfaces, `fillTint` for faint neutral tints, and `fill`/`fillHover`/`fillPressed` for gray controls at rest, on hover and on press. Use `selected`/`onSelected` for neutral selection such as navigation, and `thumb` for the segmented control thumb. Use `raised` for floating surfaces, `divider` for separators, and `border`/`borderHover` for control and surface outlines. Use `textMuted` for secondary text and icons, and `text` at `states.disabledOpacity` for disabled content.
- Use `accent`/`accentHover`/`accentPressed` with `onAccent` for solid primary actions, `accentSoft`/`accentSoftHover`/`accentSoftPressed` with `onAccentSoft` for secondary soft fills and search matches, `accentSoftSubtle` for faint accent tints, and `accentBorder`/`accentBorderHover` for accent outlines. Selected chips and tags use `chipSelected`/`chipSelectedHover`/`chipSelectedPressed` with `onChipSelected` (soft for colored presets, solid under `gray`), and the switch's on-state thumb uses `switchThumb`. Use accent for progress and selected or on states in controls such as chips and switches. Tool icons, desktop sidebar/rail navigation, unselected controls and inputs use gray; the mobile bottom tab bar (`MGlassNavBar`) keeps a neutral `selected` pill while tinting its active tab icon/label and primary action with `accentText`. Menu highlights use soft neutral fills (`fill` for selected / open submenu, `fillHover` for active hover or keyboard focus, and `danger.subtle` for destructive rows) with normal foreground text and an `accentText` check mark. Use `accentText` for links and emphasized text, `focus` for focus rings, and `selection` for text selection. The component that owns an interactive background supplies its rest, hover and pressed fills. Neutral ghost controls use `fill` on hover and `fillHover` on press. Reserve explicit interaction overlays for media and custom colors.
- `colors.status(...)` exposes fixed Radix red (danger), grass (success), amber (warning) and blue (info), each with `solid`, `solidHover`, `solidPressed`, `onSolid`, `subtle`, `subtleHover`, `subtlePressed`, `onSubtle`, `text` and `border`. Heatmaps use `chartLow` and `chartHigh` as endpoints, and graph edges use `chartIncoming` and `chartOutgoing`.
- mui has zero `moodiary_*` deps and ships its own slang strings.

### i18n: slang, not gen-l10n (details in [moodiary_i18n/AGENTS.md](packages/core/moodiary_i18n/AGENTS.md))

Four physically isolated pure-Dart `slang` catalogs match the 5-layer DAG—all configured with `locale_handling: false`, `lazy: false`, and `flutter_integration: false`, exposed through `show`-trimmed barrels and Flutter `LocalizationsDelegate`s: `mui` (`foundation`, `GlobalMuiLocalizations`, `context.muiL10n` / `MuiLocalizations.of(...)`), `moodiary_i18n` (`core` tier 0, 16 shared namespaces, `GlobalAppLocalizations` + `AppLocaleController`, `context.l10n` / `l10n`), `mobile` (`lib/app/picker/i18n`, `GlobalPickerLocalizations`, `context.pickerL10n` / `pickerL10n`), and `desktop` (`lib/app/i18n`, `GlobalDesktopLocalizations`, `context.desktopL10n` / `desktopL10n`). **i18n** is the mechanism, **l10n** the resolved strings, **Localizations** Flutter's delegate chain.

- Locale state flows through Riverpod 3 `appLocaleProvider` in `moodiary_startup` (`ref.watch(appLocaleProvider)` watches `AppLocaleController.listenable`, `MoodiaryKVs.language`, and OS `didChangeLocales`); writing `MoodiaryKVs.language.set(...)` updates the locale automatically.
- Widgets use `context.l10n.xxx` (or the host/mui counterpart, rebuilding on language change); services / export / callbacks use top-level `l10n.xxx` (`desktopL10n` / `pickerL10n` in host apps). Parameters are named.
- Shared feature namespaces live under `packages/core/moodiary_i18n/lib/src/i18n/` (16 namespaces; host-exclusive copy stays in `mobile/lib/app/picker/i18n/` and `desktop/lib/app/i18n/`).
- After editing any of the 4 `*.i18n.yaml` catalogs, run `fvm dart tool/task.dart i18n` (generated files are committed). `tool/check_generated.dart` and `tool/check_layers.dart` enforce slang freshness, bilingual YAML parity, and AST dead-key checks across all 4 catalogs.
- Text for the model (prompts, tool descriptions, tool results) is hardcoded English and never enters i18n; text for the user goes through slang.
- Some Chinese literals are kept on purpose (font family names, legal text, stress-test marker); check moodiary_i18n's list before translating one.

### KV: MMKV, synchronous

- `IKVStorage.set` / `remove` / `clear` return `void`; `init` and SecureKV stay async. Detect "no value" with `containsKey`.
- Keys may use only int / bool / double / String / List<String>; a test guards it.
- `KVStore.instance` / `SecureKVStore.instance` hold the installed stores. Widgets watch `kvValueProvider(key)` for keys with defaults or `kvValueOrProvider(key, fallback)` otherwise; these reactive providers live in `moodiary_storage`.
- Secrets (app-lock PIN, third-party API keys) live in `MoodiarySecureKVs`. In widgets use `secretKvProvider(key)` and `ref.invalidate` after every write.
- Never touch `password` directly; go through `AppLockPin` (Argon2id PHC string). `appStartupProvider` loads the credential; widgets watch `appLockEnabledProvider`.

### Full-text search

The FTS5 tokenizer is the git dependency `sqlite3_simple` (not in this repo); details in [moodiary_data/AGENTS.md](packages/feature_base/moodiary_data/AGENTS.md).

### Rust: several `fast_*` packages, one native library each

Principle: split freely, never duplicate dependencies. http / sync / llm share one network base in `fast_core`; graph lives there too. Each package ships its own crate, native library, hook (via `rust_hook`), about.toml, rust-toolchain and Cargo.lock.

| Package | Owner | Loading |
|---|---|---|
| fast_core | one owner per facade: http.dart -> moodiary_http, sync.dart -> moodiary_sync, llm.dart -> moodiary_assistant, graph.dart -> moodiary_diary (`_rustFacadeOwners`) | lazy |
| fast_image | whole repo | startup, `FastImageRuntime.init` |
| fast_press | moodiary_export (`_nativePkgOwners`) | first export |
| fast_zip | moodiary_export / moodiary_sync (`_nativePkgOwners`) | first archive / extract |
| fast_crypto | whole repo | facade self-initializes per call |
| fast_llama | moodiary_local_ai (`_nativePkgOwners`) | first model load (macOS) / hardware probe (Windows) |

- Flutter tests and desktop builds share a host target, so the Rust and license hooks run by default on the host. The `Dart` job in `quality.yml` opts out for tests with `hooks.user_defines.<pkg>.build_assets: false` for Rust and `hooks.user_defines.<app pub name>.licenses: false` for each app in the workspace root pubspec. **Two third-party code assets are needed by the tests** — `sqlite3_vec` and `sqlite3_simple` build for the host (`diary_fts` cannot even be created without the `simple` tokenizer), which is why the root pubspec dev-depends on `moodiary_data` and `sqlite3_vec`.
- Initialize each native runtime before constructing its opaque handles (`CancelToken`); handles cannot cross native libraries. After touching `rust/src/api` run `fvm dart tool/task.dart gen-rust`.
- Use FRB for the in-repo native libraries.
- New iOS native frameworks need a required-reason check; `mobile/ios/scripts/embed_framework_privacy_manifests.sh` writes manifests from `mobile/ios/PrivacyManifests/` (`fast*` get `rust.xcprivacy` automatically; add any other framework to the script).
- No `[workspace.dependencies]`: the same crate is pinned per package, and `tool/check_generated.dart` fails on drift across Cargo.toml, toolchain channel and FRB / ffigen pins.
- Each app calls `buildLicenseManifest(args)` from `license_hook` in its `hook/build.dart` and bundles `assets/licenses/third_party.json`. Generation requires `cargo-about` 0.9.2. The hook scans the in-repo crates (`fast_llama` for desktop) and merges the root `third_party.json` of `sqlite3_simple`, `flutter_tiptap`, `mui` and, for desktop, `sqlite3_vec`, resolved through the workspace `.dart_tool/package_config.json`.
- Keep zip handling in Rust; LAN archives use entry-level AES-256 encryption.
- `lanProtoVersion` is 5: `lan_receiver._admit` requires the `x-moodiary-proto` header to equal 5.
