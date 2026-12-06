# mui: component library internals

Rules for working inside `packages/foundation/mui`. What business UI uses is in the root [AGENTS.md](../../../AGENTS.md).

## Theme

- Mount `MuiApp` or `MuiApp.router`. `buildMuiTheme()` creates `MuiThemeData` with `MuiColors` and typography. Use `MuiTheme` for a local override and `AnimatedMuiTheme` for an animated change.
- Surfaces, text and borders use Radix `gray`, with white light pages. Raw Radix steps stay inside the theme engine.
- The accent scale is generated in OKLCH: the seed sits at step 9, adjusted for at least 3:1 against the page and 4.5:1 for its foreground. Solids prefer white labels: a step 9 (accent or status) that misses 4.5:1 with white darkens by up to 0.12 OKLCH lightness to reach it, and only seeds that need more (amber, other light colors) keep their color with a dark label. Seeds with chroma below 0.03 use a neutral accent (light mode black, dark mode white).

## Components

- `MField` includes IME composition protection. Wrap other text inputs that need it in `MComposingScope` and supply their live composition state.
- Size desktop controls with pointer density and touch controls with touch density.
- Use `MInkWell` for hover, keyboard activation and the keyboard focus ring. Tappable controls expose button semantics by default. Set `semanticButton: false` when a parent supplies the role or the control has another role.

## Demo

`example/` is the component demo. Its platform folders are not in git; recreate them with the command in its `.gitignore`.
