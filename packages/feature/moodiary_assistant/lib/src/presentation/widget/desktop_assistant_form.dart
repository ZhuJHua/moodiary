import 'package:flutter/services.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

class DesktopAssistantForm extends StatelessWidget {
  const DesktopAssistantForm({
    super.key,
    required this.child,
    required this.save,
    this.busy = false,
    this.showHint = false,
  });
  final Widget Function(Widget footer) child;
  final VoidCallback? save;
  final bool busy, showHint;
  @override
  Widget build(BuildContext context) {
    final mac = context.theme.platform == TargetPlatform.macOS;
    final submit = busy ? null : save;
    return CallbackShortcuts(
      bindings: {
        SingleActivator(LogicalKeyboardKey.keyS, control: !mac, meta: mac):
            ?submit,
      },
      child: child(
        DesktopSettingsFooter(
          summary: !showHint || submit == null
              ? null
              : Text(
                  context.l10n.assistant.saveChangesKey(
                    key: mac ? '⌘S' : 'Ctrl+S',
                  ),
                  style: context.theme.typography.bodySmall.textMuted,
                ),
          actions: [
            MButton(
              label: context.l10n.common.cancel,
              variant: .neutral,
              onPressed: busy ? null : () => Navigator.of(context).pop(),
            ),
            MButton(
              label: context.l10n.common.save,
              onPressed: submit,
              busy: busy,
            ),
          ],
        ),
      ),
    );
  }
}
