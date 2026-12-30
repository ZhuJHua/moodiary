# mui: component library internals

Rules for working inside `packages/foundation/mui`. What business UI uses is in the root [AGENTS.md](../../../AGENTS.md).

## Theme

- Mount `MuiApp` or `MuiApp.router` (which also mount `MHapticsScope`, `MInputScope` and `MWindowClassScope`, configured via `hapticsEnabled` and `hapticsDriver`). `buildMuiTheme()` creates `MuiThemeData` with `MuiColors` and typography. Use `MuiTheme` for a local override and `AnimatedMuiTheme` for an animated change.
- Surfaces, text and borders use the Radix gray scale paired with the accent (`gray`, `mauve`, `slate`, `sage`, `olive` or `sand`), with white light pages. Raw Radix steps stay inside the theme engine.
- `MuiAccent` selects one of 18 Radix Themes presets (default `gray`, also for unknown names). Bright scales (`sky`, `mint`, `lime`, `yellow`, `amber`) are left out because step 9 is under 2:1 on white, and `brown`, `gold` and `bronze` because they barely differ from each other and from gray. Accent and status solid fills use official step 9 and the preset contrast foreground; `gray` uses Radix highContrast at every contrast level (step 12 fill, step 1 foreground). Soft accent fills use a3/a4/a5 for every preset; `chipSelected` maps to soft accents for colored presets and solid accent under `gray`; `switchThumb` is white except on dark `gray` or dark high-contrast tracks. `lib/src/themes/color/radix_scales.dart` holds the hardcoded Radix Themes 3.3.0 12-step tables (treat as read-only).
- Resolve `MuiColors.blocks` for the mobile editor only: opaque neutral `canvas` and `fill`, with accent steps 4 (light) or 6 (dark) and step 12 for selection. Gray and high contrast select with the solid accent. `group` backs nested chips, `soft`/`onSoft` tint the record icon, and `border` shows only in high contrast.

## Components

- Non-pill rounded surfaces and clips (>4px) use G2 superellipses via `MuiShape` (`RoundedSuperellipseBorder` / `ShapeDecoration`), `MClip` (`ClipRSuperellipse`), and `@internal MSliverClipRSuperellipse` (never `Container(clipBehavior:)` with `ShapeDecoration`, and never `PhysicalModel`). Container shells publish their effective `BorderRadius` via `MuiRadiusScope` so descendants can compute concentric inner corners with `MuiRadius.of(context)` + `MuiRadius.inside`.
- In pointer density, `MDockedPane` uses `background`. Keep `MDivider` for structural lines. Flat setting groups use the lighter `MListDivider` only between rows, inset 8 px. Set `dividerIndent: MListTile.leadingTextInsetOf(context)` for rows with standard leading icons.
- Pointer setting headers use emphasized `titleMedium`, 8 px sides and 6 px below. Set `first: true` on the first titled sliver group or its box group’s `MListHeader` so the page owns the top gap. Subsequent headers supply 32 px. Use `trailing` for a title-row action. Group tiles use `bodyMedium` and muted `bodySmall`, 8 px horizontal and 12 px vertical padding, and minimum heights of 56 or 64 px with a subtitle (8 px less inside `MListSubgroup`).
- Pointer `MSelectMark` defaults to 18 px. Pointer `MEmptyState` uses a 32 px icon and emphasized `titleMedium`.
- `MField` includes IME composition protection. Wrap other text inputs that need it in `MComposingScope` and supply their live composition state.
- Use `MInkWell` for hover, keyboard activation and the keyboard focus ring. Tappable controls expose button semantics by default. Set `semanticButton: false` when a parent supplies the role or the control has another role.
- Multi-group live-applying menus use `MMenuHeader` and `MMenu.showBuilder` with `closeOnSelect: false` and explicit `selected`. Selected rows and open submenus use `fill`. Hover and keyboard focus use `fillHover`, or `danger.subtle` for destructive actions.
- Internal controls trigger tactile feedback through `MHaptics`, never `HapticFeedback`.

## Adaptive axes

Each axis decides one kind of thing; a branch reads only its own axis.

- **Density mode** (`theme.density.mode`, `MuiDensityMode`) is the component style, fixed by the app: mobile touch, desktop pointer. It decides sizes and forms (sheet as bottom sheet or centered dialog / popover, alert layout, time input, selection toolbar, long-press drag, hover actions, pull to refresh). It never follows the live device.
- **Live input** (`MInputScope`, `MPointerKind`) only decides feedback: focus ring, hover, shortcut hints, the snackbar close button, the first menu highlight. It never changes layout or form.
- **Window class** (`MWindowClass`) decides page layout inside one app: columns, widths.
- **Platform**: OS conventions (⌘ / Ctrl, macOS control-click, app bar route naming) read `context.theme.platform`; engine facts (IME composition, iOS glass, accessibility focus actions, the magnifier) read `defaultTargetPlatform`, as Flutter does.
- Every component accepts every input in either style: touch, mouse, trackpad and keyboard. Whatever only hover reveals must also be reachable another way (`MListTile.hoverActions` must repeat in `contextMenu`).
