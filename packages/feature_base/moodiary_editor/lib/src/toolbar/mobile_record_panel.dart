import 'dart:io';

import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_native/moodiary_native.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:mui/mui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../application/recording_controller.dart';
import '../presentation/widget/recording_waveform.dart';
import 'mobile_panel.dart';
import 'mobile_toolbar_button.dart';
import 'recording_status.dart';

class MobileRecordPanel extends StatelessWidget {
  const MobileRecordPanel({
    super.key,
    required this.controller,
    required this.onDiscard,
    required this.onToggle,
    required this.onDone,
  });

  final RecordingController controller;
  final VoidCallback onDiscard;
  final VoidCallback onToggle;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      if (controller.phase == .denied) return const _PermissionHelp();
      final labels = context.l10n.editor.recording;
      final theme = context.theme;
      final b = theme.colors.blocks;
      final running = controller.phase == .recording;
      final enabled = running || controller.phase == .paused;
      final large = MobilePanel.largeText(context);
      final toggle = running ? context.l10n.ui.pause : labels.resume;
      return MobilePanel(
        rows: [
          Container(
            height: large ? 208 : 166,
            decoration: ShapeDecoration(
              color: b.fill,
              shape: MuiShape.circular(theme.radii.md)
                  .copyWith(side: BorderSide(color: b.border)),
            ),
            padding: const .fromLTRB(18, 12, 18, 20),
            child: Column(
              spacing: 12,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    RecordingDot(running: running),
                    Expanded(
                      child: Align(
                        alignment: .centerLeft,
                        child: FittedBox(
                          fit: .scaleDown,
                          child: Text(
                            recordingStatus(context.l10n, controller),
                            style: theme.typography.labelLarge.emphasized
                                .withColor(theme.colors.text),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Align(
                        alignment: .centerRight,
                        child: ValueListenableBuilder(
                          valueListenable: controller.seconds,
                          builder: (context, seconds, _) => FittedBox(
                            fit: .scaleDown,
                            child: Text(
                              TimeFormat.mediaDuration(
                                Duration(seconds: seconds),
                              ),
                              style: theme.typography.headlineLarge.emphasized
                                  .withColor(theme.colors.text)
                                  .tabular,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Expanded(
                  child: RecordingWaveform(
                    controller: controller,
                    centered: true,
                  ),
                ),
              ],
            ),
          ),
          MobilePanel.row(large ? 86 : 58, [
            MobilePanelAction(
              horizontal: !large,
              label: labels.discard,
              icon: LucideIcons.trash2,
              onTap: enabled ? onDiscard : null,
            ),
            MobileToolbarButton(
              label: toggle,
              onTap: running || controller.canResume ? onToggle : null,
              textRole: theme.typography.labelLarge,
              child: AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : theme.motion.fast,
                child: Padding(
                  key: ValueKey(running),
                  padding: const .all(6),
                  child: FittedBox(
                    fit: .scaleDown,
                    child: Flex(
                      direction: large ? .vertical : .horizontal,
                      spacing: 5,
                      mainAxisSize: .min,
                      children: [
                        Icon(running ? LucideIcons.pause : LucideIcons.mic),
                        Text(toggle),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            MobilePanelAction(
              horizontal: !large,
              primary: true,
              label: context.l10n.common.done,
              icon: LucideIcons.check,
              onTap: enabled ? onDone : null,
            ),
          ]),
        ],
      );
    },
  );
}

class _PermissionHelp extends StatelessWidget {
  const _PermissionHelp();

  Future<void> _openSettings() async {
    try {
      if (Platform.isAndroid) {
        await BackgroundKeepAliveApi().openAppSettings();
      } else if (!await launchUrl(
        Uri.parse('app-settings:'),
        mode: .externalApplication,
      )) {
        toast.error(message: l10n.common.openFailed);
      }
    } catch (_) {
      toast.error(message: l10n.common.openFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final b = theme.colors.blocks;
    final labels = context.l10n.editor.recording;
    return MobilePanel(
      rows: [
        Padding(
          padding: const .symmetric(vertical: 34, horizontal: 12),
          child: Column(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(shape: .circle, color: b.fill),
                child: Icon(LucideIcons.micOff, color: theme.colors.text),
              ),
              const SizedBox(height: 14),
              Text(
                labels.denied,
                textAlign: .center,
                style: theme.typography.titleMedium.emphasized.withColor(
                  theme.colors.text,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                labels.help,
                textAlign: .center,
                style: theme.typography.bodySmall.withColor(theme.colors.text),
              ),
              const SizedBox(height: 18),
              IntrinsicWidth(
                child: MobileToolbarButton(
                  primary: true,
                  label: labels.settings,
                  onTap: _openSettings,
                  child: Padding(
                    padding: const .symmetric(horizontal: 18, vertical: 12),
                    child: Text(
                      labels.settings,
                      textAlign: .center,
                      style: theme.typography.labelLarge.emphasized.withColor(
                        theme.colors.onAccent,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
