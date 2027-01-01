---
name: moodiary-i18n
description: Add, change or move user-visible strings in Moodiary (slang, *.i18n.yaml), or change language handling.
---

# Moodiary translations

| Catalog | Source | Access |
|---|---|---|
| App | `packages/core/moodiary_i18n/lib/src/i18n/<feature>_{zh,en}.i18n.yaml` | `context.l10n` in widgets, top-level `l10n` elsewhere |
| mui | `packages/foundation/mui/lib/src/i18n/{zh,en}.i18n.yaml` | `context.muiL10n` |

After editing, run `fvm dart tool/task.dart i18n` and commit the generated files. A missing English key or mismatched parameter fails to compile.

- Only `context.l10n` rebuilds on a language change.
- Packages under `packages/` never use the `desktop` and `picker` namespaces. Only `moodiary_i18n` and mui install slang.
- Write `l10n.xxx.yyy` in full; the unused-key search matches that literal.
- Plural keys have the same shape in every locale, so Chinese uses a plural node with only `other`. The count parameter is `count`. A message with several counts links one plural key per count with `@:<ns>.<key>`.
- Name enum-to-label members `label`.
- To change the language, write `MoodiaryKVs.language`. `appLocaleProvider` is the only place that resolves it.

## What gets translated

- Text for the user goes through slang. Text for the model (prompts, tool descriptions, tool results) is hardcoded English.
- Sync events carry no strings: add a `SyncEventReason` or payload field, and let the log page choose the text.
- These Chinese literals stay: font family names, the stress-test diary title marker, the ICP filing number, the Tianditu attribution, and `logger.e` / `assert` messages.

To list unused keys, run this in `packages/core/moodiary_i18n`. It also lists `common` keys used only through `@:` links.

```bash
fvm dart run slang analyze --full --source-dirs=../../../packages,../../../mobile,../../../desktop
```
