# moodiary_i18n: translation conventions

| Word | Meaning | Used in |
|---|---|---|
| i18n | the mechanism: externalized strings, locale resolution, plurals, codegen | package `moodiary_i18n`, `lib/src/i18n/`, `slang.yaml`, `fvm dart tool/task.dart i18n` |
| l10n | the resolved strings object for one locale | `context.l10n`, top-level `l10n`, `context.muiL10n` |
| Localizations | Flutter's `Localizations` delegate chain | `GlobalAppLocalizations`, `GlobalMuiLocalizations` / `MuiLocalizations` |

Name enum-to-label members `label` (see `Language.label`).

## Two independent slang outputs

Both `moodiary_i18n` and `mui` use `locale_handling: false`, `lazy: false`, `string_interpolation: braces`, and `pluralization.default_parameter: count`:

| | Source | Delegate & controller | Symbols |
|---|---|---|---|
| App | `packages/core/moodiary_i18n/lib/src/i18n/<ns>_{zh,en}.i18n.yaml` (18 namespaces) | `GlobalAppLocalizations.delegate` + `AppLocaleController` | `Translations` / `AppLocale` / `context.l10n` / `l10n` |
| mui | `packages/foundation/mui/lib/src/i18n/{zh,en}.i18n.yaml` | `GlobalMuiLocalizations.delegate` | `MuiLocalizationsData` / `MuiLocale` / `context.muiL10n` |

- **App**: `AppLocaleController` caches pre-built `Translations` for every `AppLocale` (with the Chinese plural resolver baked into `buildSync`), exposes synchronous `setLocale` and `listenable`, and backs top-level `l10n` for non-UI services. Each app wraps `MuiApp.router` in `AppLocaleScope` (which observes system locale changes and `AppLocaleController.listenable`) and registers `GlobalAppLocalizations.delegate`. `context.l10n` reads `Localizations.of<Translations>(context, Translations)` and falls back to `AppLocaleController.currentTranslations` in bare `MuiTestApp` widget tests.
- **mui**: `MuiApp` installs `GlobalMuiLocalizations.delegate` (with the Chinese plural resolver baked into both `load` and `MuiLocalizations` fallback). Strings always come from mui's own table, never `MaterialLocalizations`. Gate: `mui/test/i18n_test.dart`.

## Namespaces and boundaries

App namespaces (18): `app`, `assistant`, `common`, `desktop`, `diary`, `editor`, `export`, `insights`, `lock`, `mcp`, `media`, `migration`, `picker`, `reminder`, `share`, `storage`, `sync`, `ui`.

- `l10n.desktop.*` holds desktop host shell copy (window chrome, menu bar, shortcuts sheet, pane toggles, Finder menu, exit prompts) and is restricted to `desktop/`.
- `l10n.picker.*` holds mobile media picker copy and is restricted to `mobile/`.

## Plurals and static gates

- Plural keys share the same node shape across locales (`zh` defines `other`; `en` defines `one` and `other`), defaulting to parameter `count`. Multi-count messages link public camelCase sub-plural nodes via `@:<ns>.<helper>` in both `zh` and `en` so generated override signatures match.
- `tool/check_generated.dart` enforces in-memory slang freshness for both `moodiary_i18n` and `mui`, plus bilingual YAML key, node-shape, and `{param: Type}` parity.
- `tool/check_layers.dart` enforces the `desktop/` and `mobile/` namespace boundaries and runs lexical-scope AST dead-key checks across Dart sources and YAML `@:` links (local aliases such as `final t = context.l10n.editor.toolbar;` are allowed).

## Content boundaries

- **The reader decides whether a string goes through slang**: text for the model (`moodiary_assistant/lib/src/data/`) is hardcoded English, never i18n; text for the user goes through slang. The UI summary comes from `AssistantToolSpec.summaryOf` and is separate from the model-facing tool result.
- **Sync events carry no strings**: `SyncEvent` has only kind / level / reason / payload, and the log page picks l10n by kind / reason — add a `SyncEventReason` or payload field instead of a sentence. `SyncException` uses `l10n.sync.err*`. `_kindLabel` / `_kindIcon` are exhaustive switches, so a new kind without a string is a compile error.
- **Chinese literals that stay**: font family names, the stress-test diary title marker, the ICP filing number and Tianditu attribution (legal identifiers), and `logger.e` / `assert` messages.
