import 'package:mui/mui.dart';

import 'panel_parts.dart';

enum ToolbarButtonTone { plain, active, on }

class ToolbarIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final ToolbarButtonTone tone;
  final double width;
  final double height;
  final BorderRadius? borderRadius;

  const ToolbarIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.tone = .plain,
    this.width = 36,
    this.height = 36,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final radius = borderRadius ?? .circular(MuiRadius.forHeight(height));
    final (background, foreground) = switch (tone) {
      _ when onTap == null => (
        null,
        colors.text.withValues(alpha: context.theme.states.disabledOpacity),
      ),
      .on || .active => (
        panelSelectedColor(context),
        panelSelectedForeground(context),
      ),
      .plain => (null, colors.text),
    };
    return MTooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        selected: tone != .plain,
        enabled: onTap != null,
        onTap: onTap,
        label: tooltip,
        excludeSemantics: true,
        child: MInkWell(
          semanticButton: false,
          onTap: onTap,
          enabled: onTap != null,
          borderRadius: radius,
          child: Container(
            width: width,
            height: height,
            alignment: .center,
            decoration: MuiShape.decoration(
              color: background,
              borderRadius: radius,
            ),
            child: Icon(icon, size: 20, color: foreground),
          ),
        ),
      ),
    );
  }
}

class ToolbarLabelButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool pressed;
  final BorderRadius? borderRadius;

  const ToolbarLabelButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.pressed = false,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final foreground = pressed ? panelSelectedForeground(context) : colors.text;
    final radius = borderRadius ?? .circular(MuiRadius.forHeight(36));
    return MInkWell(
      onTap: onTap,
      borderRadius: radius,
      child: Container(
        height: 36,
        padding: const .only(left: 10, right: 12),
        decoration: MuiShape.decoration(
          color: pressed ? panelSelectedColor(context) : null,
          borderRadius: radius,
        ),
        child: Row(
          mainAxisSize: .min,
          spacing: 6,
          children: [
            Icon(icon, size: 16, color: foreground),
            Text(
              label,
              style: context.theme.typography.labelLarge.withColor(foreground),
            ),
          ],
        ),
      ),
    );
  }
}

class ToolbarNameChip extends StatelessWidget {
  final IconData icon;
  final String? name;
  final String placeholder;
  final String tooltip;
  final VoidCallback onTap;

  const ToolbarNameChip({
    super.key,
    required this.icon,
    required this.name,
    required this.placeholder,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final typography = context.theme.typography;
    final label = name?.trim() ?? '';
    final named = label.isNotEmpty;
    final foreground = named
        ? panelSelectedForeground(context)
        : colors.textMuted;
    final radius = BorderRadius.circular(MuiRadius.forHeight(36));
    return MTooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: named ? label : placeholder,
        hint: tooltip,
        onTap: onTap,
        excludeSemantics: true,
        child: MInkWell(
          semanticButton: false,
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            height: 36,
            constraints: const BoxConstraints(maxWidth: 160),
            padding: const .symmetric(horizontal: 12),
            decoration: MuiShape.decoration(
              color: panelSelectedColor(context),
              borderRadius: radius,
            ),
            child: Row(
              mainAxisSize: .min,
              spacing: 8,
              children: [
                Icon(icon, size: 16, color: foreground),
                Flexible(
                  child: Text(
                    named ? label : placeholder,
                    maxLines: 1,
                    overflow: .ellipsis,
                    style: typography.labelLarge.withColor(foreground),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ToolbarDivider extends StatelessWidget {
  final double margin;

  const ToolbarDivider({super.key, this.margin = 4});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 20,
      child: MDivider.vertical(space: margin * 2 + 1),
    );
  }
}

class ToolbarContextGroup extends StatelessWidget {
  final List<Widget> children;

  const ToolbarContextGroup({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    const pad = 2.0;
    final radius = BorderRadius.circular(MuiRadius.forHeight(36) + pad);
    return DecoratedBox(
      decoration: MuiShape.decoration(
        color: context.theme.colors.fill,
        borderRadius: radius,
      ),
      child: MClip(
        borderRadius: radius,
        child: MuiRadiusScope(
          radius: radius,
          child: Padding(
            padding: const .all(pad),
            child: Row(mainAxisSize: .min, spacing: 2, children: children),
          ),
        ),
      ),
    );
  }
}
