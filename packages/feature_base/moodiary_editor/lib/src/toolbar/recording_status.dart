import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

import '../application/recording_controller.dart';

String recordingStatus(Translations l10n, RecordingController controller) {
  final labels = l10n.editor.recording;
  if (controller.stopped) return labels.stopped;
  return switch (controller.phase) {
    .starting => labels.starting,
    .recording => labels.active,
    .denied => labels.denied,
    // The outgoing panel stays mounted while the keyboard covers it.
    .idle when controller.pendingDiscard != null => labels.paused,
    .idle || .finishing => labels.finishing,
    .paused => switch (controller.reason) {
      .background => labels.background,
      .capture => labels.capture,
      .interruption => labels.interrupted,
      _ => labels.paused,
    },
  };
}

class RecordingDot extends StatefulWidget {
  const RecordingDot({super.key, required this.running});
  final bool running;

  @override
  State<RecordingDot> createState() => _RecordingDotState();
}

class _RecordingDotState extends State<RecordingDot>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    value: 1,
    lowerBound: .42,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(RecordingDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.running != oldWidget.running) _sync();
  }

  void _sync() {
    final enabled =
        widget.running &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled;
    if (enabled && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true, period: context.theme.motion.medium * 2);
    } else if (!enabled) {
      _pulse.value = 1;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return FadeTransition(
      opacity: _pulse,
      child: Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(
          shape: .circle,
          color: widget.running
              ? colors.danger.solid
              : colors.text.withValues(alpha: .48),
        ),
      ),
    );
  }
}
