# mui: component library internals

Rules for working inside `packages/foundation/mui`. What business UI uses is in the root [AGENTS.md](../../../AGENTS.md).

## Theme

- Mount `MuiApp` or `MuiApp.router` (which also mount `MHapticsScope`, `MInputScope` and `MWindowClassScope`, configured via `hapticsEnabled` and `hapticsDriver`). `buildMuiTheme()` creates `MuiThemeData` with `MuiColors` and typography. Use `MuiTheme` for a local override and `AnimatedMuiTheme` for an animated change.
- Surfaces, text and borders use the Radix gray scale paired with the accent (`gray`, `mauve`, `slate`, `sage`, `olive` or `sand`), with white light pages. Raw Radix steps stay inside the theme engine.
- `MuiAccent` selects a Radix Themes preset (default `gray`). Accent and status solid fills use official step 9 and the preset contrast foreground; `gray` uses Radix highContrast at every contrast level (step 12 fill, step 1 foreground). Soft accent fills use a3/a4/a5 for every preset; `chipSelected` maps to soft accents for colored presets and solid accent under `gray`; `switchThumb` is white except on dark `gray` or dark high-contrast tracks. `lib/src/themes/color/radix_scales.dart` holds the hardcoded Radix Themes 3.3.0 12-step tables (treat as read-only).

## Components

Internal layout under `lib/src/`:
- `themes/` — Radix 12-step tables (`color/radix_scales.dart`), `MuiColors`, `MuiDensity`, `MuiTokens`, `MuiTypography`, `MuiTheme`.
- `foundation/` — four-axis adaptive runtime (`input_mode`, `window_class`, `composing_text`, `shortcuts`, `back_gesture`) and semantic haptics (`haptics`).
- `routes/` — `MPageRoute` and platform transitions.
- `components/primitives/` — low-level interaction and layout building blocks (`shape`, `ink_well`, `button_surface`, `surface`, `divider`, `text`, `option_highlight`).
- Non-pill rounded surfaces and clips (>4px) use G2 superellipses via `MuiShape` (`RoundedSuperellipseBorder` / `ShapeDecoration`), `MClip` (`ClipRSuperellipse`), and `@internal MSliverClipRSuperellipse` (never `Container(clipBehavior:)` with `ShapeDecoration`, and never `PhysicalModel`). Container shells publish their effective `BorderRadius` via `MuiRadiusScope` so descendants can compute concentric inner corners with `MuiRadius.of(context)` + `MuiRadius.inside`.
- `components/controls/` — buttons, inputs, chips, tags, badges, switches, sliders, segmented controls, selects (`MSelect`), swatches (`MSwatchRow`, `MSwatchGrid`), drop targets (`MDropZone`), PIN pad (`LockPinPad`), keyboard PIN input (`MPinField`).
- `components/overlays/` — `alert`, `sheet`, `dialog_presentation`, `action_bar`, `menu`, `popover`, `attached_popover`, `tooltip`, `pickers`, `time_wheel`.
- `components/feedback/` — `snackbar`, `toast`, `blocking_task`, `callout`, `spinner`, `progress_bar`, `skeleton`, `empty_state`, `pull_to_refresh`.
- `components/lists/` — `list_tile`, `reorderable_list`, sliver setting groups.
- `components/data/` — `heatmap`, `line_chart`, weather/file icons, `video/` playback controllers.
- `components/shell/`, `components/glass/`, `components/text/` — app/desktop shell (`MScaffold`, `MSidePanel`, `MDockedPane`, `MListDetail`, `MSplitter`, `240 px MSidebar` morphing to `52 px MNavRail`, `MAppBar`, `MWindowBar`, `MWindowBarStatusButton`), liquid glass chrome, and text selection handles/menus.

- In pointer density, `MDockedPane` uses `background`. Keep `MDivider` for structural lines. Flat setting groups use the lighter `MListDivider` only between rows, inset 8 px. Set `dividerIndent: MListTile.leadingTextInsetOf(context)` for rows with standard leading icons.
- Pointer setting headers use emphasized `titleMedium`, 8 px sides and 6 px below. Set `first: true` on the first titled sliver group or its box group’s `MListHeader` so the page owns the top gap. Subsequent headers supply 32 px. Use `trailing` for a title-row action. Group tiles use `bodyMedium` and muted `bodySmall`, 8 px horizontal and 12 px vertical padding, and minimum heights of 56 or 64 px with a subtitle.
- Pointer `MSelectMark` defaults to 18 px. Pointer `MEmptyState` uses a 32 px icon and emphasized `titleMedium`.
- `MField` includes IME composition protection. Wrap other text inputs that need it in `MComposingScope` and supply their live composition state.
- Use `MInkWell` for hover, keyboard activation and the keyboard focus ring. Tappable controls expose button semantics by default. Set `semanticButton: false` when a parent supplies the role or the control has another role.
- Keep `MSelectOption` icon-free (value menus are text-only; see root `AGENTS.md`). Multi-group live-applying menus use `MMenuHeader` and `MMenu.showBuilder` with `closeOnSelect: false` and explicit `selected`. Selected rows and open submenus use `fill`. Hover and keyboard focus use `fillHover`, or `danger.subtle` for destructive actions. Value menus keep normal text with an `accentText` check mark.
- Internal controls trigger tactile feedback through `MHaptics` (never `HapticFeedback` directly); `MHaptics` defaults to `mhaptics` with a Flutter `HapticFeedback` fallback, respects nested `MHapticsScope` overrides, and suppresses triggers on desktop/web or mouse input via `MInputScope`.

## Adaptive axes

Each axis decides one kind of thing; a branch reads only its own axis.

- **Density mode** (`theme.density.mode`, `MuiDensityMode`) is the component style, fixed by the app: mobile touch, desktop pointer. It decides sizes and forms (sheet as bottom sheet or centered dialog / popover, alert layout, time input, selection toolbar, long-press drag, hover actions, pull to refresh). It never follows the live device.
- **Live input** (`MInputScope`, `MPointerKind`) only decides feedback: focus ring, hover, shortcut hints, the snackbar close button, the first menu highlight. It never changes layout or form.
- **Window class** (`MWindowClass`) decides page layout inside one app: columns, widths.
- **Platform**: OS conventions (⌘ / Ctrl, macOS control-click, app bar route naming) read `context.theme.platform`; engine facts (IME composition, iOS glass, accessibility focus actions, the magnifier) read `defaultTargetPlatform`, as Flutter does.
- Every component accepts every input in either style: touch, mouse, trackpad and keyboard. Whatever only hover reveals must also be reachable another way (`MListTile.hoverActions` must repeat in `contextMenu`).
