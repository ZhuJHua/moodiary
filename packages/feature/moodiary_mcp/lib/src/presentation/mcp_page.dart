import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:moodiary_components/desktop.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import '../service/mcp_keep_alive.dart';
import '../service/mcp_service.dart';
import 'mcp_keep_alive_sheet.dart';

part 'desktop_mcp_page.dart';

/// Lowest port the settings page accepts; anything below is privileged.
const int _minPort = 1024;
const int _maxPort = 65535;

enum _TokenAction { copy, regenerate }

class McpPage extends ConsumerStatefulWidget {
  const McpPage({super.key});

  @override
  ConsumerState<McpPage> createState() => _McpPageState();
}

class _McpPageState extends ConsumerState<McpPage> with WidgetsBindingObserver {
  late final McpService _service = ref.read(mcpServiceProvider);
  late final McpKeepAlive _keepAlive = ref.read(mcpKeepAliveProvider);

  bool _enabledBusy = false;
  bool _lanBusy = false;
  String? _lanHost;
  List<KeepAlivePermissionStatus> _permissions = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ref.listenManual(mcpServerStateProvider, (_, _) => _onStateChanged());
    _onStateChanged();
    unawaited(_refreshPermissions());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _onStateChanged();
    unawaited(_refreshPermissions());
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(mcpServerStateProvider);
    final lan = ref.watch(kvValueProvider(MoodiaryKVs.mcpAllowLan));
    return MScaffold(
      appBar: MAppBar(title: Text(context.l10n.app.mcpPageTitle)),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const .fromLTRB(12, 4, 12, 0),
            sliver: SliverToBoxAdapter(child: _panel(context, state, lan)),
          ),
          SliverPadding(
            padding: const .symmetric(horizontal: 8),
            sliver: MSliverSettingGroup(
              title: context.l10n.app.mcpGroupSettings,
              children: _settingTiles(context, state, lan),
            ),
          ),
          SliverGap(context.safeBottom),
        ],
      ),
    );
  }

  Widget _panel(BuildContext context, McpServerState state, bool lan) {
    final l10n = context.l10n.app;
    final local = _localUri(state);
    final lanUri = lan ? _lanUri(state) : null;
    return MSurface(
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          _header(context, state, lan),
          const MDivider(space: 1, indent: 18, endIndent: 18),
          const Gap(6),
          _addressRow(context, l10n.mcpAddressLocal, local),
          _addressRow(
            context,
            l10n.mcpAddressLan,
            lanUri,
            placeholder: lan ? l10n.mcpNoWifi : l10n.mcpLanOff,
          ),
          Padding(
            padding: const .fromLTRB(12, 6, 12, 12),
            child: SizedBox(
              height: 44,
              child: Builder(
                builder: (anchorContext) => MButton(
                  label: l10n.mcpCopyConfig,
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
    final l10n = context.l10n.app;
    final led = switch (state.status) {
      .running => colors.success.text,
      .failed => colors.danger.text,
      .starting || .stopped => colors.border,
    };
    final title = switch (state.status) {
      .running => l10n.mcpStatusRunning,
      .starting => l10n.mcpStatusStarting,
      .failed => l10n.mcpStatusFailedTitle,
      .stopped => l10n.mcpStatusStopped,
    };
    final micro = [
      'MCP',
      lan ? l10n.mcpAddressLan : l10n.mcpMicroLocal,
      l10n.mcpMicroPort(port: _port(state)),
    ].join(' · ');
    return MListTile.switchTile(
      value: ref.watch(kvValueProvider(MoodiaryKVs.mcpEnabled)),
      busy: _enabledBusy,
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
              l10n.mcpPortInUse(port: _port(state)),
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
    final l10n = context.l10n.app;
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
                    tooltip: l10n.mcpCopyAddress,
                    icon: Icon(
                      LucideIcons.copy,
                      size: 20,
                      color: context.theme.colors.textMuted,
                    ),
                    onPressed: () => _copy('$uri', l10n.mcpEndpointCopied),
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
    final l10n = context.l10n.app;
    return [
      MListTile.switchTile(
        title: l10n.mcpLanTitle,
        leading: const Icon(LucideIcons.wifi),
        value: lan,
        busy: _lanBusy,
        onChanged: (on) => unawaited(_setLan(on)),
      ),
      MListTile(
        title: l10n.mcpPortTitle,
        leading: const Icon(LucideIcons.plug),
        trailing: _value(context, '${_port(state)}'),
        onTap: () => unawaited(_editPort(state)),
      ),
      MListTile(
        title: l10n.mcpTokenTitle,
        leading: const Icon(LucideIcons.key),
        trailing: const Icon(LucideIcons.chevronRight),
        onTap: () => unawaited(_openToken()),
      ),
      if (Platform.isAndroid)
        MListTile(
          title: l10n.mcpKeepAlivePermissionTitle,
          leading: const Icon(LucideIcons.batteryCharging),
          trailing: Row(
            mainAxisSize: .min,
            spacing: 4,
            children: [
              if (_permissions.isNotEmpty)
                _value(context, _keepAliveSummary(context)),
              const Icon(LucideIcons.chevronRight),
            ],
          ),
          onTap: () => unawaited(_openKeepAliveSheet()),
        ),
    ];
  }

  int _port(McpServerState state) => state.port ?? McpService.configuredPort;

  Uri _endpoint(String host, int port) =>
      Uri(scheme: 'http', host: host, port: port, path: '/mcp');

  Uri _localUri(McpServerState state) =>
      state.endpoints.firstOrNull ?? _endpoint('127.0.0.1', _port(state));

  Uri? _lanUri(McpServerState state) {
    if (state.running) return state.endpoints.skip(1).firstOrNull;
    final host = _lanHost;
    return host == null ? null : _endpoint(host, _port(state));
  }

  String _keepAliveSummary(BuildContext context) {
    final granted = _permissions.where((status) => status.granted).length;
    return granted == _permissions.length
        ? context.l10n.app.mcpKeepAlivePermissionReady
        : context.l10n.app.mcpKeepAlivePermissionSummary(
            granted: granted,
            total: _permissions.length,
          );
  }

  Widget _value(BuildContext context, String text) =>
      Text(text, style: context.theme.typography.bodyMedium.textMuted);

  void _copy(String text, String tip) {
    Clipboard.setData(ClipboardData(text: text));
    toast.success(message: tip);
  }

  void _onStateChanged() {
    if (McpService.allowLan && !ref.read(mcpServerStateProvider).running) {
      unawaited(_refreshLanHost());
    }
  }

  Future<void> _refreshLanHost() async {
    final host = await _service.lanHost();
    if (!mounted || host == _lanHost) return;
    setState(() => _lanHost = host);
  }

  Future<String?> _ensureToken() async {
    try {
      return await _service.ensureToken();
    } catch (e, s) {
      logger.e('读取 MCP 令牌失败', error: e, stackTrace: s);
      return null;
    }
  }

  /// With a LAN address the user picks which one the config points at.
  Future<void> _copyConfig(
    BuildContext anchorContext,
    Uri local,
    Uri? lan,
  ) async {
    final l10n = context.l10n.app;
    var address = local;
    if (lan != null) {
      final picked = await MMenu.show<Uri>(
        anchorContext,
        alignEnd: true,
        entries: [
          MMenuEntry(
            value: local,
            label: l10n.mcpAddressLocal,
            subtitle: local.authority,
            icon: widget is DesktopMcpPage ? null : LucideIcons.smartphone,
          ),
          MMenuEntry(
            value: lan,
            label: l10n.mcpAddressLan,
            subtitle: lan.authority,
            icon: widget is DesktopMcpPage ? null : LucideIcons.wifi,
          ),
        ],
      );
      if (picked == null || !mounted) return;
      address = picked;
    }
    final token = await _ensureToken();
    if (!mounted || token == null) return;
    final config = const JsonEncoder.withIndent('  ').convert({
      'mcpServers': {
        'moodiary': {
          'url': '$address',
          'headers': {'Authorization': 'Bearer $token'},
        },
      },
    });
    _copy(config, l10n.mcpConfigCopied);
  }

  Future<void> _setEnabled(bool on) async {
    if (_enabledBusy) return;
    setState(() => _enabledBusy = true);
    try {
      if (on) {
        await _service.enable();
      } else {
        await _service.disable();
      }
    } catch (e, s) {
      logger.e('切换 MCP 服务失败', error: e, stackTrace: s);
      if (!mounted) return;
      toast.error(message: context.l10n.common.loadFailed);
    } finally {
      if (mounted) setState(() => _enabledBusy = false);
    }
  }

  Future<void> _setLan(bool lan) async {
    if (_lanBusy) return;
    setState(() => _lanBusy = true);
    try {
      if (lan) {
        final confirmed = await MAlert.confirm(
          context,
          title: context.l10n.app.mcpLanConfirmTitle,
          icon: widget is DesktopMcpPage ? LucideIcons.triangleAlert : null,
          pointerIconStatus: .warning,
          message: context.l10n.app.mcpLanConfirmMessage,
          confirmLabel: context.l10n.app.mcpLanConfirm,
        );
        if (!confirmed || !mounted) return;
      }
      await _service.updateConfig(lan: lan);
      if (mounted) _onStateChanged();
    } finally {
      if (mounted) setState(() => _lanBusy = false);
    }
  }

  Future<void> _openToken() async {
    final token = await _ensureToken();
    if (!mounted || token == null) return;
    final l10n = context.l10n.app;
    final desktop = widget is DesktopMcpPage;
    final action = await MSheet.show<_TokenAction>(
      context,
      width: 480,
      builder: (context) => MSheetScaffold<_TokenAction>(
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
                    ? context.theme.typography.bodyMedium.text.copyWith(
                        fontFamily: 'monospace',
                      )
                    : context.theme.typography.bodyMedium.text.tabular,
              ),
            ),
            if (desktop)
              Text(
                context.l10n.desktop.mcpTokenHint,
                style: context.theme.typography.bodySmall.textMuted,
              ),
          ],
        ),
      ),
    );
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
    final confirmed = await MAlert.confirm(
      context,
      title: context.l10n.app.mcpTokenRegenerateTitle,
      message: context.l10n.app.mcpTokenRegenerateMessage,
      confirmLabel: context.l10n.app.mcpTokenRegenerateConfirm,
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await _service.regenerateToken();
      if (!mounted) return;
      toast.success(message: context.l10n.app.mcpTokenRegenerated);
    } catch (e, s) {
      logger.e('重新生成 MCP 令牌失败', error: e, stackTrace: s);
      if (!mounted) return;
      toast.error(message: context.l10n.common.loadFailed);
    }
  }

  Future<void> _openKeepAliveSheet() async {
    await MSheet.show<void>(context, builder: (_) => const McpKeepAliveSheet());
    await _refreshPermissions();
  }

  Future<void> _refreshPermissions() async {
    if (!Platform.isAndroid || !mounted) return;
    final permissions = await _keepAlive.statuses();
    if (!mounted) return;
    setState(() => _permissions = permissions);
  }

  Future<void> _editPort(McpServerState state) async {
    final current = _port(state);
    final input = await MAlert.prompt(
      context,
      title: context.l10n.app.mcpPortTitle,
      initialValue: '$current',
      hintText: '$_minPort–$_maxPort',
      keyboardType: .number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      validator: (value) {
        final port = int.tryParse(value);
        return port == null || port < _minPort || port > _maxPort
            ? l10n.app.mcpPortInvalid
            : null;
      },
    );
    final port = int.tryParse(input ?? '');
    if (!mounted || port == null || port == current) return;
    await _service.updateConfig(port: port);
  }
}
