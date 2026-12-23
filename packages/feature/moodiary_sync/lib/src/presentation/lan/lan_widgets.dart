import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

String lanFmtBytes(int bytes) {
  final unit = AppFiles.bytesToUnits(bytes);
  return '${unit['size']} ${unit['unit']}';
}

class LanRipple extends StatefulWidget {
  final double size;
  final Widget child;
  final bool active;
  final Color backgroundColor;

  const LanRipple({
    super.key,
    required this.size,
    required this.child,
    this.active = true,
    required this.backgroundColor,
  });

  @override
  State<LanRipple> createState() => _LanRippleState();
}

class _LanRippleState extends State<LanRipple>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _controller.repeat();
  }

  @override
  void didUpdateWidget(LanRipple oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = context.theme.colors.accent;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) => CustomPaint(
          painter: _RipplePainter(
            progress: _controller.value,
            color: color,
            active: widget.active,
          ),
          child: child,
        ),
        child: Center(
          child: Container(
            width: widget.size * 0.42,
            height: widget.size * 0.42,
            decoration: BoxDecoration(
              shape: .circle,
              color: widget.backgroundColor,
            ),
            child: Center(child: widget.child),
          ),
        ),
      ),
    );
  }
}

class _RipplePainter extends CustomPainter {
  final double progress;
  final Color color;
  final bool active;

  const _RipplePainter({
    required this.progress,
    required this.color,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (!active) return;
    final center = size.center(.zero);
    final minRadius = size.width * 0.21;
    final maxRadius = size.width * 0.5;
    for (var i = 0; i < 3; i++) {
      final t = (progress + i / 3) % 1;
      final radius = minRadius + (maxRadius - minRadius) * t;
      final paint = Paint()
        ..style = .stroke
        ..strokeWidth = 2
        ..color = color.withValues(alpha: (1 - t) * .35);
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(_RipplePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.active != active ||
      oldDelegate.color != color;
}

class LanPinBoxes extends StatelessWidget {
  final String pin;
  final VoidCallback? onTap;

  const LanPinBoxes({super.key, required this.pin, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Row(
        mainAxisAlignment: .center,
        children: [
          for (var i = 0; i < 6; i++) ...[
            if (i == 3) const SizedBox(width: 14),
            Container(
              width: 44,
              height: 56,
              margin: .only(left: i == 0 || i == 3 ? 0 : 8),
              decoration: MuiShape.decoration(
                color: context.theme.colors.fill,
                borderRadius: .circular(MuiRadius.forHeight(56)),
              ),
              child: Center(
                child: Text(
                  i < pin.length ? pin[i] : '',
                  style: context.theme.typography.headlineMedium.emphasized.text
                      .copyWith(fontFeatures: const [.tabularFigures()]),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class LanPinInput extends StatelessWidget {
  final TextEditingController controller;
  final bool enabled;

  const LanPinInput({super.key, required this.controller, this.enabled = true});

  @override
  Widget build(BuildContext context) => MPinField(
    controller: controller,
    length: 6,
    obscureText: false,
    enabled: enabled,
    cellHeight: 56,
    spacing: 8,
    groupSize: 3,
    groupSpacing: 14,
    semanticLabel: context.l10n.sync.lanPin,
  );
}
