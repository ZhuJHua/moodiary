import 'package:mui/mui.dart';

class MDivider extends StatelessWidget {
  const MDivider({
    super.key,
    this.color,
    this.thickness,
    this.space,
    this.indent = 0,
    this.endIndent = 0,
    this.label,
  }) : _vertical = false;
  const MDivider.vertical({
    super.key,
    this.color,
    this.thickness,
    this.space,
    this.indent = 0,
    this.endIndent = 0,
    this.label,
  }) : _vertical = true;

  /// Pane and list dividers: one logical pixel under pointer density, one
  /// physical pixel under touch density.
  static double strokeOf(BuildContext context) =>
      context.theme.density.mode == .pointer
      ? 1
      : 1 / MediaQuery.devicePixelRatioOf(context);

  /// Divider color. Under pointer density the translucent token is flattened
  /// onto the page background, so a line keeps one tone whether it crosses
  /// the page, a tinted pane or the seam between them.
  static Color colorOf(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    return theme.density.mode == .pointer
        ? Color.alphaBlend(colors.divider, colors.background)
        : colors.divider;
  }

  final Color? color;
  final double? thickness, space;
  final double indent, endIndent;
  final String? label;
  final bool _vertical;

  @override
  Widget build(BuildContext context) {
    final stroke = thickness ?? strokeOf(context);
    final line = SizedBox(
      width: _vertical ? stroke : double.infinity,
      height: _vertical ? double.infinity : stroke,
      child: ColoredBox(color: color ?? colorOf(context)),
    );
    Widget body = line;
    if (label case final text?) {
      body = LayoutBuilder(
        builder: (context, bounds) {
          final extent = _vertical ? bounds.maxHeight : bounds.maxWidth;
          final gap = context.theme.spacing.sm.clamp(0.0, extent / 2);
          final available = extent - gap * 2;
          return Flex(
            direction: _vertical ? Axis.vertical : Axis.horizontal,
            spacing: gap,
            children: [
              Expanded(child: line),
              ConstrainedBox(
                constraints: _vertical
                    ? BoxConstraints(maxHeight: available)
                    : BoxConstraints(maxWidth: available),
                child: Text(
                  text,
                  style: context.theme.typography.labelSmall.textMuted,
                ),
              ),
              Expanded(child: line),
            ],
          );
        },
      );
    }
    if (space case final extent?) {
      body = SizedBox(
        width: _vertical ? extent : null,
        height: _vertical ? null : extent,
        child: OverflowBox(
          minWidth: _vertical ? 0 : null,
          maxWidth: _vertical ? double.infinity : null,
          minHeight: _vertical ? null : 0,
          maxHeight: _vertical ? null : double.infinity,
          child: body,
        ),
      );
    }
    return Padding(
      padding: _vertical
          ? EdgeInsets.only(top: indent, bottom: endIndent)
          : EdgeInsetsDirectional.only(start: indent, end: endIndent),
      child: body,
    );
  }
}
