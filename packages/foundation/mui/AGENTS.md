# mui: component library internals

Rules for working inside `packages/foundation/mui`. What business UI uses is in the root [AGENTS.md](../../../AGENTS.md).

## Theme

- Mount `MuiApp` or `MuiApp.router` (which also mount `MInputScope` and `MWindowClassScope`). `buildMuiTheme()` creates `MuiThemeData` with `MuiColors` and typography. Use `MuiTheme` for a local override and `AnimatedMuiTheme` for an animated change.
- Surfaces, text and borders use the Radix gray scale paired with the accent (`gray`, `mauve`, `slate`, `sage`, `olive` or `sand`), with white light pages. Raw Radix steps stay inside the theme engine.
- `MuiAccent` selects a Radix Themes preset and defaults to `gray`. Accent and status solid fills use official step 9 and the preset contrast foreground. Solid primary actions use `accent`/`onAccent`/`accentHover`. The `gray` preset uses Radix highContrast at every contrast level, with step 12 for the fill and step 1 for the foreground. Soft accent fills use a3/a4/a5 for every preset; selected chips and tags use `chipSelected`/`chipSelectedHover`/`chipSelectedPressed` with `onChipSelected` (solid under `gray`), and the switch's on-state thumb uses `switchThumb`. Regenerate `lib/src/themes/color/radix_scales.dart` from the official Radix 12-step tables with `tool/gen_radix_colors.dart` and treat the generated file as read-only.

## Components

- `MField` includes IME composition protection. Wrap other text inputs that need it in `MComposingScope` and supply their live composition state.
- Use `MInkWell` for hover, keyboard activation and the keyboard focus ring. Tappable controls expose button semantics by default. Set `semanticButton: false` when a parent supplies the role or the control has another role.

## Adaptive axes

Each axis decides one kind of thing; a branch reads only its own axis.

- **Density mode** (`theme.density.mode`, `MuiDensityMode`) is the component style, fixed by the app: mobile touch, desktop pointer. It decides sizes and forms (sheet as bottom sheet or centered dialog / popover, alert layout, time input, selection toolbar, long-press drag, hover actions, pull to refresh). It never follows the live device.
- **Live input** (`MInputScope`, `MPointerKind`) only decides feedback: focus ring, hover, shortcut hints, the snackbar close button, the first menu highlight. It never changes layout or form.
- **Window class** (`MWindowClass`) decides page layout inside one app: columns, widths.
- **Platform**: OS conventions (⌘ / Ctrl, macOS control-click, app bar route naming) read `context.theme.platform`; engine facts (IME composition, iOS glass, accessibility focus actions, the magnifier) read `defaultTargetPlatform`, as Flutter does.
- Every component accepts every input in either style: touch, mouse, trackpad and keyboard. Whatever only hover reveals must also be reachable another way (`MListTile.hoverActions` must repeat in `contextMenu`).

## Demo

`example/` is the component demo. Its platform folders are not in git; recreate them with the command in its `.gitignore`.
