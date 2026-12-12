import 'package:mui/mui.dart';

/// A playback line that thickens while pressed and floats its time above the
/// touch. The parent owns gestures and semantics.
class MSeekLine extends StatelessWidget {
  const MSeekLine({
    super.key,
    required this.value,
    required this.pressed,
    this.label,
    this.color,
    this.rail,
    this.outline,
    this.height = 28,
  });

  final double value, height;
  final bool pressed;

  /// Shown above the line while pressed.
  final String? label;

  final Color? color, rail;

  /// A hairline around the rail that keeps it visible over media.
  final Color? outline;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final fill = color ?? theme.colors.accent;
    final fraction = value.clamp(0.0, 1.0);
    final duration = context.motion(theme.motion.fast);
    return SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: pressed ? 1 : 0),
              duration: duration,
              curve: Curves.easeOutCubic,
              builder: (context, press, _) => CustomPaint(
                painter: _SeekLinePainter(
                  fraction: fraction,
                  press: press,
                  color: fill,
                  rail: rail ?? theme.colors.fill,
                  outline: outline,
                ),
              ),
            ),
          ),
          if (label case final label?)
            Positioned(
              left: 0,
              right: 0,
              bottom: height / 2 + 12,
              child: Align(
                alignment: Alignment(fraction * 2 - 1, 0),
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: AnimatedOpacity(
                      opacity: pressed ? 1 : 0,
                      duration: duration,
                      child: DecoratedBox(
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
                            label,
                            maxLines: 1,
                            style: theme.typography.labelMedium
                                .withColor(theme.colors.onInverse)
                                .tabular,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SeekLinePainter extends CustomPainter {
  const _SeekLinePainter({
    required this.fraction,
    required this.press,
    required this.color,
    required this.rail,
    required this.outline,
  });

  final double fraction, press;
  final Color color, rail;
  final Color? outline;

  @override
  void paint(Canvas canvas, Size size) {
    final height = 3 + 7 * press;
    final line = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, (size.height - height) / 2, size.width, height),
      Radius.circular(height / 2),
    );
    if (outline case final outline?) {
      canvas.drawRRect(line.inflate(.5), Paint()..color = outline);
    }
    canvas.drawRRect(line, Paint()..color = rail);
    if (fraction <= 0) return;
    canvas.save();
    canvas.clipRRect(line);
    canvas.drawRect(
      Rect.fromLTWH(0, line.top, size.width * fraction, height),
      Paint()..color = color,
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
