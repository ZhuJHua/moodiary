import 'package:mui/mui.dart';

enum MTagTone { neutral, selected, danger, inverse }

class MTag extends StatelessWidget {
  const MTag({
    super.key,
    required this.label,
    this.icon,
    this.iconColor,
    this.tone = .neutral,
  });

  final String label;
  final IconData? icon;

  /// Overrides the tone's foreground for the icon only.
  final Color? iconColor;
  final MTagTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final (fill, foreground) = switch (tone) {
      .neutral => (colors.fill, colors.textMuted),
      .selected => (colors.chipSelected, colors.onChipSelected),
      .danger => (colors.danger.subtle, colors.danger.onSubtle),
      .inverse => (colors.inverse, colors.onInverse),
    };
    return DecoratedBox(
      decoration: ShapeDecoration(color: fill, shape: const StadiumBorder()),
      child: Padding(
        padding: const .symmetric(horizontal: 8, vertical: 2),
        child: Row(
          mainAxisSize: .min,
          spacing: theme.spacing.xs,
          children: [
            if (icon case final glyph?)
              Icon(glyph, size: 12, color: iconColor ?? foreground),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: .ellipsis,
                style: theme.typography.labelSmall.withColor(foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
