import 'package:mui/mui.dart';

/// A playback line that thickens while pressed and floats its time above the
/// touch. The parent owns gestures and semantics.
class MSeekLine extends StatefulWidget {
  const MSeekLine({
    super.key,
    required this.value,
    required this.pressed,
    this.label,
    this.labelFraction,
    this.color,
    this.rail,
    this.outline,
    this.height = 28,
  });

  final double value, height;
  final bool pressed;

  /// Shown above the line while pressed.
  final String? label;

  /// Positions a hover preview independently of playback progress.
  final double? labelFraction;

  final Color? color, rail;

  /// A hairline around the rail that keeps it visible over media.
  final Color? outline;

  @override
  State<MSeekLine> createState() => _MSeekLineState();
}

class _MSeekLineState extends State<MSeekLine>
    with SingleTickerProviderStateMixin {
  late final _press = AnimationController(
    vsync: this,
    value: widget.pressed ? 1 : 0,
  );

  @override
  void didUpdateWidget(MSeekLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pressed != widget.pressed) {
      _press.animateTo(
        widget.pressed ? 1 : 0,
        duration: context.motion(context.theme.motion.fast),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _press.value = widget.pressed ? 1 : 0;
    }
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final fraction = widget.value.clamp(0.0, 1.0);
    return SizedBox(
      height: widget.height,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _SeekLinePainter(
            fraction: fraction,
            press: _press,
            color: widget.color ?? theme.colors.accent,
            rail: widget.rail ?? theme.colors.fill,
            outline: widget.outline,
          ),
          child: widget.label == null || (!widget.pressed && _press.value == 0)
              ? const SizedBox.expand()
              : IgnorePointer(
                  child: ExcludeSemantics(
                    child: Flow(
                      clipBehavior: Clip.none,
                      delegate: _TimePill(
                        _press,
                        widget.labelFraction?.clamp(0.0, 1.0) ?? fraction,
                      ),
                      children: [
                        DecoratedBox(
                          decoration: MuiShape.decoration(
                            color: theme.colors.inverse,
                            borderRadius: BorderRadius.circular(
                              MuiRadius.forHeight(28),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            child: Text(
                              widget.label!,
                              maxLines: 1,
                              style: theme.typography.labelMedium
                                  .withColor(theme.colors.onInverse)
                                  .tabular,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _TimePill extends FlowDelegate {
  _TimePill(this.press, this.fraction) : super(repaint: press);
  final Animation<double> press;
  final double fraction;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints(maxWidth: constraints.maxWidth);

  @override
  void paintChildren(FlowPaintingContext context) {
    if (press.value == 0) return;
    final size = context.getChildSize(0)!;
    context.paintChild(
      0,
      opacity: press.value,
      transform: Matrix4.translationValues(
        (context.size.width - size.width) * fraction,
        context.size.height / 2 - 12 - size.height,
        0,
      ),
    );
  }

  @override
  bool shouldRepaint(_TimePill old) =>
      press != old.press || fraction != old.fraction;
}

class _SeekLinePainter extends CustomPainter {
  _SeekLinePainter({
    required this.fraction,
    required this.press,
    required this.color,
    required this.rail,
    required this.outline,
  }) : super(repaint: press);

  final _paint = Paint();
  final double fraction;
  final Animation<double> press;
  final Color color, rail;
  final Color? outline;

  @override
  void paint(Canvas canvas, Size size) {
    final height = 3 + 7 * press.value;
    final line = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, (size.height - height) / 2, size.width, height),
      Radius.circular(height / 2),
    );
    if (outline case final outline?) {
      canvas.drawRRect(line.inflate(.5), _paint..color = outline);
    }
    canvas.drawRRect(line, _paint..color = rail);
    if (fraction <= 0) return;
    canvas.save();
    canvas.clipRRect(line);
    canvas.drawRect(
      Rect.fromLTWH(0, line.top, size.width * fraction, height),
      _paint..color = color,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SeekLinePainter old) =>
      old.fraction != fraction ||
      old.press != press ||
      old.color != color ||
      old.rail != rail ||
      old.outline != outline;
}
