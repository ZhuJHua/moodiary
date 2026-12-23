import 'dart:async';

import 'package:flutter/services.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import 'mcp_settings_controller.dart';

enum TokenAction { copy, regenerate }

Future<TokenAction?> showTokenSheet(
  BuildContext context,
  String token, {
  required bool desktop,
}) {
  final l10n = context.l10n.app;
  return MSheet.show<TokenAction>(
    context,
    width: 480,
    builder: (context) => MSheetScaffold<TokenAction>(
      showCloseButton: true,
      title: l10n.mcpTokenTitle,
      subtitle: l10n.mcpSecurityHint,
      icon: LucideIcons.key,
      actions: [
        MAction(label: l10n.mcpTokenRegenerate, value: .regenerate),
        MAction(
          label: l10n.mcpCopy,
          role: .confirm,
          value: .copy,
          isPrimary: true,
        ),
      ],
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        spacing: 10,
        children: [
          MSurface(
            color: desktop
                ? context.theme.colors.fillSubtle
                : context.theme.colors.fill,
            padding: const .all(12),
            child: Text(
              token,
              style: desktop
                  ? context.theme.typography.bodyMedium.mono.text
                  : context.theme.typography.bodyMedium.text.tabular,
            ),
          ),
          if (desktop)
            Text(
              context.l10n.app.mcpTokenHint,
              style: context.theme.typography.bodySmall.textMuted,
            ),
        ],
      ),
    ),
  );
}

Future<String?> promptMcpPort(BuildContext context, int current) {
  return MAlert.prompt(
    context,
    title: context.l10n.app.mcpPortTitle,
    initialValue: '$current',
    hintText:
        '${McpSettingsController.minPort}–${McpSettingsController.maxPort}',
    keyboardType: .number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    validator: (value) {
      return McpSettingsController.parsePort(value) == null
          ? l10n.app.mcpPortInvalid
          : null;
    },
  );
}

Future<Uri?> pickMcpAddress(
  BuildContext anchorContext,
  Uri local,
  Uri lan, {
  required bool showIcons,
}) {
  final l10n = anchorContext.l10n.app;
  return MMenu.show<Uri>(
    anchorContext,
    alignEnd: true,
    entries: [
      MMenuEntry(
        value: local,
        label: l10n.mcpAddressLocal,
        subtitle: local.authority,
        icon: showIcons ? LucideIcons.smartphone : null,
      ),
      MMenuEntry(
        value: lan,
        label: l10n.mcpAddressLan,
        subtitle: lan.authority,
        icon: showIcons ? LucideIcons.wifi : null,
      ),
    ],
  );
}

Future<bool> confirmMcpLan(BuildContext context, {IconData? icon}) =>
    MAlert.confirm(
      context,
      title: context.l10n.app.mcpLanConfirmTitle,
      icon: icon,
      pointerIconStatus: .warning,
      message: context.l10n.app.mcpLanConfirmMessage,
      confirmLabel: context.l10n.app.mcpLanConfirm,
    );

Future<bool> confirmMcpTokenRegeneration(BuildContext context) =>
    MAlert.confirm(
      context,
      title: context.l10n.app.mcpTokenRegenerateTitle,
      message: context.l10n.app.mcpTokenRegenerateMessage,
      confirmLabel: context.l10n.app.mcpTokenRegenerateConfirm,
      isDestructive: true,
    );
