# Desktop composition

- `desktop/` holds window chrome, menus, shortcuts, the tray, the exit barrier and multi-pane composition. `window_manager`, `nativeapi` and window Pigeon bridges stay in `lib/app/window/`.
- There is one Flutter view. Both runners start hidden, restore bounds outside build and reveal after the first frame or a two-second timeout.
- macOS `PlatformMenuBar` and the Windows title bar menu share one command tree.
- Settings open as one centered `MSheet` on a window-wide navigator. `DesktopIdleLock` and sleep lock cover the whole stack, and a notification tap defers navigation until unlock.
- Startup contributions run in the order desktop, sync, reminder, MCP, local AI.
- Closing hides the window on macOS. On Windows it quits, unless `MoodiaryKVs.desktopCloseToTray` is on and the tray icon is mounted.
- Windows reminders fire only while the app runs.

## Writes and quitting

- Register pending edits with `OpenDiaryRegistry.registerFlush`, and call `markEdited` before debouncing.
- Run batch mutations, recycle and undo, place changes, image optimization and storage cleanup in `WriteScope.run(context, write)`, after any confirmation.
- A false result means the app is exiting: keep the selection and show no progress or success. Let write failures reach the scope before handling them in the UI.
- Failed or stalled saves and active transfers prompt before quitting.
