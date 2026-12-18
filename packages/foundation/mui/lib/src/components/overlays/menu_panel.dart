import 'package:flutter/foundation.dart' show internal;
import 'package:mui/mui.dart';

import 'package:mui/src/components/primitives/option_highlight.dart';

const double _kMenuRowVerticalPadding = 1.5;
const double _kPointerMenuRadius = 12;
const double _kTouchMenuRadius = 20;

@internal
class MenuPanel extends StatelessWidget {
  const MenuPanel({super.key, this.title, required this.children});
  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final pointer = theme.density.mode == MuiDensityMode.pointer;
    final double inset = pointer ? 4 : 6;
    final double radius = pointer ? _kPointerMenuRadius : _kTouchMenuRadius;
    final caption = title;
    final content = ConstrainedBox(
      constraints: BoxConstraints(minWidth: pointer ? 176 : 196, maxWidth: 340),
      child: IntrinsicWidth(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: inset,
            vertical: inset - _kMenuRowVerticalPadding,
          ),
          child: Semantics(
            role: children.any((child) => child is! MDivider) ? .menu : null,
            explicitChildNodes: true,
            child: Column(
              mainAxisSize: .min,
              crossAxisAlignment: .stretch,
              children: [
                if (caption != null && caption.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      12,
                      pointer ? 6 : 8,
                      12,
                      pointer ? 4 : 6,
                    ),
                    child: Text(
                      caption,
                      style: theme.typography.labelSmall.textMuted,
                    ),
                  ),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
    return MSurface.floating(radius: radius, child: content);
  }
}

@internal
class MenuPanelHeader extends StatelessWidget {
  const MenuPanelHeader({
    super.key,
    required this.label,
    this.hasLeadingSlot = false,
    this.afterDivider = false,
  });

  final String label;
  final bool hasLeadingSlot;
  final bool afterDivider;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final pointer = theme.density.mode == MuiDensityMode.pointer;
    return Semantics(
      header: true,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          hasLeadingSlot ? 12 : 14,
          afterDivider ? (pointer ? 3 : 4) : (pointer ? 6 : 8),
          12,
          pointer ? 3 : 4,
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: .ellipsis,
          style: theme.typography.labelSmall.textMuted,
        ),
      ),
    );
  }
}

@internal
class MenuPanelRow<T> extends StatelessWidget {
  final MMenuEntry<T> entry;
  final bool selected;
  final bool? highlighted;
  final bool showLeadingSlot;
  final bool showTrailingSlot;
  final bool autofocus;
  final FocusNode? focusNode;
  final bool showShortcut;
  final bool showSubmenu;
  final bool submenuOpen;
  final VoidCallback? onTap;

  const MenuPanelRow({
    super.key,
    required this.entry,
    this.selected = false,
    this.highlighted,
    this.showLeadingSlot = true,
    this.showTrailingSlot = false,
    this.autofocus = false,
    this.focusNode,
    this.showShortcut = false,
    this.showSubmenu = false,
    this.submenuOpen = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => OptionHighlight(
    enabled: entry.enabled && onTap != null,
    highlighted: highlighted,
    child: Builder(builder: _buildRow),
  );

  Widget _buildRow(BuildContext context) {
    final theme = context.theme;
    final scheme = theme.colors;
    final pointer = theme.density.mode == MuiDensityMode.pointer;
    final double inset = pointer ? 4 : 6;
    final enabled = entry.enabled && onTap != null;
    final outerRadius =
        MuiRadius.of(context) ??
        BorderRadius.circular(
          pointer ? _kPointerMenuRadius : _kTouchMenuRadius,
        );
    final radius = MuiRadius.inside(outerRadius, inset);
    final active = OptionHighlight.of(context)!;
    final emphasize = selected && !(pointer && entry.checkOnly);
    final Color background;
    if (active) {
      background = entry.isDestructive
          ? scheme.danger.subtle
          : scheme.fillHover;
    } else if (submenuOpen || emphasize) {
      background = scheme.fill;
    } else {
      background = MColors.transparent;
    }

    final Color fg;
    if (!enabled) {
      fg = theme.disabledForeground;
    } else if (entry.isDestructive) {
      fg = scheme.danger.text;
    } else {
      fg = scheme.text;
    }

    final Color iconFg;
    if (!enabled) {
      iconFg = theme.disabledForeground;
    } else if (entry.isDestructive) {
      iconFg = scheme.danger.text;
    } else if (selected || active) {
      iconFg = scheme.text;
    } else {
      iconFg = scheme.textMuted;
    }

    final hasSubtitle = entry.subtitle != null && entry.subtitle!.isNotEmpty;
    final baseLabelStyle = pointer
        ? theme.typography.bodyMedium
        : theme.typography.bodyLarge;
    final labelStyle = (emphasize ? baseLabelStyle.emphasized : baseLabelStyle)
        .withColor(fg);
    final subtitleStyle = theme.typography.bodySmall.withColor(
      enabled ? scheme.textMuted : theme.disabledForeground,
    );

    return Padding(
      padding: const .symmetric(vertical: _kMenuRowVerticalPadding),
      child: Semantics(
        role: .menuItem,
        button: true,
        selected: selected,
        enabled: enabled,
        child: MInkWell(
          backgroundColor: background,
          hoverColor: background,
          pressedColor: entry.isDestructive
              ? scheme.danger.subtlePressed
              : scheme.fillPressed,
          semanticButton: false,
          enabled: enabled,
          autofocus: autofocus,
          focusNode: focusNode,
          focusIndicator: active ? .inset : .none,
          borderRadius: radius,
          onTap: enabled ? onTap : null,
          child: Container(
            constraints: BoxConstraints(
              minHeight: hasSubtitle
                  ? theme.density.menuItemMin + (pointer ? 14 : 12)
                  : theme.density.menuItemMin,
            ),
            padding: .fromLTRB(
              showLeadingSlot ? 12 : 14,
              pointer ? (hasSubtitle ? 6 : 5) : 10,
              12,
              pointer ? (hasSubtitle ? 6 : 5) : 10,
            ),
            child: Row(
              children: [
                if (showLeadingSlot) ...[
                  SizedBox(
                    width: pointer ? 18 : 20,
                    child: entry.icon != null
                        ? Icon(
                            entry.icon,
                            size: pointer ? 16 : 19,
                            color: iconFg,
                          )
                        : null,
                  ),
                  SizedBox(width: pointer ? 10 : 12),
                ],
                Expanded(
                  child: Column(
                    mainAxisSize: .min,
                    crossAxisAlignment: .start,
                    children: [
                      Text(
                        entry.label,
                        maxLines: 1,
                        overflow: .ellipsis,
                        style: labelStyle,
                      ),
                      if (hasSubtitle) ...[
                        const SizedBox(height: 1),
                        Text(
                          entry.subtitle!,
                          maxLines: 2,
                          overflow: .ellipsis,
                          style: subtitleStyle,
                        ),
                      ],
                    ],
                  ),
                ),
                if (entry.trailingText case final text? when pointer) ...[
                  const SizedBox(width: 8),
                  Text(
                    text,
                    style: theme.typography.bodySmall.textMuted.tabular,
                  ),
                ],
                if (entry.shortcut case final shortcut? when showShortcut) ...[
                  const SizedBox(width: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 96),
                    child: Text(
                      MKeys.label(shortcut, platform: theme.platform),
                      maxLines: 1,
                      overflow: .ellipsis,
                      style: theme.typography.bodySmall.withColor(
                        enabled ? scheme.textMuted : theme.disabledForeground,
                      ),
                    ),
                  ),
                ],
                if (showSubmenu)
                  Icon(
                    Directionality.of(context) == TextDirection.rtl
                        ? LucideIcons.chevronLeft
                        : LucideIcons.chevronRight,
                    size: 16,
                    color: enabled
                        ? scheme.textMuted
                        : theme.disabledForeground,
                  ),
                if (showTrailingSlot) ...[
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 18,
                    child: selected
                        ? Icon(
                            LucideIcons.check,
                            size: pointer ? 16 : 18,
                            color: enabled
                                ? scheme.accentText
                                : theme.disabledForeground,
                          )
                        : null,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
