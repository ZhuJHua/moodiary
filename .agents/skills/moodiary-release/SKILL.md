---
name: moodiary-release
description: Prepare, publish, hotfix, or merge Moodiary releases and PRs across Android, iOS, macOS, Windows, and F-Droid. Use when running tool/release.dart, submitting to TestFlight/App Store, editing release notes/Info.plist/installers, or squash-merging PRs.
---

# Moodiary Release & PR Merge Workflow

## Commands (run on `develop`, clean tree, in sync with `origin`)

```bash
fvm dart tool/release.dart --bump patch     # prepare release/X.Y.Z PR (or explicit X.Y.Z)
fvm dart tool/release.dart publish          # verify & publish the Android/macOS/Windows draft release (creates tag vX.Y.Z)
fvm dart tool/release.dart ios-beta         # optional iOS-only TestFlight rebuild (--ref ios-fix/X.Y.Z)
fvm dart tool/release.dart ios-submit <N>   # submit TestFlight build N to App Store (--ref ios-fix/X.Y.Z)
```

## Release Pipeline & One-Way Doors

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

## App Store & PR Guardrails (Dated Decisions)

- **No App Store distribution in France (decided 2026-11-02)**: Moodiary ships AES, TLS and Argon2 via Rust (`ring`, `rustls`, `argon2`). On 2026-11-02 App Store Connect's encryption questionnaire was answered with standard non-Apple algorithms and no distribution in France, allowing `ITSAppUsesNonExemptEncryption` to stay `false` in `mobile/ios/Runner/Info.plist`. Never enable France availability or add proprietary cryptography without re-answering the questionnaire and filing a French encryption declaration first.
- **iPhone Duo deferred past first release (decided 2026-11-02)**: Do not block initial App Store releases on iPhone Duo adaptation. From **April 2027**, App Store submissions require Duo screenshots (outer `1398×2034`, inner `2007×2853`) and the iOS 27 SDK (check `flutter/flutter#195401` on cold-start unfolded inner displays).
- **Squash-merge with title only (decided 2026-10-29)**: Always merge PRs with `gh pr merge <N> --squash --subject "<title> (#<N>)" --body ""` (empty commit body, unless `Changelog: skip` is explicitly needed). PR descriptions list only what changed in short bullets—report verification notes and caveats in chat instead.
