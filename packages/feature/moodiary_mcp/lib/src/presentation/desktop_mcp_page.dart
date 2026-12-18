part of 'mcp_page.dart';

class DesktopMcpPage extends McpPage {
  const DesktopMcpPage({super.key});
  @override
  ConsumerState<McpPage> createState() => _DesktopMcpPageState();
}

class _DesktopMcpPageState extends _McpPageState {
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(mcpServerStateProvider);
    final lan = ref.watch(kvValueProvider(MoodiaryKVs.mcpAllowLan));
    final local = _localUri(state);
    final network = lan ? _lanUri(state) : null;
    final a = context.l10n.app;
    final d = context.l10n.desktop;
    final colors = context.theme.colors;
    final type = context.theme.typography;
    final conflict = state.status == .failed && state.failure == .portInUse;
    final (status, color) = switch (state.status) {
      .running => (a.mcpStatusRunning, colors.success.text),
      .failed => (a.mcpStatusFailedTitle, colors.danger.text),
      .starting => (a.mcpStatusStarting, colors.textMuted),
      .stopped => (a.mcpStatusStopped, colors.textMuted),
    };
    return DesktopSettingsPage(
      title: a.mcpPageTitle,
      slivers: [
        MSliverSettingGroup(
          first: true,
          title: d.mcpService,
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
              title: d.mcpEnable,
              value: ref.watch(kvValueProvider(MoodiaryKVs.mcpEnabled)),
              busy: _enabledBusy,
              onChanged: _setEnabled,
              subtitleWidget: conflict
                  ? Text(
                      d.mcpPortHint(port: _port(state)),
                      style: type.bodySmall.dangerText,
                    )
                  : null,
            ),
            _address(d.mcpLocal, local),
            _address(
              d.mcpNetwork,
              network,
              placeholder: lan ? a.mcpNoWifi : a.mcpLanOff,
            ),
            if (state.status != .failed)
              MListTile(
                title: d.mcpClient,
                subtitle: state.running ? d.mcpConfigHint : d.mcpOffHint,
                trailing: Builder(
                  builder: (anchor) => MButton(
                    label: d.mcpCopyConfig,
                    variant: .neutral,
                    icon: const Icon(LucideIcons.copy, size: 16),
                    onPressed: () => _copyConfig(anchor, local, network),
                  ),
                ),
              ),
          ],
        ),
        MSliverSettingGroup(
          title: a.mcpGroupSettings,
          children: [
            MListTile.switchTile(
              title: a.mcpLanTitle,
              subtitle: d.mcpLanHint,
              value: lan,
              onChanged: _setLan,
              busy: _lanBusy,
            ),
            MListTile(
              title: a.mcpPortTitle,
              secondaryTrailing: Text(
                conflict
                    ? d.mcpConflict(port: _port(state))
                    : '${_port(state)}',
                style: conflict
                    ? type.bodyMedium.dangerText
                    : type.bodyMedium.textMuted,
              ),
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: () => _editPort(state),
            ),
            MListTile(
              title: a.mcpTokenTitle,
              subtitle: a.mcpSecurityHint,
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
    final a = context.l10n.app;
    return MListTile(
      title: title,
      secondaryTrailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: Text(
          uri?.toString() ?? placeholder,
          overflow: .ellipsis,
          style: uri == null
              ? type.bodyMedium.textMuted
              : type.bodySmall.textMuted.copyWith(fontFamily: 'monospace'),
        ),
      ),
      trailing: uri == null
          ? null
          : MIconButton(
              tooltip: a.mcpCopyAddress,
              icon: const Icon(LucideIcons.copy, size: 16),
              onPressed: () => _copy('$uri', a.mcpEndpointCopied),
            ),
    );
  }
}
