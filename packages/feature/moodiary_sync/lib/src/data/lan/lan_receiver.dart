import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_sync/src/data/lan/lan_protocol.dart';
import 'package:moodiary_sync/src/data/model/manifest.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:path/path.dart' as p;

sealed class LanReceiveState {
  const LanReceiveState();
}

final class LanReceiveWaiting extends LanReceiveState {
  const LanReceiveWaiting();
}

final class LanReceiveReceiving extends LanReceiveState {
  final int received;
  final int? total;

  const LanReceiveReceiving({required this.received, this.total});
}

final class LanReceiveImporting extends LanReceiveState {
  const LanReceiveImporting();
}

final class LanReceiveDone extends LanReceiveState {
  final SyncReport report;

  const LanReceiveDone(this.report);
}

final class LanReceiveFailed extends LanReceiveState {
  final String message;

  final bool locked;

  final bool incompatible;

  const LanReceiveFailed(
    this.message, {
    this.locked = false,
    this.incompatible = false,
  });
}

class LanReceiverService {
  LanReceiverService({
    this._crypto = const RustLanCrypto(),
    required this._createServer,
    required this._onState,
    required this._manifestBuilder,
    required this._archiveApplier,
    this._tempDirPath,
    Future<String> Function()? appVersion,
  }) : _appVersion = appVersion ?? lanLocalAppVersion;

  final IHttpServer Function() _createServer;

  final LanCrypto _crypto;
  final Future<SyncManifest> Function() _manifestBuilder;
  final Future<SyncReport> Function(String, String) _archiveApplier;
  final String? _tempDirPath;
  final Future<String> Function() _appVersion;

  final void Function(LanReceiveState) _onState;

  IHttpServer? _server;
  late String pin;

  String version = '';
  String _salt = '';
  List<int> _key = const [];
  bool _busy = false;
  Completer<void>? _import;
  bool get importing => _import != null;
  Future<void> waitForImport() async {
    await _import?.future;
  }

  final Set<String> _usedNonces = {};

  int _authFailures = 0;
  bool _authLocked = false;

  String get _tempDir =>
      _tempDirPath ?? PlatformService.get().applicationCachePath;

  int get port => _server!.port;

  Future<void> start() async {
    if (_server != null) throw StateError('LAN receiver already started');
    final server = _server = _createServer();
    try {
      version = await _appVersion();
      pin = lanGeneratePin();
      _salt = lanRandomHex(16);
      _key = await _crypto.deriveKey(salt: _salt, pin: pin);
      _usedNonces.clear();
      _authFailures = 0;
      _authLocked = false;
      if (!identical(_server, server)) return;
      await server.start(
        handler: _handle,
        preferredPort: lanDefaultPort,
        spoolDir: _tempDir,
        onBodyProgress: (received, total) {
          _onState(LanReceiveReceiving(received: received, total: total));
        },
      );
      if (!identical(_server, server)) await server.stop();
    } catch (_) {
      if (identical(_server, server)) _server = null;
      await server.stop();
      rethrow;
    }
  }

  Future<void> stop() async {
    final server = _server;
    _server = null;
    await server?.stop();
  }

  Future<HttpServerResponse> _handle(HttpServerRequest request) async {
    return switch ((request.method, request.path)) {
      ('GET', lanHandshakePath) => _handshake(),
      ('GET', lanManifestPath) => await _manifest(request),
      ('POST', lanArchivePath) => await _archive(request),
      _ => HttpServerResponse.text(
        HttpStatus.notFound,
        l10n.sync.errLanUnknownEndpoint,
      ),
    };
  }

  HttpServerResponse _handshake() => .json({
    'app': 'moodiary',
    'proto': lanProtoVersion,
    'ver': version,
    'salt': _salt,
  });

  Future<HttpServerResponse?> _admit(HttpServerRequest request) async {
    final denied = await _checkAuth(request);
    if (denied != null) return denied;
    final peer = int.tryParse(request.headers[lanProtoHeader] ?? '');
    if (peer == lanProtoVersion) return null;
    final message = l10n.sync.errVersionMismatchDetail(
      sender: lanDisplayVersion(request.headers[lanVersionHeader]),
      receiver: lanDisplayVersion(version),
    );
    _onState(LanReceiveFailed(message, incompatible: true));
    return .text(HttpStatus.upgradeRequired, message);
  }

  Future<HttpServerResponse?> _checkAuth(HttpServerRequest request) async {
    if (_authLocked) {
      return .text(HttpStatus.unauthorized, l10n.sync.lanAuthLocked);
    }
    final header = request.headers[lanAuthHeader];
    final nonce = header == null
        ? null
        : await lanReadAuthToken(_crypto, _key, header, request.path);
    if (nonce != null && _usedNonces.add(nonce)) {
      _authFailures = 0;
      return null;
    }
    if (++_authFailures >= lanMaxAuthFailures) {
      _authLocked = true;
      _onState(LanReceiveFailed(l10n.sync.lanAuthLocked, locked: true));
      return .text(HttpStatus.unauthorized, l10n.sync.lanAuthLocked);
    }
    return .text(HttpStatus.unauthorized, l10n.sync.errLanPinMismatch);
  }

  Future<HttpServerResponse> _manifest(HttpServerRequest request) async {
    final denied = await _admit(request);
    if (denied != null) return denied;
    final manifest = await _manifestBuilder();
    final body = await _crypto.encrypt(
      _key,
      utf8.encode(
        jsonEncode({
          ...manifest.toJson(),
          'version': SyncManifest.archiveVersion,
        }),
      ),
    );
    return .ok(body, contentType: 'application/octet-stream');
  }

  Future<HttpServerResponse> _archive(HttpServerRequest request) async {
    final denied = await _admit(request);
    if (denied != null) return denied;
    if (_server == null) return .text(HttpStatus.serviceUnavailable, '');
    if (_busy) {
      return .text(HttpStatus.conflict, l10n.sync.errLanPeerBusy);
    }
    _busy = true;
    File? inlineSpool;
    try {
      final completion = _import = Completer<void>();
      final SyncReport report;
      try {
        _onState(const LanReceiveImporting());
        String zipPath;
        if (request.bodyFilePath != null) {
          zipPath = request.bodyFilePath!;
        } else {
          inlineSpool = File(
            p.join(_tempDir, 'lan-recv-inline-${lanRandomHex(8)}.zip'),
          );
          await inlineSpool.writeAsBytes(request.body);
          zipPath = inlineSpool.path;
        }
        report = (await _archiveApplier(
          zipPath,
          lanZipPassword(_key),
        )).forTransfer();
      } finally {
        _import = null;
        completion.complete();
      }
      _onState(LanReceiveDone(report));
      final body = await _crypto.encrypt(
        _key,
        utf8.encode(
          jsonEncode({
            'diaryCount': report.diaryCount,
            'categoryCount': report.categoryCount,
            'tagCount': report.tagCount,
            'failed': report.failed,
            'warning': ?report.warning,
          }),
        ),
      );
      return .ok(body, contentType: 'application/octet-stream');
    } catch (e) {
      _onState(LanReceiveFailed(e.toString()));
      rethrow;
    } finally {
      _busy = false;
      if (inlineSpool != null) {
        try {
          await inlineSpool.delete();
        } catch (_) {}
      }
    }
  }
}
