# Mobile: the composition root

Composition-root details for dependency injection, bootstrap, and app mounting.

## Dependency injection

- `lib/main.dart` wraps `AppStartupWidget` in a standard Riverpod 3 `ProviderScope(retry: (_, _) => null, overrides: buildMobilePortOverrides())`, above the navigator and all routes.
- `lib/app/di/overrides.dart` binds `startupContributionsProvider`, `filePickerProvider`, `heifDecoderProvider`, `notificationPermissionProvider`, `diaryShareHandlerProvider`, `videoPlayerPortFactoryProvider`, `videoSurfaceBuilderProvider` and `videoAmbientPortFactoryProvider`. It also wires the HTTP error toast via `httpClientProvider`, backup via `backupArchiveProvider` and legacy export via `legacyDataExporterProvider`. Verify these bindings in `test/app/di/port_overrides_test.dart`, not with runtime startup assertions.
- `lib/app/di/app_startup.dart` wraps `runAppStartup` from `moodiary_startup` in the single-shot `appStartupProvider`. `main.dart` defers the first frame until it settles. The mobile contribution configures system UI before phase 1 and warms `appRouterProvider` after theme initialization. On success `AppStartupFrame` keeps the watchers subscribed and the app watches the router.
- Bind contributions in order (mobile, sync, reminder, MCP). Sync opens its logger alongside the database. Both boot and migration recovery use `resumeDataStartup`, which awaits reminders before legacy mood scenes and starts auto-sync before the embedding watcher. After the frame, sync purges tombstones and stale `sync-media` staging files. If `syncOperationGuardProvider.tryRun` is busy, cleanup waits until the next launch. The embedding queue drains in the background and Android restores MCP keep-alive before the service.
- `main.dart` calls `registerThirdPartyLicenses()` from `moodiary_startup` before mounting the app. The mobile hook delegates manifest generation to `license_hook`.
- On failure, `BootFailurePage` from `moodiary_startup` offers copyable error and stack details, the log path when available, and `resetAllData`. The [shared reset](../packages/feature_base/moodiary_startup/AGENTS.md) runs reminder cancellation first. If startup failed before KV/SecureKV were installed, reset still deletes the `mmkv/` directory and clears `FlutterSecureStorage`.

## App theme and localization

- Mount `MuiApp.router` and keep the route's `MToastHost` in its builder. The app always uses touch density.
- Pass the same router to `ReminderNavigation` from `moodiary_reminder`. It defers notification taps on lock and migration routes using `isGateRoute` from `moodiary_router`. Pass the router to `AppLockObserver` from `moodiary_lock` for lock-on-hide.
- Pass `TranslationProvider.of(context).flutterLocale` and `AppLocaleUtils.supportedLocales` to `MuiApp.router`. `MuiApp` installs the `mui` and `Widgets` localization delegates; `PickerScope` installs third-party Material localizations.
