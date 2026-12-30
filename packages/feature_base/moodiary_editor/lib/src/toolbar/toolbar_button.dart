import 'package:mui/mui.dart';

class ToolbarIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool selected;
  final BorderRadius? borderRadius;

  const ToolbarIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.selected = false,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final radius = borderRadius ?? .circular(MuiRadius.forHeight(36));
    final (background, foreground) = switch (selected) {
      _ when onTap == null => (
        null,
        colors.text.withValues(alpha: context.theme.states.disabledOpacity),
      ),
      true => (
        MSegment.selectedColor(context),
        MSegment.selectedForeground(context),
      ),
      false => (null, colors.text),
    };
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      onTap: onTap,
      label: tooltip,
      excludeSemantics: true,
      child: MTooltip(
        message: tooltip,
        excludeFromSemantics: true,
        child: MInkWell(
          semanticButton: false,
          onTap: onTap,
          enabled: onTap != null,
          borderRadius: radius,
          child: Container(
            width: 36,
            height: 36,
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
  final BorderRadius? borderRadius;

  const ToolbarLabelButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final foreground = colors.text;
    final radius = borderRadius ?? .circular(MuiRadius.forHeight(36));
    return MInkWell(
      onTap: onTap,
      borderRadius: radius,
      child: Container(
        height: 36,
        padding: const .only(left: 10, right: 12),
        decoration: MuiShape.decoration(borderRadius: radius),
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
