import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

String permissionModeLabel(Translations l10n, AssistantPermissionMode mode) =>
    switch (mode) {
      .confirm => l10n.assistant.permissionConfirm,
      .auto => l10n.assistant.permissionAuto,
      .full => l10n.assistant.permissionFull,
    };

String _permissionModeDes(Translations l10n, AssistantPermissionMode mode) =>
    switch (mode) {
      .confirm => l10n.assistant.permissionConfirmDes,
      .auto => l10n.assistant.permissionAutoDes,
      .full => l10n.assistant.permissionFullDes,
    };

Future<AssistantPermissionMode?> showPermissionModePicker(
  BuildContext context, {
  required AssistantPermissionMode selected,
  String? subtitle,
}) {
  final l10n = context.l10n;
  return MSheet.picker<AssistantPermissionMode>(
    context,
    title: l10n.assistant.permissionTitle,
    subtitle: subtitle,
    icon: LucideIcons.shieldCheck,
    selected: selected,
    options: [
      for (final mode in AssistantPermissionMode.values)
        MSheetOption(
          value: mode,
          label: permissionModeLabel(l10n, mode),
          subtitle: _permissionModeDes(l10n, mode),
        ),
    ],
  );
}
