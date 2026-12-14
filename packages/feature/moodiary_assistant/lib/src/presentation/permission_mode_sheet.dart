import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

String permissionModeLabel(Translations l10n, AssistantPermissionMode mode) =>
    switch (mode) {
      .confirm => l10n.assistant.permissionConfirm,
      .auto => l10n.assistant.permissionAuto,
      .full => l10n.assistant.permissionFull,
    };

String permissionModeDescription(
  Translations l10n,
  AssistantPermissionMode mode,
) => switch (mode) {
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
  return MMenu.show<AssistantPermissionMode>(
    context,
    title: subtitle,
    alignEnd: true,
    selected: selected,
    entries: [
      for (final mode in AssistantPermissionMode.values)
        MMenuEntry(
          value: mode,
          label: permissionModeLabel(l10n, mode),
          subtitle: permissionModeDescription(l10n, mode),
        ),
    ],
  );
}
