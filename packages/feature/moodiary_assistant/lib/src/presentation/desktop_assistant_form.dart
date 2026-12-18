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
    final t = context.l10n;
    final mac = context.theme.platform == TargetPlatform.macOS;
    final submit = busy ? null : save;
    return CallbackShortcuts(
      bindings: {
        SingleActivator(LogicalKeyboardKey.keyS, control: !mac, meta: mac):
            ?submit,
      },
      child: child(
        Padding(
          padding: const .symmetric(horizontal: 32, vertical: 12),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: !showHint || submit == null
                    ? const SizedBox.shrink()
                    : Text(
                        t.desktop.saveChangesKey(key: mac ? '⌘S' : 'Ctrl+S'),
                        style: context.theme.typography.bodySmall.textMuted,
                      ),
              ),
              MButton(
                label: t.common.cancel,
                variant: .neutral,
                onPressed: busy ? null : () => Navigator.of(context).pop(),
              ),
              MButton(label: t.common.save, onPressed: submit, busy: busy),
            ],
          ),
        ),
      ),
    );
  }
}
