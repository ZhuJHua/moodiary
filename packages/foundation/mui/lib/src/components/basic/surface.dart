import 'package:mui/mui.dart';

enum MSurfaceLevel { lowest, low, container, high, highest }

class MSurface extends StatelessWidget {
  const MSurface({
    super.key,
    required this.child,
    this.level = .low,
    this.color,
    this.radius,
    this.margin = EdgeInsets.zero,
    this.padding = EdgeInsets.zero,
    this.clipBehavior = Clip.antiAlias,
    this.onTap,
    this.onLongPress,
  }) : _outlined = false,
       _floating = false;

  const MSurface.outlined({
    super.key,
    required this.child,
    this.level = .low,
    this.color,
    this.radius,
    this.margin = EdgeInsets.zero,
    this.padding = EdgeInsets.zero,
    this.clipBehavior = Clip.antiAlias,
    this.onTap,
    this.onLongPress,
  }) : _outlined = true,
       _floating = false;

  const MSurface.floating({
    super.key,
    required this.child,
    this.level = .low,
    this.color,
    this.radius,
    this.margin = EdgeInsets.zero,
    this.padding = EdgeInsets.zero,
    this.clipBehavior = Clip.antiAlias,
    this.onTap,
    this.onLongPress,
  }) : _outlined = false,
       _floating = true;

  final Widget child;
  final MSurfaceLevel level;
  final Color? color;
  final double? radius;
  final EdgeInsetsGeometry margin, padding;
  final Clip clipBehavior;
  final VoidCallback? onTap, onLongPress;
  final bool _outlined, _floating;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final corners = BorderRadius.circular(
      radius ?? theme.containerRadius(.group),
    );
    final shape = RoundedRectangleBorder(
      borderRadius: corners,
      side: _outlined
          ? BorderSide(
              color: colors.outlineVariant,
              width: 1 / MediaQuery.devicePixelRatioOf(context),
            )
          : BorderSide.none,
    );
    Widget body = Padding(padding: padding, child: child);
    if (onTap != null || onLongPress != null) {
      body = MInkWell(
        borderRadius: corners,
        onTap: onTap,
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: theme.density.hitTarget,
            minHeight: theme.density.hitTarget,
          ),
          child: body,
        ),
      );
    }
    body = Material(
      type: MaterialType.card,
      shape: shape,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      clipBehavior: clipBehavior,
      color:
          color ??
          switch (level) {
            .lowest => colors.surfaceContainerLowest,
            .low => colors.surfaceContainerLow,
            .container => colors.surfaceContainer,
            .high => colors.surfaceContainerHigh,
            .highest => colors.surfaceContainerHighest,
          },
      child: body,
    );
    if (_floating) {
      body = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: corners,
          boxShadow: theme.elevations.high,
        ),
        child: body,
      );
    }
    return Padding(padding: margin, child: body);
  }
}
