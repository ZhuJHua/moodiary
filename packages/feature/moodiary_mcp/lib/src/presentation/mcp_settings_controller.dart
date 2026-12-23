import 'dart:async';
import 'dart:convert';

import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_logging/moodiary_logging.dart';

import '../service/mcp_keep_alive.dart';
import '../service/mcp_service.dart';

class McpSettingsController extends ChangeNotifier {
  McpSettingsController(this._service, {this._keepAlive});
  final McpService _service;
  final McpKeepAlive? _keepAlive;
  bool _disposed = false;
  int _hostRevision = 0;
  int _permissionRevision = 0;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  bool enabledBusy = false;
  bool lanBusy = false;
  String? _lanHost;
  List<KeepAlivePermissionStatus> permissions = const [];

  int port(McpServerState state) => state.port ?? McpService.configuredPort;

  Uri _endpoint(String host, int port) =>
      Uri(scheme: 'http', host: host, port: port, path: '/mcp');

  Uri localUri(McpServerState state) =>
      state.endpoints.firstOrNull ?? _endpoint('127.0.0.1', port(state));

  Uri? lanUri(McpServerState state) {
    if (state.running) return state.endpoints.skip(1).firstOrNull;
    final host = _lanHost;
    return host == null ? null : _endpoint(host, port(state));
  }

  void refreshHost(McpServerState state) {
    final revision = ++_hostRevision;
    if (McpService.allowLan && !state.running) unawaited(_lookupHost(revision));
  }

  Future<void> _lookupHost(int revision) async {
    final host = await _service.lanHost();
    if (_disposed || revision != _hostRevision || host == _lanHost) return;
    _lanHost = host;
    notifyListeners();
  }

  Future<void> refreshPermissions() async {
    final keepAlive = _keepAlive;
    if (_disposed || keepAlive == null) return;
    final revision = ++_permissionRevision;
    final statuses = await keepAlive.statuses();
    if (!_disposed && revision == _permissionRevision) {
      permissions = statuses;
      notifyListeners();
    }
  }

  Future<String?> ensureToken() async {
    try {
      return await _service.ensureToken();
    } catch (e, s) {
      logger.e('读取 MCP 令牌失败', error: e, stackTrace: s);
      return null;
    }
  }

  Future<String?> config(Uri address) async {
    final token = await ensureToken();
    if (token == null) return null;
    return const JsonEncoder.withIndent('  ').convert({
      'mcpServers': {
        'moodiary': {
          'url': '$address',
          'headers': {'Authorization': 'Bearer $token'},
        },
      },
    });
  }

  Future<bool> setEnabled(bool on) async {
    if (enabledBusy) return true;
    enabledBusy = true;
    notifyListeners();
    try {
      if (on) {
        await _service.enable();
      } else {
        await _service.disable();
      }
      return true;
    } catch (e, s) {
      logger.e('切换 MCP 服务失败', error: e, stackTrace: s);
      return false;
    } finally {
      enabledBusy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> setLan(
    bool lan, {
    required Future<bool> Function() confirm,
  }) async {
    if (lanBusy) return;
    lanBusy = true;
    notifyListeners();
    try {
      if (lan && !await confirm()) return;
      if (!_disposed) await _service.updateConfig(lan: lan);
    } finally {
      lanBusy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<bool> regenerateToken() async {
    try {
      await _service.regenerateToken();
      return true;
    } catch (e, s) {
      logger.e('重新生成 MCP 令牌失败', error: e, stackTrace: s);
      return false;
    }
  }

  static const minPort = 1024;
  static const maxPort = 65535;
  static int? parsePort(String? input) {
    final port = int.tryParse(input ?? '');
    return port != null && port >= minPort && port <= maxPort ? port : null;
  }

  Future<void> updatePort(String? input, int current) async {
    final next = parsePort(input);
    if (next != null && next != current) {
      await _service.updateConfig(port: next);
    }
  }
}
