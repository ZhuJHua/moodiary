import 'package:mui/mui.dart';

class MCircleButtonItem {
  final Widget icon;
  final String tooltip;
  final VoidCallback? onPressed;

  const MCircleButtonItem({
    required this.icon,
    required this.tooltip,
    this.onPressed,
  });
}

class MCircleButtonGroup extends StatelessWidget {
  final List<MCircleButtonItem> items;
  final double size;

  final Axis axis;

  const MCircleButtonGroup({
    super.key,
    required this.items,
    this.size = 44,
    this.axis = Axis.vertical,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final scheme = theme.colors;
    const shape = StadiumBorder();
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: theme.colors.overlay,
        shape: shape,
        shadows: theme.elevations.high,
      ),
      child: ClipPath(
        clipper: const ShapeBorderClipper(shape: shape),
        child: Flex(
          direction: axis,
          mainAxisSize: .min,
          children: [
            for (final (i, item) in items.indexed) ...[
              if (i > 0)
                if (axis == Axis.horizontal)
                  SizedBox(
                    height: size - 20,
                    child: const MDivider.vertical(space: 1),
                  )
                else
                  SizedBox(width: size - 20, child: const MDivider(space: 1)),
              MTooltip(
                message: item.tooltip,
                excludeFromSemantics: true,
                child: Semantics(
                  button: true,
                  enabled: item.onPressed != null,
                  label: item.tooltip,
                  child: MInkWell(
                    enabled: item.onPressed != null,
                    semanticButton: false,
                    onTap: item.onPressed,
                    child: SizedBox.square(
                      dimension: size,
                      child: IconTheme.merge(
                        data: IconThemeData(
                          size: theme.density.mode == MuiDensityMode.pointer
                              ? theme.density.icon
                              : size * 0.45,
                          color: item.onPressed != null
                              ? scheme.text
                              : theme.disabledForeground,
                        ),
                        child: Center(child: item.icon),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
