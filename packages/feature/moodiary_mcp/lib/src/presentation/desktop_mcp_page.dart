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
      .running => (context.l10n.mcp.statusRunning, colors.success.text),
      .failed => (context.l10n.mcp.statusFailedTitle, colors.danger.text),
      .starting => (context.l10n.mcp.statusStarting, colors.textMuted),
      .stopped => (context.l10n.mcp.statusStopped, colors.textMuted),
    };
    return DesktopSettingsPage(
      title: context.l10n.mcp.pageTitle,
      slivers: [
        MSliverSettingGroup(
          first: true,
          title: context.l10n.mcp.service,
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
              title: context.l10n.mcp.enable,
              value: ref.watch(kvValueProvider(MoodiaryKVs.mcpEnabled)),
              busy: controller.enabledBusy,
              onChanged: _setEnabled,
              subtitleWidget: conflict
                  ? Text(
                      context.l10n.mcp.portHint(port: controller.port(state)),
                      style: type.bodySmall.dangerText,
                    )
                  : null,
            ),
            _address(context.l10n.mcp.localAddress, local),
            if (state.status != .failed)
              MListTile(
                title: context.l10n.mcp.clientConfig,
                subtitle: state.running
                    ? context.l10n.mcp.configHint
                    : context.l10n.mcp.offHint,
                trailing: Builder(
                  builder: (anchor) => MButton(
                    label: context.l10n.mcp.copyConfigShort,
                    variant: .neutral,
                    icon: const Icon(LucideIcons.copy, size: 16),
                    onPressed: () => _copyConfig(anchor, local, network),
                  ),
                ),
              ),
          ],
        ),
        MSliverSettingGroup(
          title: context.l10n.mcp.groupSettings,
          children: [
            MListSubgroup(
              parent: MListTile.switchTile(
                title: context.l10n.mcp.lanTitle,
                subtitle: context.l10n.mcp.lanHint,
                value: lan,
                onChanged: _setLan,
                busy: controller.lanBusy,
              ),
              children: [
                if (lan)
                  _address(
                    context.l10n.mcp.lanAddress,
                    network,
                    placeholder: context.l10n.mcp.noWifi,
                  ),
              ],
            ),
            MListTile(
              title: context.l10n.mcp.portTitle,
              secondaryTrailing: Text(
                conflict
                    ? context.l10n.mcp.portConflict(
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
              title: context.l10n.mcp.tokenTitle,
              subtitle: context.l10n.mcp.securityHint,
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
              tooltip: context.l10n.mcp.copyAddress,
              icon: const Icon(LucideIcons.copy, size: 16),
              onPressed: () => _copy('$uri', context.l10n.mcp.endpointCopied),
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
    final l10n = context.l10n;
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
    if (mounted && config != null) _copy(config, l10n.mcp.configCopied);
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
    final l10n = context.l10n;
    final action = await showTokenSheet(context, token, desktop: true);
    if (!mounted) return;
    switch (action) {
      case .copy:
        _copy(token, l10n.mcp.tokenCopied);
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
      toast.success(message: context.l10n.mcp.tokenRegenerated);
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
