import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:mui/mui.dart';

import '../editor/editor_widget.dart';
import 'recording_status.dart';

class MobileRecordingChip extends StatelessWidget {
  const MobileRecordingChip({
    super.key,
    required this.editor,
    required this.stats,
    this.showStatsWhileRecording = false,
  });

  final MoodiaryEditorController editor;
  final Widget stats;
  final bool showStatsWhileRecording;

  @override
  Widget build(BuildContext context) {
    final record = editor.recording;
    final theme = context.theme;
    final colors = theme.colors;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return ListenableBuilder(
      listenable: Listenable.merge([record, editor.panel]),
      builder: (context, _) {
        final show = record.active && editor.panel.panel != .record;
        return AnimatedSwitcher(
          duration: reduce ? Duration.zero : theme.motion.enter,
          reverseDuration: reduce ? Duration.zero : theme.motion.exit,
          switchInCurve: theme.motion.enterCurve,
          switchOutCurve: theme.motion.exitCurve,
          layoutBuilder: (current, previous) => Stack(
            alignment: .centerLeft,
            children: [
              for (final child in previous)
                IgnorePointer(child: ExcludeSemantics(child: child)),
              ?current,
            ],
          ),
          transitionBuilder: _transition,
          child: !show
              ? stats
              : FittedBox(
                  key: const ValueKey('recording'),
                  fit: .scaleDown,
                  child: TapRegion(
                    groupId: editor,
                    child: MInkWell(
                      canRequestFocus: false,
                      shape: const StadiumBorder(),
                      backgroundColor: colors.fill,
                      hoverColor: colors.fillHover,
                      pressedColor: colors.fillPressed,
                      onTap: () {
                        MHaptics.selection(context);
                        editor.panel.showPanel(.record);
                      },
                      child: Padding(
                        padding: const .symmetric(horizontal: 12, vertical: 7),
                        child: Row(
                          mainAxisSize: .min,
                          spacing: 7,
                          children: [
                            if (showStatsWhileRecording) stats,
                            RecordingDot(running: record.phase == .recording),
                            ValueListenableBuilder(
                              valueListenable: record.seconds,
                              builder: (context, seconds, _) {
                                final time = TimeFormat.mediaDuration(
                                  Duration(seconds: seconds),
                                );
                                return Text(
                                  time,
                                  semanticsLabel:
                                      '${recordingStatus(context.l10n, record)} $time',
                                  style: theme.typography.labelLarge.emphasized
                                      .withColor(colors.text)
                                      .tabular,
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }

  static Widget _transition(Widget child, Animation<double> animation) =>
      FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          alignment: .centerLeft,
          scale: Tween(begin: .82, end: 1.0).animate(animation),
          child: child,
        ),
      );
}
