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

  static BorderRadius? radiusOf(BuildContext context) => MuiRadius.of(context);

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
    Widget body = Padding(padding: padding, child: child);
    final interactive = onTap != null || onLongPress != null;
    if (interactive) {
      body = MInkWell(
        borderRadius: corners,
        clipBehavior: clipBehavior,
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
    Widget content = MuiRadiusScope(
      radius: corners,
      child: _SurfaceColor(
        color: fill,
        child: DefaultTextStyle(
          style: theme.typography.bodyMedium.text,
          child: IconTheme.merge(
            data: IconThemeData(color: colors.text),
            child: body,
          ),
        ),
      ),
    );
    if (_outlined || _floating) {
      content = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: MuiShape.decoration(
          borderRadius: corners,
          side: BorderSide(
            color: colors.divider,
            width: borderWidth ?? 1 / MediaQuery.devicePixelRatioOf(context),
          ),
        ),
        child: content,
      );
    }
    if (elevation > 0) {
      content = Listener(behavior: HitTestBehavior.opaque, child: content);
    }
    final List<BoxShadow>? shadows = _floating
        ? theme.elevations.high
        : elevation > 0
        ? _elevationShadows(shadowColor ?? colors.shadow, elevation)
        : null;
    final Widget surface = DecoratedBox(
      decoration: MuiShape.decoration(
        color: interactive ? null : fill,
        borderRadius: corners,
        shadows: shadows,
      ),
      child: interactive
          ? content
          : MClip(
              borderRadius: corners,
              clipBehavior: clipBehavior,
              child: content,
            ),
    );
    return Padding(padding: margin, child: surface);
  }
}

List<BoxShadow> _elevationShadows(Color shadowColor, double elevation) => [
  BoxShadow(
    color: shadowColor.withValues(alpha: shadowColor.a * 0.24),
    blurRadius: elevation * 2,
    offset: Offset(0, elevation * 0.5),
  ),
  BoxShadow(
    color: shadowColor.withValues(alpha: shadowColor.a * 0.14),
    blurRadius: elevation * 0.75,
    offset: Offset(0, elevation * 0.25),
  ),
];

class _SurfaceColor extends InheritedWidget {
  const _SurfaceColor({required this.color, required super.child});
  final Color color;

  @override
  bool updateShouldNotify(_SurfaceColor oldWidget) => color != oldWidget.color;
}
