# moodiary_i18n: translation conventions

| Word | Meaning | Used in |
|---|---|---|
| i18n | the mechanism: externalized strings, locale resolution, plurals, codegen | `moodiary_i18n`, `lib/src/i18n/`, `lib/app/i18n/`, `lib/app/picker/i18n/`, `slang.yaml`, `fvm dart tool/task.dart i18n` |
| l10n | the resolved strings object for one locale | `context.l10n` / `l10n`, `context.muiL10n`, `context.pickerL10n` / `pickerL10n`, `context.desktopL10n` / `desktopL10n` |
| Localizations | Flutter's `Localizations` delegate chain | `GlobalAppLocalizations`, `GlobalMuiLocalizations` / `MuiLocalizations`, `GlobalPickerLocalizations`, `GlobalDesktopLocalizations` |

Name enum-to-label members `label` (see `Language.label`).

## Four physically isolated slang catalogs

Four independent pure-Dart `slang` catalogs match Moodiary's 5-layer DAG. All four set `locale_handling: false`, `lazy: false`, `flutter_integration: false`, `string_interpolation: braces`, and `pluralization.default_parameter: count`, and expose their generated symbols through `show`-trimmed barrels so slang internals never leak out:

| Layer | Catalog | Source | Delegate & controller | Symbols |
|---|---|---|---|---|
| `foundation` | `mui` | `packages/foundation/mui/lib/src/i18n/{zh,en}.i18n.yaml` | `GlobalMuiLocalizations.delegate` | `MuiLocalizationsData` / `MuiLocale` / `context.muiL10n` / `MuiLocalizations.of(...)` |
| `core` (tier 0) | `moodiary_i18n` | `packages/core/moodiary_i18n/lib/src/i18n/<ns>_{zh,en}.i18n.yaml` (16 namespaces) | `GlobalAppLocalizations.delegate` + `AppLocaleController` | `Translations` / `AppLocale` / `context.l10n` / `l10n` |
| `apps` (`mobile`) | `mobile/picker` | `mobile/lib/app/picker/i18n/{zh,en}.i18n.yaml` | `GlobalPickerLocalizations.delegate` | `PickerTranslations` / `PickerLocale` / `context.pickerL10n` / `pickerL10n` |
| `apps` (`desktop`) | `desktop` | `desktop/lib/app/i18n/{zh,en}.i18n.yaml` | `GlobalDesktopLocalizations.delegate` | `DesktopTranslations` / `DesktopLocale` / `context.desktopL10n` / `desktopL10n` |

- **Shared app (`moodiary_i18n`)**: `AppLocaleController` caches pre-built `Translations` for every `AppLocale` (with the Chinese plural resolver baked into `buildSync`), exposes `supportedLocales`, synchronous `setLocale`, and `listenable`, and backs top-level `l10n` for non-UI services. `AppLocale` exposes `.translations` and `.flutterLocale`. The barrel exports only `show AppLocale, Translations`. `context.l10n` reads `Localizations.of<Translations>(context, Translations)` and falls back to `AppLocaleController.currentTranslations` in bare `MuiTestApp` widget tests.
- **Locale reactivity (`moodiary_startup`)**: `appLocaleProvider` (`@Riverpod(keepAlive: true)`) replaces any widget-level locale wrapper—it watches `AppLocaleController.listenable`, listens reactively to `MoodiaryKVs.language.getNotifier()`, and observes OS `didChangeLocales` when `Language.system` is active. Each app's root widget simply calls `final appLocale = ref.watch(appLocaleProvider);` and passes `locale: appLocale.flutterLocale`, `supportedLocales: AppLocaleController.supportedLocales`, and its delegates to `MuiApp.router`. Settings only write `MoodiaryKVs.language.set(...)`.
- **mui**: `MuiApp` installs `GlobalMuiLocalizations.delegate` (with the Chinese plural resolver baked into both `load` and `MuiLocalizations` fallback). Strings always come from mui's own table, never `MaterialLocalizations`. Gate: `mui/test/i18n_test.dart`.
- **Host catalogs (`mobile/picker`, `desktop`)**: Each app owns its host-exclusive copy in its own single-namespace catalog (`mobile/lib/app/picker/i18n/` and `desktop/lib/app/i18n/`), registered via `GlobalPickerLocalizations.delegate` / `GlobalDesktopLocalizations.delegate` and backed by `AppLocaleController.currentLocale` for non-UI getters (`pickerL10n`, `desktopL10n`). Physical package/app boundaries make cross-host access impossible at compile time.

## Shared namespaces

Shared `moodiary_i18n` namespaces (16): `app`, `assistant`, `common`, `diary`, `editor`, `export`, `insights`, `lock`, `mcp`, `media`, `migration`, `reminder`, `share`, `storage`, `sync`, `ui`.

- Host-exclusive namespaces (`desktop_*`, `picker_*`) are forbidden in `moodiary_i18n`; desktop shell strings belong in `desktop/lib/app/i18n/` and mobile picker strings belong in `mobile/lib/app/picker/i18n/`.

## Plurals and static gates

- Plural keys share the same node shape across locales (`zh` defines `other`; `en` defines `one` and `other`), defaulting to parameter `count`. Multi-count messages link public camelCase sub-plural nodes via `@:<ns>.<helper>` (or `@:<helper>` in single-namespace catalogs) in both `zh` and `en` so generated override signatures match.
- `tool/check_generated.dart` enforces in-memory slang freshness across all 4 catalogs (`mui`, `moodiary_i18n`, `mobile`, `desktop`), rejects a root `i18n/` directory and host-exclusive namespaces in `moodiary_i18n`, and enforces bilingual YAML key, node-shape, and `{param: Type}` parity across all 4 directories.
- `tool/check_layers.dart` runs lexical-scope AST dead-key checks across all 4 catalogs (`moodiary_i18n`, `mui`, `desktop`, `mobile/picker`), including YAML `@:` links, local aliases (such as `final t = context.l10n.editor.toolbar;`), and `MuiLocalizations.of(...)`.

## Content boundaries

- **The reader decides whether a string goes through slang**: text for the model (`moodiary_assistant/lib/src/data/`) is hardcoded English, never i18n; text for the user goes through slang. The UI summary comes from `AssistantToolSpec.summaryOf` and is separate from the model-facing tool result.
- **Sync events carry no strings**: `SyncEvent` has only kind / level / reason / payload, and the log page picks l10n by kind / reason — add a `SyncEventReason` or payload field instead of a sentence. `SyncException` uses `l10n.sync.err*`. `_kindLabel` / `_kindIcon` are exhaustive switches, so a new kind without a string is a compile error.
- **Chinese literals that stay**: font family names, the stress-test diary title marker, the ICP filing number and Tianditu attribution (legal identifiers), and `logger.e` / `assert` messages.
