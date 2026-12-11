import 'package:flutter/foundation.dart' show internal;
import 'package:mui/mui.dart';

import 'package:mui/src/components/primitives/option_highlight.dart';

const double _kMenuRowVerticalPadding = 2;

@internal
class MenuPanel extends StatelessWidget {
  const MenuPanel({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final pointer = context.theme.density.mode == MuiDensityMode.pointer;
    final double inset = pointer ? 4 : 6;
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 168, maxWidth: 320),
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
              children: children,
            ),
          ),
        ),
      ),
    );
    return pointer
        ? MSurface.floating(child: content)
        : MSurface.outlined(
            level: .raised,
            elevation: 8,
            borderWidth: context.theme.borders.hairline,
            shadowColor: context.theme.colors.shadow.withValues(alpha: 0.24),
            child: content,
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
    final scheme = context.theme.colors;
    final pointer = context.theme.density.mode == MuiDensityMode.pointer;
    final double inset = pointer ? 4 : 6;
    final enabled = entry.enabled && onTap != null;
    final outerRadius =
        MuiRadius.of(context) ?? context.theme.containerBorderRadius(.group);
    final radius = MuiRadius.inside(outerRadius, inset);
    final active = OptionHighlight.of(context)!;
    final solid = entry.isDestructive ? scheme.danger.solid : scheme.accent;
    final background = active
        ? solid
        : submenuOpen
        ? scheme.fill
        : MColors.transparent;
    final Color fg;
    if (!enabled) {
      fg = context.theme.disabledForeground;
    } else if (active) {
      fg = entry.isDestructive ? scheme.danger.onSolid : scheme.onAccent;
    } else if (entry.isDestructive) {
      fg = scheme.danger.text;
    } else {
      fg = scheme.text;
    }

    return Padding(
      padding: const .symmetric(vertical: _kMenuRowVerticalPadding),
      child: Semantics(
        role: .menuItem,
        button: true,
        enabled: enabled,
        child: MInkWell(
          backgroundColor: background,
          hoverColor: background,
          pressedColor: active ? solid : scheme.fillHover,
          semanticButton: false,
          enabled: enabled,
          autofocus: autofocus,
          focusNode: focusNode,
          focusIndicator: active ? .inset : .none,
          borderRadius: radius,
          onTap: enabled ? onTap : null,
          child: Container(
            constraints: BoxConstraints(
              minHeight: context.theme.density.menuItemMin,
            ),
            padding: .fromLTRB(
              showLeadingSlot ? 12 : 14,
              pointer ? 4 : 10,
              12,
              pointer ? 4 : 10,
            ),
            child: Row(
              children: [
                if (showLeadingSlot) ...[
                  SizedBox(
                    width: 20,
                    child: entry.icon != null
                        ? Icon(entry.icon, size: 19, color: fg)
                        : null,
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Text(
                    entry.label,
                    maxLines: 1,
                    overflow: .ellipsis,
                    style: context.theme.typography.bodyMedium.emphasized
                        .withColor(fg),
                  ),
                ),
                if (entry.shortcut case final shortcut? when showShortcut) ...[
                  const SizedBox(width: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 96),
                    child: Text(
                      MKeys.label(shortcut, platform: context.theme.platform),
                      maxLines: 1,
                      overflow: .ellipsis,
                      style: context.theme.typography.bodySmall.withColor(
                        enabled && !active && !submenuOpen
                            ? scheme.textMuted
                            : fg,
                      ),
                    ),
                  ),
                ],
                if (showSubmenu)
                  Icon(LucideIcons.chevronRight, size: 16, color: fg),
                if (showTrailingSlot) ...[
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 18,
                    child: selected
                        ? Icon(
                            LucideIcons.check,
                            size: 18,
                            color: enabled && !active ? scheme.accentText : fg,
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
