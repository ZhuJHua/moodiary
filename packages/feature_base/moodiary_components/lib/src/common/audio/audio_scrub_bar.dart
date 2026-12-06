import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:mui/mui.dart';

class MAudioScrubBar extends StatefulWidget {
  final double fraction;
  final Duration duration;
  final ValueChanged<double> onSeek;

  const MAudioScrubBar({
    super.key,
    required this.fraction,
    this.duration = Duration.zero,
    required this.onSeek,
  });

  @override
  State<MAudioScrubBar> createState() => _MAudioScrubBarState();
}

class _MAudioScrubBarState extends State<MAudioScrubBar> {
  double? _draft;

  double _fraction(Offset local) =>
      (local.dx / context.size!.width).clamp(0, 1);

  @override
  Widget build(BuildContext context) {
    final fraction = _draft ?? widget.fraction;
    return Semantics(
      label: context.l10n.ui.playbackProgress,
      value: '${(fraction * 100).round()}%',
      child: GestureDetector(
        behavior: .opaque,
        onTapUp: (details) => widget.onSeek(_fraction(details.localPosition)),
        onHorizontalDragStart: (details) =>
            setState(() => _draft = _fraction(details.localPosition)),
        onHorizontalDragUpdate: (details) =>
            setState(() => _draft = _fraction(details.localPosition)),
        onHorizontalDragCancel: () => setState(() => _draft = null),
        onHorizontalDragEnd: (_) {
          final target = _draft;
          setState(() => _draft = null);
          if (target != null) widget.onSeek(target);
        },
        child: SizedBox(
          height: 44,
          child: MSeekLine(
            value: fraction,
            pressed: _draft != null,
            label: widget.duration > Duration.zero
                ? TimeFormat.mediaDuration(widget.duration * fraction)
                : null,
          ),
        ),
      ),
    );
  }
}
