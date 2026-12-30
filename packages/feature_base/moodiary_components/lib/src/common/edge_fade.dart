import 'package:mui/mui.dart';

/// Fades the edges of a horizontal scrollable that still hide content, or
/// shades them with [shade] when the content is a picture.
class EdgeFade extends StatefulWidget {
  const EdgeFade({
    super.key,
    required this.controller,
    required this.child,
    this.extent = 28,
    this.shade,
  });

  final ScrollController controller;
  final Widget child;
  final double extent;
  final Color? shade;

  @override
  State<EdgeFade> createState() => _EdgeFadeState();
}

class _EdgeFadeState extends State<EdgeFade> {
  @override
  Widget build(BuildContext context) {
    final shade = widget.shade;
    final solid = context.theme.colors.text;
    Color edge(double hidden) => shade == null
        ? solid.withValues(alpha: 1 - hidden)
        : shade.withValues(alpha: shade.a * hidden);
    final middle = shade?.withValues(alpha: 0) ?? solid;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        setState(() {});
        return false;
      },
      child: ListenableBuilder(
        listenable: widget.controller,
        builder: (_, child) => ShaderMask(
          blendMode: shade == null ? .dstIn : .srcATop,
          // Runs after layout, so the first frame already has the right edges.
          shaderCallback: (bounds) {
            final controller = widget.controller;
            var before = 0.0, after = 0.0;
            if (controller.hasClients &&
                controller.position.hasContentDimensions) {
              final p = controller.position;
              before = ((p.pixels - p.minScrollExtent) / 12).clamp(0, 1);
              after = ((p.maxScrollExtent - p.pixels) / 12).clamp(0, 1);
            }
            final f = (widget.extent / bounds.width).clamp(0.0, 0.5);
            return LinearGradient(
              colors: [edge(before), middle, middle, edge(after)],
              stops: [0, f, 1 - f, 1],
            ).createShader(bounds);
          },
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}
