import 'package:mui/mui.dart';

enum MSurfaceLevel { low, raised }

class MSurface extends StatelessWidget {
  const MSurface({
    super.key,
    required this.child,
    this.level = .low,
    this.color,
    this.elevation = 0,
    this.shadowColor,
    this.radius,
    this.margin = EdgeInsets.zero,
    this.padding = EdgeInsets.zero,
    this.clipBehavior = Clip.antiAlias,
    this.onTap,
    this.onLongPress,
  }) : _outlined = false,
       borderWidth = null,
       _floating = false;

  const MSurface.outlined({
    super.key,
    required this.child,
    this.level = .low,
    this.color,
    this.elevation = 0,
    this.shadowColor,
    this.borderWidth,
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
    this.level = .raised,
    this.color,
    this.radius,
    this.margin = EdgeInsets.zero,
    this.padding = EdgeInsets.zero,
    this.clipBehavior = Clip.antiAlias,
    this.onTap,
    this.onLongPress,
  }) : elevation = 0,
       shadowColor = null,
       borderWidth = null,
       _outlined = false,
       _floating = true;

  final Widget child;
  final MSurfaceLevel level;
  final Color? color;
  final double elevation;
  final Color? shadowColor;
  final double? borderWidth;
  final double? radius;
  final EdgeInsetsGeometry margin, padding;
  final Clip clipBehavior;
  final VoidCallback? onTap, onLongPress;
  final bool _outlined, _floating;

  static Color? backgroundColorOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SurfaceColor>()?.color;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final corners = BorderRadius.circular(
      radius ?? theme.containerRadius(.group),
    );
    final fill =
        color ??
        switch (level) {
          .low => colors.fillSubtle,
          .raised => colors.raised,
        };
    final duration = context.motion(theme.motion.themeSwitch);
    Widget body = Padding(padding: padding, child: child);
    final interactive = onTap != null || onLongPress != null;
    if (interactive) {
      body = MInkWell(
        borderRadius: corners,
        onTap: onTap,
        onLongPress: onLongPress,
        backgroundColor: fill,
        hoverColor: fill == colors.fill
            ? colors.fillHover
            : Color.alphaBlend(colors.fill, fill),
        pressedColor: fill == colors.fill
            ? colors.fillPressed
            : Color.alphaBlend(colors.fillHover, fill),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: theme.density.hitTarget,
            minHeight: theme.density.hitTarget,
          ),
          child: body,
        ),
      );
    }
    return Padding(
      padding: margin,
      child: TweenAnimationBuilder<Decoration>(
        duration: duration,
        curve: Curves.fastOutSlowIn,
        tween: DecorationTween(
          end: BoxDecoration(
            borderRadius: corners,
            border: _outlined || _floating
                ? Border.all(
                    color: colors.divider,
                    width:
                        borderWidth ??
                        1 / MediaQuery.devicePixelRatioOf(context),
                  )
                : null,
          ),
        ),
        builder: (context, decoration, child) {
          final outline = decoration as BoxDecoration;
          final radius = outline.borderRadius! as BorderRadius;
          Widget content = child!;
          if (outline.border != null) {
            content = DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: outline,
              child: content,
            );
          }
          if (elevation != 0) {
            return PhysicalModel(
              color: interactive ? MColors.transparent : fill,
              shadowColor: shadowColor ?? colors.shadow,
              elevation: elevation,
              borderRadius: radius,
              clipBehavior: clipBehavior,
              child: Listener(behavior: HitTestBehavior.opaque, child: content),
            );
          }
          return DecoratedBox(
            decoration: BoxDecoration(
              color: interactive ? null : fill,
              borderRadius: radius,
              boxShadow: _floating ? theme.elevations.high : null,
            ),
            child: clipBehavior == Clip.none
                ? content
                : ClipRRect(
                    borderRadius: radius,
                    clipBehavior: clipBehavior,
                    child: content,
                  ),
          );
        },
        child: _SurfaceColor(
          color: fill,
          child: AnimatedDefaultTextStyle(
            duration: duration,
            style: theme.typography.bodyMedium.text,
            child: IconTheme.merge(
              data: IconThemeData(color: colors.text),
              child: body,
            ),
          ),
        ),
      ),
    );
  }
}

class _SurfaceColor extends InheritedWidget {
  const _SurfaceColor({required this.color, required super.child});
  final Color color;

  @override
  bool updateShouldNotify(_SurfaceColor oldWidget) => color != oldWidget.color;
}
