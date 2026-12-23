# Desktop composition

- `lib/main.dart` mounts one Riverpod scope. Bind ports in `lib/app/di/overrides.dart` and cover them in `test/app/di/port_overrides_test.dart`. Startup contributions run in desktop, sync, reminder, MCP order.
- `lib/app/shell/` composes the workspace, coordinates navigation across sections and dispatches commands and shortcuts.
- Build the router in `lib/app/router/` with shared startup gates and pointer density. `DesktopShell` (`SectionDeck`) lazily mounts and retains section roots. Its 240 px `MSidebar` morphs continuously to a 52 px `MNavRail` in sync with `WindowFrame`'s leading region (auto-collapsing below 1140 px or toggled via `Cmd+Shift+B`, with a floating overlay drawer in narrow windows); diary/assistant list panes (`Cmd+\`) and inspector/details panes (`Cmd+Shift+I`) collapse independently.
- A window-wide navigator presents settings as one centered `MSheet` over the bar and content. `DesktopSettingsView` owns the nested settings router. `DesktopIdleLock` and sleep lock cover the entire stack.
- `DesktopEditorPane` (in `moodiary_diary`) pairs the shared editor body with a customizable formatting toolbar (`DesktopToolbarPrefs` in `MoodiaryKVs.desktopEditorToolbar`, configured via drag-and-drop or `Option+Left/Right` in `DesktopEditorToolbarSettingsPage`), paragraph style menu, grouped mark/block/insert tools, `+ Insert` menu with held-selection focus restoration, `moodiary_native` image paste and rich HTML clipboard (`NSPasteboardTypeHTML`), session save status, and a writing-stats footer shown only while actively editing.
- Targets macOS 14+ with one implicit Flutter view (`runApp`). Keep `window_manager` and Pigeon (`pigeons/window_events.dart`) bridges in `lib/app/window/`. The macOS runner starts hidden, configures chrome before `runApp`, restores bounds outside build, forces a hidden frame and reveals after rasterization or a two-second timeout, centering macOS traffic lights in the 40 px bar.
- A notification tap reveals the window and defers navigation until unlocked.
- Register pending edits with `OpenDiaryRegistry.registerFlush` and call `markEdited` before debouncing changes. After confirmation, wrap batch mutations, recycle and undo, place changes, image optimization and storage cleanup in `WriteScope.run(context, write)`. `ExitInputGuard` installs the scope above the window navigator. A false result means exit has started. Keep the selection and skip progress and success feedback. Let write failures reach the scope before handling them in the UI. Failed or stalled saves and active transfers prompt before quitting. Closing hides the window for Dock reopen; `Cmd+Q` quits.
- App-local tests run the license hook. Install `cargo install cargo-about --version 0.9.2 --locked --features cli` or set `hooks.user_defines.moodiary_desktop.licenses` to false in the root pubspec for tests only.

## Surfaces, dividers and cards

Pick one grouping device per group; never stack them (a card plus dividers, a header plus an underline).

- Background: `fillSubtle` only for the main sidebar/rail and the settings rail; list pane, content, details pane and settings content use `background`.
- Two line weights: `MDivider` (`divider`) for pane borders, the window bar edge, pinned footers and menu groups; `MListDivider`, the lighter row hairline, only between adjacent rows of setting, property and action lists. No line above the first row, below the last, or under a section header.
- Lists that drive the content pane (sidebar, diary, recycle bin, search results) have no row dividers: hover `fill`, current row `selected`, multi-selected rows `fillHover` with an 18 px round `MSelectMark`.
- Sections are a `MListHeader` plus spacing, never a filled or outlined box.
- A card is only a grid cell that is itself an object (media and attachment thumbnails, font and accent samples, month-calendar days): `fillSubtle`, group radius, no border, no shadow. One-dimensional lists, setting groups, forms and empty states never sit in a card.
- Tonal blocks (`fillSubtle`) hold embedded content only: toolbar layout stage, audio and code blocks, the object summary in a confirm dialog, error logs. Status that blocks the page uses `MCallout`; field-level status is inline text.
- Shadows belong to floating layers only (`MSurface.floating`: menus, popovers, dialogs, toasts), drag feedback and the light `MSegmentedControl` thumb.
- Empty states and dialog headers use a bare 32 px icon (24 px in narrow panes), no tile. Unselected chips and tags are `fill` pills, never `fillSubtle`; pressed or expanded toggles use `selected`. Disabled content uses `states.disabledOpacity` only.
