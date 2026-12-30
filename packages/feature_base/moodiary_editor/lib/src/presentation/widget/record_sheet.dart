import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

import '../../application/recording_controller.dart';
import 'recording_waveform.dart';

typedef RecordSaveResult = ({String fileName, String? name, Duration duration});

class RecordSheet extends StatefulWidget {
  const RecordSheet({super.key});

  @override
  State<RecordSheet> createState() => _RecordSheetState();
}

class _RecordSheetState extends State<RecordSheet> {
  final _record = RecordingController();
  final _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _record.dispose();
    super.dispose();
  }

  bool get _current => ModalRoute.isCurrentOf(context) == true;

  Future<void> _cancel() async {
    if (_record.phase == .finishing) return;
    await _record.cancel();
    if (mounted && _current) Navigator.of(context).pop();
  }

  Future<void> _toggle() async {
    try {
      switch (_record.phase) {
        case .recording:
          await _record.pause(.user);
        case .paused:
          await _record.resume();
        case .idle || .denied:
          await _record.start();
        default:
          return;
      }
    } catch (_) {
      if (mounted && _current) {
        toast.error(message: context.l10n.editor.recording.failed);
      }
    }
  }

  Future<void> _stopAndSave() async {
    try {
      await _record.finish((file) async {
        final duration = await probeAudioDuration(file.path) ?? file.duration;
        if (!mounted || !_current) return false;
        final name = _nameController.text.trim();
        Navigator.of(context).pop<RecordSaveResult>((
          fileName: file.fileName,
          name: name.isEmpty ? null : name,
          duration: duration,
        ));
        return true;
      });
    } catch (_) {
      if (mounted && _current) {
        toast.error(message: context.l10n.editor.recording.failed);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const .fromLTRB(16, 0, 16, 24),
    child: ListenableBuilder(
      listenable: _record,
      builder: (context, _) => _buildBody(context, context.l10n),
    ),
  );

  Widget _buildBody(BuildContext context, Translations l10n) {
    final started = _record.active && _record.phase != .starting;
    final recording = _record.phase == .recording;
    final finishing = _record.phase == .finishing;
    return Column(
      mainAxisSize: .min,
      children: [
        if (started) ...[
          MField(
            controller: _nameController,
            label: l10n.common.name,
            textInputAction: .done,
          ),
          const SizedBox(height: 16),
        ],
        SizedBox(
          height: 120,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 150),
            child: started
                ? Align(
                    key: const ValueKey('wave'),
                    alignment: .centerLeft,
                    child: RecordingWaveform(controller: _record),
                  )
                : Center(
                    key: const ValueKey('start'),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: .circle,
                        border: .all(
                          color: context.theme.colors.border,
                          width: 4,
                        ),
                      ),
                      child: MIconButton(
                        diameter: 48,
                        tooltip: l10n.picker.record,
                        shape: .circle,
                        icon: Icon(
                          LucideIcons.circleDot,
                          size: 48,
                          color: context.theme.colors.danger.text,
                        ),
                        onPressed: _toggle,
                      ),
                    ),
                  ),
          ),
        ),
        if (started) ...[
          const SizedBox(height: 8),
          ValueListenableBuilder(
            valueListenable: _record.seconds,
            builder: (context, seconds, _) => Text(
              "${(seconds ~/ 60 % 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}",
              style: context.theme.typography.titleMedium.text.tabular,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: .spaceEvenly,
            children: [
              MButton(
                variant: .plain,
                label: l10n.common.cancel,
                onPressed: finishing ? null : _cancel,
              ),
              MIconButton(
                tone: .filled,
                tooltip: recording ? l10n.ui.pause : l10n.picker.record,
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    recording ? LucideIcons.pause : LucideIcons.play,
                    key: ValueKey(recording),
                  ),
                ),
                onPressed: recording || _record.canResume ? _toggle : null,
              ),
              MButton(
                variant: .plain,
                label: l10n.common.save,
                onPressed: finishing ? null : _stopAndSave,
              ),
            ],
          ),
        ],
      ],
    );
  }
}
