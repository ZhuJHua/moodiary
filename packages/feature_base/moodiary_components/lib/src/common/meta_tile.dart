import 'dart:math' as math;

import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

class MetaTile<T> extends StatelessWidget {
  const MetaTile({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.entries,
    required this.onSelected,
    this.dragIndex,
    this.selected = false,
    this.onLongPress,
    this.trailing,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final List<MMenuEntry<T>> entries;
  final ValueChanged<T> onSelected;
  final int? dragIndex;
  final bool selected;
  final VoidCallback? onLongPress;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return MSurface(
      margin: const .symmetric(vertical: 4),
      child: MListTile(
        selected: selected,
        onTap: onTap,
        onLongPress: onLongPress,
        leading: leading,
        titleWidget: Text(
          title,
          maxLines: 1,
          overflow: .ellipsis,
          style: selected
              ? context.theme.typography.titleMedium.onAccentSoft
              : context.theme.typography.titleMedium.text,
        ),
        subtitleWidget: Text(
          subtitle,
          style: selected
              ? context.theme.typography.labelSmall.onAccentSoft
              : context.theme.typography.labelSmall.textMuted,
        ),
        trailing:
            trailing ??
            Row(
              mainAxisSize: .min,
              children: [
                MMenuButton<T>(
                  tooltip: context.l10n.common.more,
                  entries: entries,
                  onSelected: onSelected,
                  child: Padding(
                    padding: const .all(12),
                    child: Icon(
                      LucideIcons.ellipsisVertical,
                      color: colors.textMuted,
                    ),
                  ),
                ),
                if (dragIndex != null)
                  MReorderHandle(
                    index: dragIndex!,
                    child: Padding(
                      padding: const .only(left: 4),
                      child: Icon(
                        LucideIcons.gripHorizontal,
                        color: colors.textMuted,
                      ),
                    ),
                  ),
              ],
            ),
      ),
    );
  }
}

class MetaBadge extends StatelessWidget {
  const MetaBadge({
    super.key,
    required this.icon,
    required this.background,
    required this.foreground,
    this.size = 42,
    this.radius,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
  final double size;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final outer = MuiRadius.of(context);
    final controlRadius = MuiRadius.forHeight(size);
    final effectiveRadius =
        radius ??
        (outer == null
            ? controlRadius
            : math.min(
                controlRadius,
                MuiRadius.insideValue(
                  outer.topLeft.x,
                  context.theme.spacing.xs,
                ),
              ));
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: MuiShape.decoration(
          color: background,
          borderRadius: BorderRadius.circular(effectiveRadius),
        ),
        child: Icon(icon, size: size / 2, color: foreground),
      ),
    );
  }
}
