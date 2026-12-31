import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import '../service/mcp_keep_alive.dart';
import '../service/mcp_service.dart';
import 'mcp_dialogs.dart';
import 'mcp_settings_controller.dart';
import 'mobile_mcp_keep_alive_sheet.dart';

class MobileMcpPage extends ConsumerStatefulWidget {
  const MobileMcpPage({super.key});

  @override
  ConsumerState<MobileMcpPage> createState() => _MobileMcpPageState();
}

class _MobileMcpPageState extends ConsumerState<MobileMcpPage>
    with WidgetsBindingObserver {
  late final McpSettingsController controller;

  void _refresh() => setState(() {});

  void _onStateChanged() =>
      controller.refreshHost(ref.read(mcpServerStateProvider));

  @override
  void initState() {
    super.initState();
    controller = McpSettingsController(
      ref.read(mcpServiceProvider),
      keepAlive: Platform.isAndroid ? ref.read(mcpKeepAliveProvider) : null,
    )..addListener(_refresh);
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
    return MScaffold(
      appBar: MAppBar(title: Text(context.l10n.mcp.pageTitle)),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const .fromLTRB(12, 4, 12, 0),
            sliver: SliverToBoxAdapter(child: _panel(context, state, lan)),
          ),
          SliverPadding(
            padding: const .symmetric(horizontal: 8),
            sliver: MSliverSettingGroup(
              title: context.l10n.mcp.groupSettings,
              children: _settingTiles(context, state, lan),
            ),
          ),
          SliverGap(context.safeBottom),
        ],
      ),
    );
  }

  Widget _panel(BuildContext context, McpServerState state, bool lan) {
    final l10n = context.l10n;
    final local = controller.localUri(state);
    final lanUri = lan ? controller.lanUri(state) : null;
    return MSurface(
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          _header(context, state, lan),
          const MDivider(space: 1, indent: 18, endIndent: 18),
          const Gap(6),
          _addressRow(context, l10n.mcp.addressLocal, local),
          _addressRow(
            context,
            l10n.mcp.addressLan,
            lanUri,
            placeholder: lan ? l10n.mcp.noWifi : l10n.mcp.lanOff,
          ),
          Padding(
            padding: const .fromLTRB(12, 6, 12, 12),
            child: SizedBox(
              height: 44,
              child: Builder(
                builder: (anchorContext) => MButton(
                  label: l10n.mcp.copyConfig,
                  onPressed: () =>
                      unawaited(_copyConfig(anchorContext, local, lanUri)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, McpServerState state, bool lan) {
    final colors = context.theme.colors;
    final typography = context.theme.typography;
    final l10n = context.l10n;
    final led = switch (state.status) {
      .running => colors.success.text,
      .failed => colors.danger.text,
      .starting || .stopped => colors.border,
    };
    final title = switch (state.status) {
      .running => l10n.mcp.statusRunning,
      .starting => l10n.mcp.statusStarting,
      .failed => l10n.mcp.statusFailedTitle,
      .stopped => l10n.mcp.statusStopped,
    };
    final micro = [
      'MCP',
      lan ? l10n.mcp.addressLan : l10n.mcp.microLocal,
      l10n.mcp.microPort(port: controller.port(state)),
    ].join(' · ');
    return MListTile.switchTile(
      value: ref.watch(kvValueProvider(MoodiaryKVs.mcpEnabled)),
      busy: controller.enabledBusy,
      onChanged: _setEnabled,
      titleWidget: Column(
        crossAxisAlignment: .start,
        children: [
          Row(
            children: [
              StatusDot(color: led),
              const Gap(8),
              Expanded(
                child: Text(
                  micro,
                  maxLines: 1,
                  overflow: .ellipsis,
                  style: typography.labelSmall.textMuted.copyWith(
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const Gap(6),
          Text(
            title,
            style: state.status == .failed
                ? typography.headlineSmall.dangerText
                : typography.headlineSmall.text,
          ),
          if (state.status == .failed && state.failure == .portInUse) ...[
            const Gap(4),
            Text(
              l10n.mcp.portInUse(port: controller.port(state)),
              maxLines: 2,
              overflow: .ellipsis,
              style: typography.bodySmall.textMuted,
            ),
          ],
        ],
      ),
    );
  }

  Widget _addressRow(
    BuildContext context,
    String label,
    Uri? uri, {
    String placeholder = '',
  }) {
    final typography = context.theme.typography;
    final l10n = context.l10n;
    return Padding(
      padding: const .fromLTRB(18, 2, 8, 2),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: .start,
              children: [
                Text(
                  label,
                  style: typography.labelSmall.textMuted.copyWith(
                    letterSpacing: 0.8,
                  ),
                ),
                const Gap(2),
                Text(
                  uri?.authority ?? placeholder,
                  maxLines: 1,
                  overflow: .ellipsis,
                  style: uri == null
                      ? typography.titleMedium.textMuted
                      : typography.titleMedium.emphasized.text.tabular,
                ),
              ],
            ),
          ),
          SizedBox.square(
            dimension: 48,
            child: uri == null
                ? null
                : MIconButton(
                    tooltip: l10n.mcp.copyAddress,
                    icon: Icon(
                      LucideIcons.copy,
                      size: 20,
                      color: context.theme.colors.textMuted,
                    ),
                    onPressed: () => _copy('$uri', l10n.mcp.endpointCopied),
                  ),
          ),
        ],
      ),
    );
  }

  List<Widget> _settingTiles(
    BuildContext context,
    McpServerState state,
    bool lan,
  ) {
    final l10n = context.l10n;
    return [
      MListTile.switchTile(
        title: l10n.mcp.lanTitle,
        leading: const Icon(LucideIcons.wifi),
        value: lan,
        busy: controller.lanBusy,
        onChanged: (on) => unawaited(_setLan(on)),
      ),
      MListTile(
        title: l10n.mcp.portTitle,
        leading: const Icon(LucideIcons.plug),
        secondaryTrailing: _value(context, '${controller.port(state)}'),
        trailing: const Icon(LucideIcons.chevronRight),
        onTap: () => unawaited(_editPort(state)),
      ),
      MListTile(
        title: l10n.mcp.tokenTitle,
        leading: const Icon(LucideIcons.key),
        trailing: const Icon(LucideIcons.chevronRight),
        onTap: () => unawaited(_openToken()),
      ),
      if (Platform.isAndroid)
        MListTile(
          title: l10n.mcp.keepAlivePermissionTitle,
          leading: const Icon(LucideIcons.batteryCharging),
          secondaryTrailing: controller.permissions.isEmpty
              ? null
              : _value(context, _keepAliveSummary(context)),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () => unawaited(_openKeepAliveSheet()),
        ),
    ];
  }

  String _keepAliveSummary(BuildContext context) {
    final granted = controller.permissions
        .where((status) => status.granted)
        .length;
    return granted == controller.permissions.length
        ? context.l10n.mcp.keepAlivePermissionReady
        : context.l10n.mcp.keepAlivePermissionSummary(
            granted: granted,
            total: controller.permissions.length,
          );
  }

  Widget _value(BuildContext context, String text) =>
      Text(text, style: context.theme.typography.bodyMedium.textMuted);

  void _copy(String text, String tip) {
    Clipboard.setData(ClipboardData(text: text));
    toast.success(message: tip);
  }

  Future<void> _openKeepAliveSheet() async {
    await MSheet.show<void>(
      context,
      builder: (_) => const MobileMcpKeepAliveSheet(),
    );
    await controller.refreshPermissions();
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
        showIcons: true,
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
    await controller.setLan(lan, confirm: () => confirmMcpLan(context));
    if (mounted) _onStateChanged();
  }

  Future<void> _openToken() async {
    final token = await controller.ensureToken();
    if (!mounted || token == null) return;
    final l10n = context.l10n;
    final action = await showTokenSheet(context, token, desktop: false);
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
