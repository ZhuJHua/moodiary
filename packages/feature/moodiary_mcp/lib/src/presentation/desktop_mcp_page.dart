import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import '../service/mcp_service.dart';
import 'mcp_dialogs.dart';
import 'mcp_settings_controller.dart';

class DesktopMcpPage extends ConsumerStatefulWidget {
  const DesktopMcpPage({super.key});

  @override
  ConsumerState<DesktopMcpPage> createState() => _DesktopMcpPageState();
}

class _DesktopMcpPageState extends ConsumerState<DesktopMcpPage>
    with WidgetsBindingObserver {
  late final McpSettingsController controller;

  void _refresh() => setState(() {});

  void _onStateChanged() =>
      controller.refreshHost(ref.read(mcpServerStateProvider));

  @override
  void initState() {
    super.initState();
    controller = McpSettingsController(ref.read(mcpServiceProvider))
      ..addListener(_refresh);
    WidgetsBinding.instance.addObserver(this);
    ref.listenManual(mcpServerStateProvider, (_, _) => _onStateChanged());
    _onStateChanged();
    unawaited(controller.refreshPermissions());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _onStateChanged();
    unawaited(controller.refreshPermissions());
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(mcpServerStateProvider);
    final lan = ref.watch(kvValueProvider(MoodiaryKVs.mcpAllowLan));
    final local = controller.localUri(state);
    final network = lan ? controller.lanUri(state) : null;
    final colors = context.theme.colors;
    final type = context.theme.typography;
    final conflict = state.status == .failed && state.failure == .portInUse;
    final (status, color) = switch (state.status) {
      .running => (context.l10n.app.mcpStatusRunning, colors.success.text),
      .failed => (context.l10n.app.mcpStatusFailedTitle, colors.danger.text),
      .starting => (context.l10n.app.mcpStatusStarting, colors.textMuted),
      .stopped => (context.l10n.app.mcpStatusStopped, colors.textMuted),
    };
    return DesktopSettingsPage(
      title: context.l10n.app.mcpPageTitle,
      slivers: [
        MSliverSettingGroup(
          first: true,
          title: context.l10n.app.mcpService,
          trailing: Row(
            mainAxisSize: .min,
            spacing: 6,
            children: [
              StatusDot(color: color),
              Text(status, style: type.bodySmall.withColor(color)),
            ],
          ),
          children: [
            MListTile.switchTile(
              title: context.l10n.app.mcpEnable,
              value: ref.watch(kvValueProvider(MoodiaryKVs.mcpEnabled)),
              busy: controller.enabledBusy,
              onChanged: _setEnabled,
              subtitleWidget: conflict
                  ? Text(
                      context.l10n.app.mcpPortHint(
                        port: controller.port(state),
                      ),
                      style: type.bodySmall.dangerText,
                    )
                  : null,
            ),
            _address(context.l10n.app.mcpLocalAddress, local),
            if (state.status != .failed)
              MListTile(
                title: context.l10n.app.mcpClientConfig,
                subtitle: state.running
                    ? context.l10n.app.mcpConfigHint
                    : context.l10n.app.mcpOffHint,
                trailing: Builder(
                  builder: (anchor) => MButton(
                    label: context.l10n.app.mcpCopyConfigShort,
                    variant: .neutral,
                    icon: const Icon(LucideIcons.copy, size: 16),
                    onPressed: () => _copyConfig(anchor, local, network),
                  ),
                ),
              ),
          ],
        ),
        MSliverSettingGroup(
          title: context.l10n.app.mcpGroupSettings,
          children: [
            MListSubgroup(
              parent: MListTile.switchTile(
                title: context.l10n.app.mcpLanTitle,
                subtitle: context.l10n.app.mcpLanHint,
                value: lan,
                onChanged: _setLan,
                busy: controller.lanBusy,
              ),
              children: [
                if (lan)
                  _address(
                    context.l10n.app.mcpLanAddress,
                    network,
                    placeholder: context.l10n.app.mcpNoWifi,
                  ),
              ],
            ),
            MListTile(
              title: context.l10n.app.mcpPortTitle,
              secondaryTrailing: Text(
                conflict
                    ? context.l10n.app.mcpPortConflict(
                        port: controller.port(state),
                      )
                    : '${controller.port(state)}',
                style: conflict
                    ? type.bodyMedium.dangerText
                    : type.bodyMedium.textMuted,
              ),
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: () => _editPort(state),
            ),
            MListTile(
              title: context.l10n.app.mcpTokenTitle,
              subtitle: context.l10n.app.mcpSecurityHint,
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: _openToken,
            ),
          ],
        ),
      ],
    );
  }

  Widget _address(String title, Uri? uri, {String placeholder = ''}) {
    final type = context.theme.typography;
    return MListTile(
      title: title,
      secondaryTrailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: Text(
          uri?.toString() ?? placeholder,
          overflow: .ellipsis,
          style: uri == null
              ? type.bodyMedium.textMuted
              : type.bodySmall.mono.textMuted,
        ),
      ),
      trailing: uri == null
          ? null
          : MIconButton(
              tooltip: context.l10n.app.mcpCopyAddress,
              icon: const Icon(LucideIcons.copy, size: 16),
              onPressed: () =>
                  _copy('$uri', context.l10n.app.mcpEndpointCopied),
            ),
    );
  }

  void _copy(String text, String tip) {
    Clipboard.setData(ClipboardData(text: text));
    toast.success(message: tip);
  }

  Future<void> _copyConfig(
    BuildContext anchorContext,
    Uri local,
    Uri? lan,
  ) async {
    final l10n = context.l10n.app;
    var address = local;
    if (lan != null) {
      final picked = await pickMcpAddress(
        anchorContext,
        local,
        lan,
        showIcons: false,
      );
      if (picked == null || !mounted) return;
      address = picked;
    }

    final config = await controller.config(address);
    if (mounted && config != null) _copy(config, l10n.mcpConfigCopied);
  }

  Future<void> _setEnabled(bool on) async {
    if (!await controller.setEnabled(on) && mounted) {
      toast.error(message: context.l10n.common.loadFailed);
    }
  }

  Future<void> _setLan(bool lan) async {
    await controller.setLan(
      lan,
      confirm: () => confirmMcpLan(context, icon: LucideIcons.triangleAlert),
    );
    if (mounted) _onStateChanged();
  }

  Future<void> _openToken() async {
    final token = await controller.ensureToken();
    if (!mounted || token == null) return;
    final l10n = context.l10n.app;
    final action = await showTokenSheet(context, token, desktop: true);
    if (!mounted) return;
    switch (action) {
      case .copy:
        _copy(token, l10n.mcpTokenCopied);
      case .regenerate:
        await _regenerateToken();
      case null:
        break;
    }
  }

  Future<void> _regenerateToken() async {
    final confirmed = await confirmMcpTokenRegeneration(context);
    if (!confirmed || !mounted) return;

    final success = await controller.regenerateToken();
    if (!mounted) return;
    if (success) {
      toast.success(message: context.l10n.app.mcpTokenRegenerated);
    } else {
      toast.error(message: context.l10n.common.loadFailed);
    }
  }

  Future<void> _editPort(McpServerState state) async {
    final current = controller.port(state);
    final input = await promptMcpPort(context, current);
    if (mounted) await controller.updatePort(input, current);
  }
}
