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
