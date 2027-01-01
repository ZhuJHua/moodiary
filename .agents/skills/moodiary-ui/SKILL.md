---
name: moodiary-ui
description: Build or change Moodiary UI with the mui component library. Use for any screen, widget, color, radius, menu, sheet or layout work in mobile, desktop or a feature package.
---

# Moodiary UI

Import `package:mui/mui.dart`, never Material or Cupertino. Read fonts, colors, density, radii and motion from `context.theme`. Mobile uses touch density and desktop pointer density; every component still accepts touch, mouse and keyboard. Use `MuiTestApp` from `package:mui/testing.dart` in widget tests.

## Choosing a component

- `MPage` and `MPageRoute` for pages, `MSheet` for forms and multi-field flows, `MAlert` for confirmations (at most two actions), `MPopover` for anchored panels.
- `MSelect` or `MListTile.select` for a single choice; `MMenu` for anchored actions.
- Value menus are text only, with a trailing check mark. Action menus use icons for every item in a group or for none.
- `toast` for passive feedback, `MSnackbar` when there is something to act on or undo.
- `MField` for text input and search. The LAN PIN field is the one exception.
- `MHaptics`, never `HapticFeedback`.
- Each setting row has one action. Options that depend on another row go under it in `MListSubgroup` and disappear while that row is off.
- Only assistant messages have selectable text, with one `MSelectionArea` each.

## Shape

Rounded surfaces and controls above 4 px use continuous corners through `MuiShape` and `MClip`; circles, pills and smaller radii stay circular. Take radii from `theme.containerRadius(...)` and `MuiRadius.forHeight(...)`. Inside a container, use `MuiRadius.inside(MuiRadius.of(context), inset)` to stay concentric.

## Color

Use semantic tokens from `MuiColors`, never raw Radix steps.

| Use | Token |
|---|---|
| Page, low surface, faint tint, floating surface | `background`, `fillSubtle`, `fillTint`, `raised` |
| Gray control at rest, hover, press | `fill`, `fillHover`, `fillPressed` |
| Neutral ghost control on hover, press | `fill`, `fillHover` |
| Neutral selection such as navigation | `selected`, `onSelected` |
| Separator, outline | `divider`, `border` |
| Secondary text and icons | `textMuted` |
| Disabled content | `text` at `states.disabledOpacity` |
| Primary action | `accent`, `onAccent` |
| Secondary accent fill, search match | `accentSoft`, `onAccentSoft` |
| Selected chip or tag | `chipSelected`, `onChipSelected` |
| Links, emphasized text, check marks | `accentText` |
| Danger, success, warning, info | `colors.status(...)` |
| Heatmap, graph edges | `chartLow` / `chartHigh`, `chartIncoming` / `chartOutgoing` |

Accent marks primary actions, progress, and selected or on states. Tool icons, desktop navigation, inputs and unselected controls stay gray. The mobile tab bar keeps a neutral pill and tints only its active tab and primary action.

## Desktop surfaces

Use one grouping device per group, never a card plus dividers or a header plus an underline.

- `fillSubtle` only for the main sidebar or rail and the settings rail; other panes use `background`.
- `MDivider` separates panes, pinned footers and menu groups. The lighter `MListDivider` goes only between rows of setting, property and action lists, not above the first row or below the last.
- Lists that drive the content pane have no row dividers: hover `fill`, current row `selected`, multi-selected rows `fillHover` with an `MSelectMark`.
- Sections are an `MListHeader` plus spacing, never a box.
- Only a grid cell that is itself an object (thumbnail, font sample, calendar day) is a card: `fillSubtle`, no border or shadow.
- `fillSubtle` blocks hold embedded content such as code, audio, logs or an object summary. Status that blocks the page uses `MCallout`.
- Only floating layers, drag feedback and the `MSegmentedControl` thumb have shadows.
- Empty states and dialog headers use a bare icon without a tile. Unselected chips are `fill` pills.
