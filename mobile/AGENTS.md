# Mobile: the composition root

Composition-root details for dependency injection, bootstrap, and app mounting.

## Dependency injection

- `lib/main.dart` wraps `AppStartupWidget` in a standard Riverpod 3 `ProviderScope(retry: (_, _) => null, overrides: buildMobilePortOverrides())`, above the navigator and all routes.
- `lib/app/di/overrides.dart` binds `filePickerProvider`, `heifDecoderProvider`, `notificationPermissionProvider`, `diaryShareHandlerProvider`, `videoPlayerPortFactoryProvider`, `videoSurfaceBuilderProvider` and `videoAmbientPortFactoryProvider`. It also wires the HTTP error toast via `httpClientProvider`, backup via `backupArchiveProvider` and legacy export via `legacyDataExporterProvider`. Verify all ten in `test/app/di/port_overrides_test.dart`, not with runtime startup assertions.
- `lib/app/di/app_startup.dart` owns single-shot offline `appStartupProvider` in three ordered phases (`main.dart` defers the first frame until it settles): (1) non-blocking system UI plus parallel `MGlassApp`, `FastImageRuntime`, and platform directory bootstrap; (2) sequential `SecureKV`, `MMKV`, `AppLockPin`, and locale — strictly before opening the database; (3) parallel database and `SyncLogger`, legacy probe, theme, `appRouterProvider`, and finally migration-gated `resumeDataStartup` (which sequentially runs migrations, reminders, legacy mood scenes, starts the watchers, and schedules post-frame background maintenance). Post-frame maintenance purges stale `sync-media` staging files through `syncOperationGuardProvider.tryRun`; if a sync already holds the guard, cleanup is skipped for that launch and deferred to the next startup. On success `_EagerInitialization` keeps the watchers subscribed and the app watches the router.
- On failure `BootFailurePage` offers copyable error/stack details, the log path when available, and `resetAllData`, not an in-process retry. In `lib/app/di/bootstrap.dart`, reset checks `ref.read(moodiaryDatabaseAsyncProvider.exists)` before reading: never create a database just to erase it. If opening failed or never started, delete its files. If clearing an open database fails, dispose existing watchers, close it and delete its files. If the database still cannot be erased, throw before clearing KV or SecureKV (including the app-lock PIN). If startup failed before KV/SecureKV were installed, reset still deletes the `mmkv/` directory and clears `FlutterSecureStorage`.

## macOS development target

- `macos/` runs the app on the desktop for building and verifying the desktop design system. It is not in the release pipeline (`tool/release.dart`, fastlane, CI) and has no signing setup.
- Deployment target is macOS 14.0 (flutter_onnxruntime and fc_native_video_thumbnail require it); the app is sandboxed with network-client and user-selected-file entitlements, bundle id `cn.yooss.moodiary`.
- `moodiary_native` pigeon APIs are Android/iOS only, so features behind them are unavailable on macOS until the desktop host layer adds implementations.

## App theme and localization

- Keep `MaterialUiCompatibilityBridge` in `MaterialApp.builder`, outside `MToastHost`, so overlays receive the compatibility theme.
- Use `material_ui`'s `GlobalMaterialLocalizations.delegates` from the mui barrel, together with `GlobalMuiLocalizations.delegate`; do not substitute the same-named delegates from `flutter_localizations`.
- Preserve both slang's `TranslationProvider` for app strings and Flutter's delegate chain for mui strings.
