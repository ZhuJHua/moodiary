# mui: component library internals

For using mui in the app, see the `moodiary-ui` skill (`.agents/skills/moodiary-ui/SKILL.md`). mui depends on no `moodiary_*` package and ships its own slang strings.

## Theme

- Raw Radix steps stay inside the theme engine. `radix_scales.dart` holds the official Radix 3.3.0 tables and is read-only.
- `MuiAccent` offers 18 presets and defaults to `gray`, also for unknown stored names. `sky`, `mint`, `lime`, `yellow` and `amber` are left out because step 9 is under 2:1 on white; `brown`, `gold` and `bronze` because they barely differ from gray.
- Solid accent and status fills use step 9 with the preset's contrast color. `gray` always uses step 12 with step 1 text.

## Components

- Never use `Container(clipBehavior:)` with `ShapeDecoration`, or `PhysicalModel`; use `MClip` or `MSliverClipRSuperellipse`. Container shells publish their radius through `MuiRadiusScope`.
- The component that owns an interactive background supplies its rest, hover and pressed fills. Use overlays only on media and custom colors.
- Use `MInkWell` for hover, keyboard activation and the focus ring. Set `semanticButton: false` when a parent supplies the role.
- Wrap text inputs other than `MField` in `MComposingScope` so IME composition is protected.
- Menus that apply changes live use `MMenu.showBuilder` with `closeOnSelect: false`.
- Set `first: true` on a page's first titled group so the page owns the top gap. Align dividers under leading icons with `MListTile.leadingTextInsetOf(context)`.

## Adaptive axes

Each axis decides one kind of thing; a branch reads only its own axis.

- **Density mode** (`theme.density.mode`, `MuiDensityMode`) is the component style, fixed by the app: mobile touch, desktop pointer. It decides sizes and forms (sheet as bottom sheet or centered dialog / popover, alert layout, time input, selection toolbar, long-press drag, hover actions, pull to refresh). It never follows the live device.
- **Live input** (`MInputScope`, `MPointerKind`) only decides feedback: focus ring, hover, shortcut hints, the snackbar close button, the first menu highlight. It never changes layout or form.
- **Window class** (`MWindowClass`) decides page layout inside one app: columns, widths.
- **Platform**: OS conventions (⌘ / Ctrl, macOS control-click, app bar route naming) read `context.theme.platform`; engine facts (IME composition, iOS glass, accessibility focus actions, the magnifier) read `defaultTargetPlatform`, as Flutter does.
- Every component accepts every input in either style: touch, mouse, trackpad and keyboard. Whatever only hover reveals must also be reachable another way (`MListTile.hoverActions` must repeat in `contextMenu`).
