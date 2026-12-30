import 'dart:math';

import 'package:mui/mui.dart';

import '../../application/recording_controller.dart';

class RecordingWaveform extends StatefulWidget {
  const RecordingWaveform({
    super.key,
    required this.controller,
    this.centered = false,
  });

  final RecordingController controller;
  final bool centered;

  @override
  State<RecordingWaveform> createState() => _RecordingWaveformState();
}

class _RecordingWaveformState extends State<RecordingWaveform>
    with SingleTickerProviderStateMixin {
  late final _scroll = AnimationController(
    vsync: this,
    duration: RecordingController.sampleInterval,
    value: 1,
  );
  bool _animate = false;

  @override
  void initState() {
    super.initState();
    widget.controller.samples.addListener(_sample);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animate =
        widget.centered &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (!_animate) _scroll.value = 1;
  }

  void _sample() {
    if (_animate) _scroll.forward(from: 0);
  }

  @override
  void dispose() {
    widget.controller.samples.removeListener(_sample);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ClipRect(
      child: CustomPaint(
        size: const Size(double.infinity, 100),
        painter: _WaveformPainter(
          widget.controller,
          _scroll,
          widget.centered,
          widget.centered
              ? context.theme.colors.text
              : context.theme.colors.accentText,
        ),
      ),
    ),
  );
}

class _WaveformPainter extends CustomPainter {
  _WaveformPainter(this.controller, this.scroll, this.centered, this.color)
    : super(repaint: Listenable.merge([controller.samples, scroll]));

  final RecordingController controller;
  final Animation<double> scroll;
  final bool centered;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stride = centered ? 6.0 : 4.0;
    final bars = (size.width / stride).ceil();
    final paint = Paint()
      ..color = color
      ..strokeCap = .round
      ..strokeWidth = centered ? 3 : 2;
    final count = controller.sampleCount;
    final base = centered ? size.height / 2 : size.height - 2;
    for (var i = 0; i < (centered ? bars + 1 : min(count, bars)); i++) {
      final x = centered
          ? size.width - (i + scroll.value) * stride + 2
          : (min(count, bars) - 1 - i) * stride + 1;
      final value = i < count ? controller.sample(i) : 0.0;
      final height = centered ? 1 + (base - 3) * value : base * value;
      canvas.drawLine(
        Offset(x, centered ? base + height : base),
        Offset(x, base - height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WaveformPainter old) =>
      old.controller != controller ||
      old.color != color ||
      old.centered != centered;
}
