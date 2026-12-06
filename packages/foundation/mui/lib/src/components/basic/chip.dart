import 'package:mui/mui.dart';

enum MChipSize {
  small(32),
  medium(36),
  large(48);

  const MChipSize(this.height);
  final double height;
}

enum MChipVariant { tonal, ghost }

class MChip extends StatelessWidget {
  const MChip({
    super.key,
    required this.label,
    this.maxLines = 1,
    this.leading,
    this.trailing,
    this.selected = false,
    this.onTap,
    this.onRemove,
    this.removeTooltip,
    this.size = .small,
    this.variant = .tonal,
    this.semanticLabel,
  });

  final String label;
  final int maxLines;
  final Widget? leading;
  final Widget? trailing;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;
  final String? removeTooltip;
  final MChipSize size;
  final MChipVariant variant;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final density = context.theme.density;
    final pointer = density.mode == MuiInputMode.pointer;
    final height = pointer
        ? density.controlSm + (size == MChipSize.small ? 0 : 4)
        : size.height;
    final (fill, foreground) = switch ((onTap, variant, selected)) {
      (null, _, _) => (
        colors.onSurface.withValues(
          alpha: context.theme.states.disabledContainerOpacity,
        ),
        colors.onSurface.withValues(
          alpha: context.theme.states.disabledOpacity,
        ),
      ),
      (_, .ghost, _) => (MColors.transparent, colors.onSurfaceVariant),
      (_, .tonal, true) => (
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
      (_, .tonal, false) => (
        colors.surfaceContainerHighest,
        colors.onSurfaceVariant,
      ),
    };
    const shape = StadiumBorder();
    final removeLabel = onRemove == null
        ? null
        : removeTooltip ?? context.muiL10n.remove;
    final removeWidth = pointer ? 30.0 : density.hitTarget;
    final chip = DecoratedBox(
      decoration: ShapeDecoration(color: fill, shape: shape),
      child: IconTheme.merge(
        data: IconThemeData(color: foreground),
        child: DefaultTextStyle(
          style: context.theme.typography.labelLarge
              .withColor(foreground)
              .copyWith(fontSize: pointer ? 12 : null),
          child: Row(
            mainAxisSize: .min,
            children: [
              Flexible(
                child: Semantics(
                  container: true,
                  button: true,
                  enabled: onTap != null,
                  selected: variant == .tonal ? selected : null,
                  label: semanticLabel ?? label,
                  child: MInkWell(
                    semanticButton: false,
                    shape: shape,
                    enabled: onTap != null,
                    onTap: onTap,
                    child: ExcludeSemantics(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: height),
                        child: Padding(
                          padding: EdgeInsetsDirectional.only(
                            start: pointer
                                ? 8
                                : leading == null
                                ? 12
                                : 10,
                            end: onRemove != null
                                ? 0
                                : pointer
                                ? 8
                                : trailing == null
                                ? 12
                                : 10,
                          ),
                          child: Row(
                            mainAxisSize: .min,
                            spacing: 6,
                            children: [
                              ?leading,
                              Flexible(
                                child: Text(
                                  label,
                                  maxLines: maxLines,
                                  overflow: .ellipsis,
                                ),
                              ),
                              ?trailing,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (removeLabel != null) SizedBox(width: removeWidth),
            ],
          ),
        ),
      ),
    );
    if (removeLabel == null) return chip;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(
            vertical: pointer ? 0 : (density.hitTarget - height) / 2,
          ),
          child: chip,
        ),
        PositionedDirectional(
          end: 0,
          top: 0,
          bottom: 0,
          width: removeWidth,
          child: Semantics(
            container: true,
            button: true,
            label: removeLabel,
            child: MTooltip(
              message: removeLabel,
              excludeFromSemantics: true,
              child: MInkWell(
                semanticButton: false,
                shape: pointer ? shape : null,
                onTap: onRemove,
                child: Icon(LucideIcons.x, size: 16, color: foreground),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
