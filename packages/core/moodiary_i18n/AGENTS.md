# moodiary_i18n: translation conventions

Generate app and mui strings with slang. Pin package versions in the pubspecs.

| Word | Meaning | Used in |
|---|---|---|
| i18n | the mechanism: externalized strings, locale resolution, plurals, codegen | package `moodiary_i18n`, `i18n/`, `slang.yaml`, `fvm dart tool/task.dart i18n` |
| l10n | the resolved strings object for one locale | `context.l10n`, top-level `l10n`, `context.muiL10n` |
| Localizations | Flutter's `Localizations` chain | only `GlobalMuiLocalizations` / `MuiLocalizations` / `MuiLocalizationsData` |

Never name the App's copy `MoodiaryLocalizations` (it never goes through Flutter's chain), and never name enum-to-label methods `l10nText` (see `Language.label`).

Two unrelated slang outputs:

| | Source | Mode | Symbols |
|---|---|---|---|
| App | `i18n/flutter/<ns>_{zh,en}.i18n.json` | default (`LocaleSettings` + `TranslationProvider`) | `Translations` / `AppLocale` / `l10n` |
| mui | `mui/lib/src/i18n/{zh,en}.i18n.json` | `locale_handling: false` + hand-written delegate | `MuiLocalizationsData` / `MuiLocale` / `context.muiL10n` |

- **App**: `AppStartupWidget` mounts `TranslationProvider` after startup applies the stored language. KV stores only the preference enum. `MuiApp.router` takes its locale from `TranslationProvider.of(context).flutterLocale`.
- **mui**: `MuiApp` installs `GlobalMuiLocalizations.delegate`, which loads the generated `MuiLocalizationsData` for a `MuiLocale`. Components read strings through `context.muiL10n.ok`.
- mui strings always come from mui's own table, never `MaterialLocalizations`: material's wording changes with the SDK. Gate: `mui/test/i18n_test.dart`.

App namespaces: one file per feature, `common` plus `app` / `diary` / `assistant` / `export` / `sync` / `media` / `editor` / `ui` / `lock` / `share` / `picker`. Read as `l10n.diary.searchResult`; deleting a feature deletes its two files. Feature packages do not install slang (mui excepted).

- Widgets use `context.l10n.xxx` (rebuilds on language change); services / export / callbacks use top-level `l10n.xxx` (does not rebuild). Parameters are named.
- After editing `*.i18n.json` run `fvm dart tool/task.dart i18n` (output is committed).
- Dead-key check, inside `moodiary_i18n`: `fvm dart run slang analyze --full --source-dirs=../../../packages,../../../mobile`; it only sees `i18n/flutter`. Always write `l10n.xxx.yyy` in full, and do not end other variables with `translate_var`.
- mui's barrel only does `show MuiLocalizationsData`.
- Plural keys must have the same node shape in every locale, so Chinese sides are plural nodes with only `other`. `setupPluralResolvers()` (during `appStartupProvider`, before applying the stored language) falls back to `other` when zero/one forms are absent. A future plural key in mui goes through the delegate's `buildSync(cardinalResolver: ...)`.
- Non-base locales are deferred imports (`lazy: true`), so the App uses async `setLocale`, never `setLocaleSync`. mui pins `lazy: false` because its delegate returns a `SynchronousFuture` from `buildSync`. Gate: `mui/test/i18n_test.dart` checks for no `deferred as`.
- `timestamp` and `flat_map` are off in `slang.yaml` (noisy diffs, an extra full map).

**The reader decides whether a string goes through slang**: text for the model (system prompt, tool descriptions, argument schemas, tool return text; `moodiary_assistant/lib/src/data/`) is hard-coded English, never i18n; text for the user goes through slang. The UI summary comes from `AssistantToolSpec.summaryOf` and is separate from the model-facing tool result.

**Sync events carry no strings**: `SyncEvent` has only kind / level / reason / payload, and the log page picks l10n by kind / reason — add a `SyncEventReason` or payload field instead of a sentence. `SyncException` uses `l10n.sync.err*`. `_kindLabel` / `_kindIcon` are exhaustive switches, so a new kind without a string is a compile error.

**Chinese literals that stay**: font family names, the historical stress-test diary title marker, the ICP filing number and Tianditu attribution (legal identifiers), and `logger.e` / `assert` messages. Preserve their source values; these are not user-facing translation keys.
