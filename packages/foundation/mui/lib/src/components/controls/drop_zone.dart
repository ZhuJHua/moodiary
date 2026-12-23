import 'package:mui/mui.dart';

/// A file target. Set [active] on drag enter/over and reset on leave/drop.
/// File picking and native drag handling belong to the host.
class MDropZone extends StatelessWidget {
  const MDropZone({
    super.key,
    required this.active,
    required VoidCallback this.onPick,
    required this.child,
    this.focusNode,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
  }) : _overlay = false,
       wholeWindow = false;

  /// Place in a Positioned.fill above the editor or window. The inactive
  /// overlay is absent from hit testing and keyboard traversal. Set
  /// [wholeWindow] to false to keep editor content visible through the tint.
  const MDropZone.overlay({
    super.key,
    required this.active,
    required this.child,
    this.onPick,
    this.focusNode,
    this.wholeWindow = true,
    EdgeInsetsGeometry? padding,
  }) : _overlay = true,
       padding =
           padding ??
           (wholeWindow
               ? const EdgeInsets.all(24)
               : const EdgeInsets.fromLTRB(16, 8, 16, 16));

  final bool active;
  final bool _overlay;
  final bool wholeWindow;
  final Widget child;
  final VoidCallback? onPick;
  final FocusNode? focusNode;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    if (_overlay && !active) return const SizedBox.shrink();
    final theme = context.theme;
    final colors = theme.colors;
    final radius = theme.containerBorderRadius(_overlay ? .modal : .group);
    Widget frame = CustomPaint(
      foregroundPainter: _DropFrame(
        active ? colors.border : colors.divider,
        radius,
        active ? 1.5 : 1,
      ),
      child: Padding(
        padding: _overlay ? EdgeInsets.zero : padding,
        child: Center(heightFactor: _overlay ? null : 1, child: child),
      ),
    );
    final fill = wholeWindow
        ? colors.fillSubtle
        : active
        ? colors.fillTint
        : MColors.transparent;
    if (onPick != null) {
      frame = MInkWell(
        onTap: onPick,
        focusNode: focusNode,
        borderRadius: radius,
        backgroundColor: fill,
        hoverColor: wholeWindow ? colors.fillSubtle : colors.fillTint,
        pressedColor: colors.fill,
        child: frame,
      );
    } else {
      frame = DecoratedBox(
        decoration: MuiShape.decoration(color: fill, borderRadius: radius),
        child: frame,
      );
    }
    if (_overlay) frame = Padding(padding: padding, child: frame);
    if (wholeWindow) {
      frame = ColoredBox(
        color: colors.background.withValues(alpha: .92),
        child: frame,
      );
    }
    return Semantics(
      liveRegion: active,
      child: onPick == null ? IgnorePointer(child: frame) : frame,
    );
  }
}

class _DropFrame extends CustomPainter {
  const _DropFrame(this.color, this.radius, this.width);
  final double width;
  final Color color;
  final BorderRadius radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.shortestSide < 2) return;
    final path = MuiShape.rounded(radius)
        .getOuterPath((Offset.zero & size).deflate(width / 2));
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..style = .stroke;
    final dashes = Path();
    for (final metric in path.computeMetrics()) {
      for (double start = 0; start < metric.length; start += 8) {
        dashes.addPath(metric.extractPath(start, start + 4), Offset.zero);
      }
    }
    canvas.drawPath(dashes, paint);
  }

  @override
  bool shouldRepaint(_DropFrame oldDelegate) =>
      color != oldDelegate.color ||
      radius != oldDelegate.radius ||
      width != oldDelegate.width;
}
