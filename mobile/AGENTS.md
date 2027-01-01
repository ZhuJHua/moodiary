# Mobile composition

- Startup contributions run in the order mobile, sync, reminder, MCP. Android restores the MCP keep-alive before the service.
- `main.dart` defers the first frame until `appStartupProvider` settles. Boot and migration recovery share `resumeDataStartup`, which awaits reminders before legacy mood scenes and then starts auto-sync.
- After the first frame, sync purges tombstones and stale `sync-media` files. If `syncOperationGuardProvider.tryRun` is busy, that waits until the next launch.
- If startup failed before the KV stores were installed, reset still deletes the `mmkv/` directory and clears `FlutterSecureStorage`. The rest is in the [shared reset](../packages/feature_base/moodiary_startup/AGENTS.md).
- Pass the app's one router to `ReminderNavigation`, which defers notification taps on lock and migration routes, and to `AppLockObserver`.
- Media pickers live in `lib/app/picker/`; shared packages reach them through ports. `PickerScope` supplies the Material localizations that `wechat_assets_picker` needs.
- Android uses AGP's built-in Kotlin and the new DSL (`android.builtInKotlin`, `android.newDsl`), with the Gradle daemon pinned to JVM 21.
