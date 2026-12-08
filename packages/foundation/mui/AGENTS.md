# mui: component library internals

Rules for working inside `packages/foundation/mui`. What business UI uses is in the root [AGENTS.md](../../../AGENTS.md).

## Theme

- Mount `MuiApp` or `MuiApp.router` (which also mount `MInputScope` and `MWindowClassScope`). `buildMuiTheme()` creates `MuiThemeData` with `MuiColors` and typography. Use `MuiTheme` for a local override and `AnimatedMuiTheme` for an animated change.
- Surfaces, text and borders use Radix `gray`, with white light pages. Raw Radix steps stay inside the theme engine.
- The accent scale is generated in OKLCH: the seed sits at step 9, adjusted for at least 3:1 against the page and 4.5:1 for its foreground. Solids prefer white labels: a step 9 (accent or status) that misses 4.5:1 with white darkens by up to 0.12 OKLCH lightness to reach it, and only seeds that need more (amber, other light colors) keep their color with a dark label. Seeds with chroma below 0.03 use a neutral accent (light mode black, dark mode white).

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
