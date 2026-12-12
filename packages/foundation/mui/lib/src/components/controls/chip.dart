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
    final pointer = density.mode == MuiDensityMode.pointer;
    final height = pointer
        ? density.controlSm + (size == MChipSize.small ? 0 : 4)
        : size.height;
    final enabled = onTap != null || onRemove != null;
    final ghost = variant == .ghost && !selected;
    final recipe = selected
        ? (
            fill: colors.chipSelected,
            hover: colors.chipSelectedHover,
            pressed: colors.chipSelectedPressed,
            foreground: colors.onChipSelected,
          )
        : (
            fill: colors.fill,
            hover: colors.fillHover,
            pressed: colors.fillPressed,
            foreground: colors.textMuted,
          );
    final foreground = enabled
        ? recipe.foreground
        : context.theme.disabledForeground;
    final fill = !enabled
        ? context.theme.disabledFill
        : ghost
        ? MColors.transparent
        : recipe.fill;
    const shape = StadiumBorder();
    final removeLabel = onRemove == null
        ? null
        : removeTooltip ?? context.muiL10n.remove;
    final chip = IconTheme.merge(
      data: IconThemeData(color: foreground),
      child: DefaultTextStyle(
        style: context.theme.typography.labelLarge
            .withColor(foreground)
            .copyWith(fontSize: pointer ? 12 : null),
        child: Semantics(
          container: true,
          button: onTap != null || onRemove == null ? true : null,
          enabled: onTap != null || onRemove == null ? onTap != null : null,
          selected: selected,
          label: semanticLabel ?? label,
          child: MInkWell(
            semanticButton: false,
            shape: shape,
            enabled: onTap != null,
            backgroundColor: fill,
            hoverColor: ghost ? recipe.fill : recipe.hover,
            pressedColor: ghost ? recipe.hover : recipe.pressed,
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
                        ? height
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
    );
    if (removeLabel == null) return chip;
    void handleRemove() {
      MHaptics.light(context);
      onRemove!();
    }

    final removeSize = height - (pointer ? 6 : 8);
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
          width: pointer ? height : density.hitTarget,
          child: Semantics(
            container: true,
            button: true,
            label: removeLabel,
            child: MTooltip(
              message: removeLabel,
              excludeFromSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: handleRemove,
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(
                      end: (height - removeSize) / 2,
                    ),
                    child: SizedBox.square(
                      dimension: removeSize,
                      child: MInkWell(
                        semanticButton: false,
                        shape: const CircleBorder(),
                        onTap: handleRemove,
                        child: Icon(
                          LucideIcons.x,
                          size: pointer ? 12 : 16,
                          color: foreground,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
