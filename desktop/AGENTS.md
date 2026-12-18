# Desktop composition

- `lib/main.dart` mounts one Riverpod scope. Bind ports in `lib/app/di/overrides.dart` and cover them in `test/app/di/port_overrides_test.dart`. Startup contributions run in desktop, sync, reminder, MCP order.
- Build the router in `lib/app/router/` with shared startup gates. Use pointer density. `DesktopShell` retains section roots. A window-wide navigator presents settings as one centered `MSheet` over the bar and content. `DesktopSettingsView` owns the nested settings router. Idle lock covers the entire stack.
- Use one implicit Flutter view with `runApp`. Keep `window_manager` and `nativeapi` calls in `lib/app/window/`. Both runners start hidden. Configure chrome before runApp. Restore bounds outside build, force a hidden frame and show after rasterization or a two-second timeout. Preserve macOS traffic lights and the 138 px Windows caption area.
- Register pending writes with `OpenDiaryRegistry.registerFlush` and call `markEdited` before debouncing changes. Only live editors participate. Failed or stalled saves prompt Cancel or Quit anyway. Closing hides on macOS for Dock reopen. Cmd+Q and Windows close quit.
- App-local tests run the license hook. Install `cargo install cargo-about --version 0.9.2 --locked --features cli` or set `hooks.user_defines.moodiary_desktop.licenses` to false in the root pubspec for tests only.

## Screens vs shared code

- Share logic with mobile: repositories, providers and controllers, models, validation, i18n keys. Desktop never forks a provider to change layout.
- Split every routed feature page into its own desktop screen (`DesktopXxxPage` next to the mobile page); mobile is the behavior reference, not the layout reference. Share a widget only when it already looks right in both densities (`MoodGlyph`, editor body, media thumbnails, mui primitives).

## Surfaces, dividers and cards

Pick one grouping device per group; never stack them (a card plus dividers, a header plus an underline).

- Background: `fillSubtle` only for the main sidebar and the settings rail; list pane, content, details pane and settings content use `background`.
- Two line weights: `MDivider` (`divider`) for pane borders, the window bar edge, pinned footers and menu groups; `MListDivider`, the lighter row hairline, only between adjacent rows of setting, property and action lists. No line above the first row, below the last, or under a section header.
- Lists that drive the content pane (sidebar, diary, recycle bin, search results) have no row dividers: hover `fill`, current row `selected`, multi-selected rows `fillHover` with an 18 px round `MSelectMark`.
- Sections are a `MListHeader` plus spacing, never a filled or outlined box.
- A card is only a grid cell that is itself an object (media and attachment thumbnails, font and accent samples, month-calendar days): `fillSubtle`, group radius, no border, no shadow. One-dimensional lists, setting groups, forms and empty states never sit in a card.
- Tonal blocks (`fillSubtle`) hold embedded content only: audio and code blocks, the object summary in a confirm dialog, error logs. Status that blocks the page uses `MCallout`; field-level status is inline text.
- Shadows belong to floating layers only (`MSurface.floating`: menus, popovers, dialogs, toasts) and the light `MSegmented` thumb.
- Empty states and dialog headers use a bare 32 px icon (24 px in narrow panes), no tile. Chips and tags are `fill` pills, never `fillSubtle`; pressed or expanded toggles use `selected`. Disabled content uses `states.disabledOpacity` only.
