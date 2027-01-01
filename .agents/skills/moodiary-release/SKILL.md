---
name: moodiary-release
description: Prepare, publish or fix a Moodiary release on Android, iOS, macOS or Windows, or change the release and CI workflows. Run release commands only when the user asks for a release.
---

# Moodiary release

Run from `develop` with a clean tree in sync with origin. Published releases are immutable, and `publish` and `ios-submit` reach users, so run each only when the user asks for that step.

```bash
fvm dart tool/release.dart --bump patch     # open the release/X.Y.Z PR (or pass X.Y.Z)
fvm dart tool/release.dart publish          # verify and publish the Android/macOS/Windows draft, creating tag vX.Y.Z
fvm dart tool/release.dart ios-beta         # iOS-only TestFlight rebuild (--ref ios-fix/X.Y.Z)
fvm dart tool/release.dart ios-submit <N>   # submit TestFlight build N to the App Store (--ref ios-fix/X.Y.Z)
```

1. **Prepare**: review the generated `CHANGELOG.md` section in the release PR. CI never generates it.
2. **Build**: merging the PR runs `publish-release.yml` on `merge_commit_sha`. The draft appears only after the Android, macOS and Windows builds all succeed; if one fails, re-run the failed jobs.
3. **Publish**: the tag must stay on `merge_commit_sha`, because F-Droid rebuilds the APK from it.

## iOS

- iOS ships independently: test the TestFlight build, then run `ios-submit`.
- The two fastlane `release_notes.txt` hold a generic bug-fix line. List significant changes there before submitting (App Review 2.3.12), and restore the line afterwards.
- After a rejection, branch `ios-fix/X.Y.Z` from `vX.Y.Z`, push the fix, run `ios-beta` and `ios-submit <N>` with `--ref ios-fix/X.Y.Z`, then cherry-pick the fix to `develop`.
- Submit an app's first version by hand with `skip_metadata`.

## Desktop

- macOS exports a notarized DMG and a signed Mac App Store package, which stays a workflow artifact. Local builds keep the development signing in `AppInfo.xcconfig`.
- The Windows installer is unsigned and per-user, built with the Inno Setup version pinned in `windows-release.yml`. Silent uninstalls keep user data.

## Changelog and CI

- `Changelog: skip` in the squashed commit body, or the scopes `chore(deps|readme|pr|pull)`, keeps a PR out of the changelog.
- `quality.yml` skips draft PRs. On PRs it checks only affected packages and changed crates; `workflow_dispatch` checks everything.
- Signing secrets are base64. Their names are in the release workflows.
