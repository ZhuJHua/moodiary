---
name: moodiary-i18n
description: Add, change or move user-visible strings in Moodiary (slang, *.i18n.yaml), or change language handling.
---

# Moodiary translations

Two slang catalogs, each behind a Flutter `LocalizationsDelegate`: the App (`moodiary_i18n`, `context.l10n` / top-level `l10n`) and mui (`context.muiL10n`). **i18n** is the mechanism, **l10n** the resolved strings, **Localizations** Flutter's delegate chain.

- Widgets use `context.l10n.xxx` (rebuilds on language change); services / export / callbacks use top-level `l10n.xxx`. Parameters are named. Write `l10n.xxx.yyy` in full.
- One namespace file per feature under `packages/core/moodiary_i18n/lib/src/i18n/`; other packages do not install slang (mui excepted).
- After editing a `*.i18n.yaml` file run `fvm dart tool/task.dart i18n` (generated files are committed). A missing English key or a mismatched parameter fails to compile.
- To change the language, write `MoodiaryKVs.language`; `appLocaleProvider` applies it.
- Text for the model (prompts, tool descriptions, tool results) is hardcoded English and never enters i18n; text for the user goes through slang.
- Some Chinese literals are kept on purpose (font family names, legal text, stress-test marker); check moodiary_i18n's list before translating one.

| Word | Meaning | Used in |
|---|---|---|
| i18n | the mechanism: externalized strings, locale resolution, plurals, codegen | `moodiary_i18n`, `lib/src/i18n/`, `slang.yaml`, `fvm dart tool/task.dart i18n` |
| l10n | the resolved strings object for one locale | `context.l10n`, top-level `l10n`, `context.muiL10n` |
| Localizations | Flutter's `Localizations` delegate chain | `GlobalAppLocalizations`, `GlobalMuiLocalizations` / `MuiLocalizations` |

Name enum-to-label members `label` (see `Language.label`).

## Two catalogs

| | Source | Delegate | Access |
|---|---|---|---|
| App | `packages/core/moodiary_i18n/lib/src/i18n/<ns>_{zh,en}.i18n.yaml` | `GlobalAppLocalizations` | `context.l10n` / `l10n` |
| mui | `packages/foundation/mui/lib/src/i18n/{zh,en}.i18n.yaml` | `GlobalMuiLocalizations`, installed by `MuiApp` | `context.muiL10n` |

- App strings use one namespace per feature. `desktop` holds the desktop shell (menu bar, shortcuts, tray, exit prompts) and `picker` the mobile media picker; packages under `packages/` use neither.
- `AppLocaleController` holds the process-wide locale, which backs the top-level `l10n` and `Intl.defaultLocale`. `context.l10n` falls back to it where no delegate is installed, as in bare `MuiTestApp` tests.
- `appLocaleProvider` (`moodiary_startup`) is the only place that decides the language: `MoodiaryKVs.language`, or the system's preferred languages matched by Flutter's `basicLocaleListResolution`, else English. It writes `AppLocaleController`; settings only write the KV.
- mui strings always come from mui's own table, never `MaterialLocalizations`.

## Writing translations

- Write `l10n.xxx.yyy` in full.
- `fallback_strategy: none` makes a missing English key or a mismatched parameter a compile error.
- Plural keys have the same node shape in every locale, so Chinese sides are plural nodes with only `other`. The count parameter is `count`. A message with several counts links one plural key per count via `@:<ns>.<key>`.
- To look for unused keys, run `fvm dart run slang analyze --full --source-dirs=../../../packages,../../../mobile,../../../desktop` here. It matches the literal `l10n.xxx.yyy` and does not follow `@:` links, so it also lists `common` keys used only through links.

## Content boundaries

- **The reader decides whether a string goes through slang**: text for the model (`moodiary_assistant/lib/src/data/`) is hardcoded English, never i18n; text for the user goes through slang. The UI summary comes from `AssistantToolSpec.summaryOf` and is separate from the model-facing tool result.
- **Sync events carry no strings**: `SyncEvent` has only kind / level / reason / payload, and the log page picks l10n by kind / reason — add a `SyncEventReason` or payload field instead of a sentence. `SyncException` uses `l10n.sync.err*`. `_kindLabel` / `_kindIcon` are exhaustive switches, so a new kind without a string is a compile error.
- **Chinese literals that stay**: font family names, the stress-test diary title marker, the ICP filing number and Tianditu attribution (legal identifiers), and `logger.e` / `assert` messages.
