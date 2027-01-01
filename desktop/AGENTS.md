# Desktop composition

- `window_manager`, `nativeapi` and window Pigeon bridges stay in `lib/app/window/`.
- Closing hides the window on macOS. On Windows it quits, unless `MoodiaryKVs.desktopCloseToTray` is on and the tray icon is mounted.

## Writes and quitting

- Register pending edits with `OpenDiaryRegistry.registerFlush`, and call `markEdited` before debouncing.
- Run batch mutations, recycle and undo, place changes, image optimization and storage cleanup in `WriteScope.run(context, write)`, after any confirmation.
- A false result means the app is exiting: keep the selection and show no progress or success. Let write failures reach the scope before handling them in the UI.
- Failed or stalled saves and active transfers prompt before quitting.
