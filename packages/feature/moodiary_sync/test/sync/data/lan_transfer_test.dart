import 'dart:convert';
import 'dart:io' as io;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_sync/src/data/lan/lan_protocol.dart';
import 'package:moodiary_sync/src/data/lan/lan_receiver.dart';
import 'package:moodiary_sync/src/data/lan/lan_sender.dart';
import 'package:moodiary_sync/src/data/model/manifest.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:path/path.dart' as p;

import '../sync_test_harness.dart';

final class FakeLanCrypto implements LanCrypto {
  @override
  Future<List<int>> deriveKey({
    required String salt,
    required String pin,
  }) async => utf8.encode('$salt|$pin');

  @override
  Future<Uint8List> encrypt(List<int> key, List<int> plain) async =>
      .fromList([...key, ...plain]);

  @override
  Future<Uint8List> decrypt(List<int> key, List<int> cipher) async {
    if (cipher.length < key.length ||
        !listEquals(cipher.sublist(0, key.length), key)) {
      throw Exception('密钥不匹配');
    }
    return .fromList(cipher.sublist(key.length));
  }
}

final class IoTestHttpServer extends IHttpServer {
  static const int _spoolThreshold = 1024;
  static int _seq = 0;

  io.HttpServer? _io;

  @override
  int get port => _io!.port;

  @override
  Future<void> start({
    required HttpServerHandler handler,
    int preferredPort = 0,
    String? spoolDir,
    void Function(int received, int? total)? onBodyProgress,
  }) async {
    final address = io.InternetAddress.anyIPv4;
    try {
      _io = await io.HttpServer.bind(address, preferredPort);
    } on io.SocketException {
      _io = await io.HttpServer.bind(address, 0);
    }
    _io!.listen((req) async {
      try {
        final total = req.contentLength > 0 ? req.contentLength : null;
        final builder = BytesBuilder(copy: false);
        var received = 0;
        await for (final chunk in req) {
          builder.add(chunk);
          received += chunk.length;
          onBodyProgress?.call(received, total);
        }
        final bytes = builder.takeBytes();
        String? bodyFile;
        var inline = Uint8List(0);
        if (bytes.length > _spoolThreshold) {
          final file = io.File(
            p.join(
              spoolDir ?? io.Directory.systemTemp.path,
              'test-spool-${_seq++}.tmp',
            ),
          );
          await file.writeAsBytes(bytes);
          bodyFile = file.path;
        } else {
          inline = .fromList(bytes);
        }
        final headers = <String, String>{};
        req.headers.forEach(
          (key, values) => headers[key.toLowerCase()] = values.join(','),
        );
        HttpServerResponse response;
        try {
          response = await handler(
            HttpServerRequest(
              method: req.method.toUpperCase(),
              path: req.uri.path,
              headers: headers,
              body: inline,
              bodyFilePath: bodyFile,
            ),
          );
        } catch (e) {
          response = .text(500, e.toString());
        }
        if (bodyFile != null) {
          try {
            await io.File(bodyFile).delete();
          } catch (_) {}
        }
        req.response.statusCode = response.statusCode;
        response.headers.forEach((k, v) => req.response.headers.set(k, v));
        req.response.contentLength = response.body.length;
        req.response.add(response.body);
        await req.response.close();
      } catch (_) {
        try {
          await req.response.close();
        } catch (_) {}
      }
    });
  }

  @override
  Future<void> stop() async {
    final server = _io;
    _io = null;
    await server?.close(force: true);
  }
}

final class IoTestHttpClient extends IHttpClient {
  final io.HttpClient _client = io.HttpClient();

  @override
  Future<HttpResponse<T>> request<T>(
    HttpMethod method,
    String url, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? headers,
    HttpBody? body,
    Duration? timeout,
    bool silent = false,
    bool plainText = false,
  }) => throw UnimplementedError();

  @override
  Future<void> downloadFile(
    String url,
    String destPath, {
    Map<String, dynamic>? headers,
    void Function(int received, int total)? onProgress,
    Duration? timeout,
    bool silent = false,
    CancelToken? cancel,
  }) => throw UnimplementedError();

  @override
  Future<HttpResponse<Uint8List>> requestBytes(
    HttpMethod method,
    String url, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? headers,
    HttpBody? body,
    Duration? timeout,
    bool silent = false,
    bool? throwOnStatus,
  }) async {
    try {
      final req = await _client.openUrl(method.name.toUpperCase(), .parse(url));
      headers?.forEach((k, v) {
        if (v != null) req.headers.set(k, '$v');
      });
      if (body != null) req.add(body.bytes);
      final resp = await req.close();
      return await _finish(resp, throwOnStatus);
    } on io.SocketException catch (e) {
      throw HttpException(.connection, e.message);
    }
  }

  @override
  Future<HttpResponse<Uint8List>> uploadFile(
    String url, {
    required String filePath,
    HttpMethod method = .post,
    Map<String, dynamic>? headers,
    void Function(int sent, int total)? onProgress,
    Duration? timeout,
    bool silent = false,
    bool? throwOnStatus,
    CancelToken? cancel,
  }) async {
    try {
      final req = await _client.openUrl(method.name.toUpperCase(), .parse(url));
      headers?.forEach((k, v) {
        if (v != null) req.headers.set(k, '$v');
      });
      final file = io.File(filePath);
      final total = await file.length();
      req.contentLength = total;
      var sent = 0;
      await req.addStream(
        file.openRead().map((chunk) {
          sent += chunk.length;
          onProgress?.call(sent, total);
          return chunk;
        }),
      );
      final resp = await req.close();
      return await _finish(resp, throwOnStatus);
    } on io.SocketException catch (e) {
      throw HttpException(.connection, e.message);
    }
  }

  Future<HttpResponse<Uint8List>> _finish(
    io.HttpClientResponse resp,
    bool? throwOnStatus,
  ) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in resp) {
      builder.add(chunk);
    }
    if (throwOnStatus != false &&
        (resp.statusCode < 200 || resp.statusCode >= 300)) {
      throw HttpException(
        .statusCode,
        'HTTP ${resp.statusCode}',
        statusCode: resp.statusCode,
      );
    }
    return HttpResponse(
      statusCode: resp.statusCode,
      data: builder.takeBytes(),
      headers: const {},
    );
  }
}

void main() {
  late io.Directory tmp;
  late LanReceiveState state;

  setUp(() async {
    tmp = await io.Directory.systemTemp.createTemp('lan-transfer-test-');
  });

  tearDown(() async {
    await tmp.delete(recursive: true);
  });

  final receiverManifest = SyncManifest(
    version: SyncManifest.currentVersion,
    updatedAtMs: 42,
    entries: {'d:existing': const ManifestEntry(timeMs: 12345)},
  );

  LanReceiverService buildReceiver({
    required Future<SyncReport> Function(String, String) applier,
  }) => LanReceiverService(
    crypto: FakeLanCrypto(),
    createServer: IoTestHttpServer.new,
    onState: (value) => state = value,
    tempDirPath: tmp.path,
    manifestBuilder: () async => receiverManifest,
    archiveApplier: applier,
    appVersion: () async => '2.8.1+101',
  );

  test('环回：握手 → 取清单 → 上传 → 报告', () async {
    SyncManifest? builderGotManifest;
    String? builderGotPassword;
    String? applierGotPassword;
    List<int>? applierGotBytes;
    final archiveBytes = List<int>.generate(300000, (i) => i % 251);

    final receiver = buildReceiver(
      applier: (zipPath, password) async {
        applierGotPassword = password;
        applierGotBytes = await io.File(zipPath).readAsBytes();
        return const SyncReport(
          pulled: SyncCounts(tags: 1),
          elapsed: .zero,
          warning: '1 个条目同步失败已跳过',
          failed: 1,
        );
      },
    );
    await receiver.start();
    addTearDown(receiver.stop);

    final sender = LanSender(
      crypto: FakeLanCrypto(),
      http: IoTestHttpClient(),
      archiveBuilder: (remote, password) async {
        builderGotManifest = remote;
        builderGotPassword = password;
        final file = io.File(p.join(tmp.path, 'delta.zip'));
        await file.writeAsBytes(archiveBytes);
        return (file.path, 1);
      },
    );

    final phases = <LanSendPhase>[];
    final result = await sender.send(
      host: '127.0.0.1',
      port: receiver.port,
      pin: receiver.pin,
      onProgress: (progress) => phases.add(progress.phase),
    );

    expect(builderGotManifest!.version, 4);
    expect(builderGotManifest!.updatedAtMs, 42);
    expect(builderGotManifest!.entries['d:existing']!.timeMs, 12345);
    expect(builderGotPassword, applierGotPassword);
    expect(listEquals(applierGotBytes, archiveBytes), isTrue);
    expect(result.entryCount, 1);
    expect(result.diaryCount, 0);
    expect(result.categoryCount, 0);
    expect(result.tagCount, 1);
    expect(result.failed, 1);
    expect(result.warning, '1 个条目同步失败已跳过');
    expect(
      phases.toSet(),
      containsAll([
        LanSendPhase.connecting,
        LanSendPhase.packing,
        LanSendPhase.uploading,
        LanSendPhase.applying,
      ]),
    );
    expect(state, isA<LanReceiveDone>());
  });

  test('环回：仅延期时通知发送方关闭后重发', () async {
    await setUpSyncEnv();
    addTearDown(tearDownSyncEnv);
    await installTestKey(List.filled(32, 4));
    SyncManifest? builderGotManifest;
    String? builderGotPassword;
    String? applierGotPassword;
    List<int>? applierGotBytes;
    final archiveBytes = List<int>.generate(300000, (i) => i % 251);

    final receiver = buildReceiver(
      applier: (zipPath, password) async {
        applierGotPassword = password;
        applierGotBytes = await io.File(zipPath).readAsBytes();
        return const SyncReport(elapsed: .zero, deferredOpen: 1);
      },
    );
    await receiver.start();
    addTearDown(receiver.stop);

    final sender = LanSender(
      crypto: FakeLanCrypto(),
      http: IoTestHttpClient(),
      archiveBuilder: (remote, password) async {
        builderGotManifest = remote;
        builderGotPassword = password;
        final file = io.File(p.join(tmp.path, 'delta.zip'));
        await file.writeAsBytes(archiveBytes);
        return (file.path, 1);
      },
    );

    final phases = <LanSendPhase>[];
    final result = await sender.send(
      host: '127.0.0.1',
      port: receiver.port,
      pin: receiver.pin,
      onProgress: (progress) => phases.add(progress.phase),
    );

    expect(builderGotManifest!.version, 4);
    expect(builderGotManifest!.updatedAtMs, 42);
    expect(builderGotManifest!.entries['d:existing']!.timeMs, 12345);
    expect(builderGotPassword, applierGotPassword);
    expect(listEquals(applierGotBytes, archiveBytes), isTrue);
    expect(result.entryCount, 1);
    expect(result.diaryCount, 0);
    expect(result.categoryCount, 0);
    expect(result.tagCount, 0);
    expect(result.failed, 1);
    expect(result.warning, l10n.sync.cloudResend);
    expect(
      phases.toSet(),
      containsAll([
        LanSendPhase.connecting,
        LanSendPhase.packing,
        LanSendPhase.uploading,
        LanSendPhase.applying,
      ]),
    );
    expect(state, isA<LanReceiveDone>());
  });

  test('配对码错误 → 401，明确报错，不触发导入', () async {
    var applied = false;
    final receiver = buildReceiver(
      applier: (_, _) async {
        applied = true;
        return const SyncReport(elapsed: .zero);
      },
    );
    await receiver.start();
    addTearDown(receiver.stop);

    final sender = LanSender(
      crypto: FakeLanCrypto(),
      http: IoTestHttpClient(),
      archiveBuilder: (_, _) async => fail('不应走到打包'),
    );
    await expectLater(
      sender.send(host: '127.0.0.1', port: receiver.port, pin: '000000'),
      throwsA(
        isA<SyncException>().having(
          (e) => e.message,
          'message',
          contains('配对码不正确'),
        ),
      ),
    );
    expect(applied, isFalse);
  });

  test('令牌用过即废：重放同一个 auth 头 → 401', () async {
    final receiver = buildReceiver(applier: (_, _) async => fail('不应走到导入'));
    await receiver.start();
    addTearDown(receiver.stop);

    final crypto = FakeLanCrypto();
    final handshake = jsonDecode(
      utf8.decode(
        await _rawGet('http://127.0.0.1:${receiver.port}$lanHandshakePath'),
      ),
    ) as Map<String, dynamic>;
    expect(handshake['proto'], lanProtoVersion);
    expect(handshake['ver'], '2.8.1+101');
    expect(
      handshake.containsKey('challenge'),
      isFalse,
      reason: '协议 2 不再下发固定 challenge',
    );

    final key = await crypto.deriveKey(
      salt: handshake['salt'] as String,
      pin: receiver.pin,
    );
    final token = await lanBuildAuthToken(crypto, key, lanManifestPath);
    final url = 'http://127.0.0.1:${receiver.port}$lanManifestPath';

    expect(await _rawStatus(url, token), 200);
    expect(await _rawStatus(url, token), 401);
  });

  test('令牌正确但协议版本不同（含没带头）→ 426，接收端标记不兼容', () async {
    final receiver = buildReceiver(applier: (_, _) async => fail('不应走到导入'));
    await receiver.start();
    addTearDown(receiver.stop);

    final crypto = FakeLanCrypto();
    final handshake = jsonDecode(
      utf8.decode(
        await _rawGet('http://127.0.0.1:${receiver.port}$lanHandshakePath'),
      ),
    ) as Map<String, dynamic>;
    final key = await crypto.deriveKey(
      salt: handshake['salt'] as String,
      pin: receiver.pin,
    );
    final url = 'http://127.0.0.1:${receiver.port}$lanManifestPath';

    expect(
      await _rawStatus(
        url,
        await lanBuildAuthToken(crypto, key, lanManifestPath),
        proto: null,
      ),
      426,
    );
    expect(
      state,
      isA<LanReceiveFailed>().having(
        (s) => s.incompatible,
        'incompatible',
        isTrue,
      ),
    );

    expect(
      await _rawStatus(
        url,
        await lanBuildAuthToken(crypto, key, lanManifestPath),
        proto: '${lanProtoVersion - 1}',
      ),
      426,
    );
    expect(
      state,
      isA<LanReceiveFailed>()
          .having((s) => s.incompatible, 'incompatible', isTrue)
          .having((s) => s.message, 'message', contains('2.8.1 (101)')),
    );
    final wrongKey = await crypto.deriveKey(
      salt: handshake['salt'] as String,
      pin: '000000',
    );
    expect(
      await _rawStatus(
        url,
        await lanBuildAuthToken(crypto, wrongKey, lanManifestPath),
        proto: '${lanProtoVersion - 1}',
      ),
      401,
    );
  });

  test('握手协议版本不同 → 发送方报错写全两边版本号', () async {
    final server = IoTestHttpServer();
    await server.start(
      handler: (_) async => HttpServerResponse.json({
        'app': 'moodiary',
        'proto': lanProtoVersion + 1,
        'ver': '2.9.0+120',
        'salt': 'ab',
      }),
    );
    addTearDown(server.stop);

    final sender = LanSender(
      crypto: FakeLanCrypto(),
      http: IoTestHttpClient(),
      appVersion: () async => '2.8.1+101',
      archiveBuilder: (_, _) async => fail('unexpected archive request'),
    );
    await expectLater(
      sender.send(host: '127.0.0.1', port: server.port, pin: '123456'),
      throwsA(
        isA<SyncException>().having(
          (e) => e.message,
          'message',
          allOf(contains('2.8.1 (101)'), contains('2.9.0 (120)')),
        ),
      ),
    );
  });

  test('令牌绑定 path：清单的令牌拿不到归档端点', () async {
    final receiver = buildReceiver(applier: (_, _) async => fail('不应走到导入'));
    await receiver.start();
    addTearDown(receiver.stop);

    final crypto = FakeLanCrypto();
    final handshake = jsonDecode(
      utf8.decode(
        await _rawGet('http://127.0.0.1:${receiver.port}$lanHandshakePath'),
      ),
    ) as Map<String, dynamic>;
    final key = await crypto.deriveKey(
      salt: handshake['salt'] as String,
      pin: receiver.pin,
    );
    final token = await lanBuildAuthToken(crypto, key, lanManifestPath);

    expect(
      await _rawStatus(
        'http://127.0.0.1:${receiver.port}$lanArchivePath',
        token,
        method: 'POST',
      ),
      401,
    );
  });

  test('连续认证失败 $lanMaxAuthFailures 次 → 会话锁死，之后正确令牌也不放行', () async {
    final receiver = buildReceiver(applier: (_, _) async => fail('不应走到导入'));
    await receiver.start();
    addTearDown(receiver.stop);

    final crypto = FakeLanCrypto();
    final handshake = jsonDecode(
      utf8.decode(
        await _rawGet('http://127.0.0.1:${receiver.port}$lanHandshakePath'),
      ),
    ) as Map<String, dynamic>;
    final salt = handshake['salt'] as String;
    final url = 'http://127.0.0.1:${receiver.port}$lanManifestPath';

    for (var i = 0; i < lanMaxAuthFailures; i++) {
      final wrongKey = await crypto.deriveKey(salt: salt, pin: '00000$i');
      expect(
        await _rawStatus(
          url,
          await lanBuildAuthToken(crypto, wrongKey, lanManifestPath),
        ),
        401,
      );
    }

    final rightKey = await crypto.deriveKey(salt: salt, pin: receiver.pin);
    expect(
      await _rawStatus(
        url,
        await lanBuildAuthToken(crypto, rightKey, lanManifestPath),
      ),
      401,
      reason: '锁死之后连正确配对码也不再放行',
    );
    expect(state, isA<LanReceiveFailed>());
  });

  test('对方已是最新（条目数 0）→ 不上传', () async {
    var posted = false;
    final receiver = buildReceiver(
      applier: (_, _) async {
        posted = true;
        return const SyncReport(elapsed: .zero);
      },
    );
    await receiver.start();
    addTearDown(receiver.stop);

    final sender = LanSender(
      crypto: FakeLanCrypto(),
      http: IoTestHttpClient(),
      archiveBuilder: (_, _) async {
        final file = io.File(p.join(tmp.path, 'empty.zip'));
        await file.writeAsBytes(const [1, 2, 3]);
        return (file.path, 0);
      },
    );
    final result = await sender.send(
      host: '127.0.0.1',
      port: receiver.port,
      pin: receiver.pin,
    );
    expect(result.upToDate, isTrue);
    expect(posted, isFalse);
    expect(io.File(p.join(tmp.path, 'empty.zip')).existsSync(), isFalse);
  });

  test('导入抛错 → 发送方收到 500 与错误信息，接收端进入 failed 状态', () async {
    final receiver = buildReceiver(
      applier: (_, _) async => throw const SyncException('不是有效的 Moodiary 备份文件'),
    );
    await receiver.start();
    addTearDown(receiver.stop);

    final sender = LanSender(
      crypto: FakeLanCrypto(),
      http: IoTestHttpClient(),
      archiveBuilder: (_, _) async {
        final file = io.File(p.join(tmp.path, 'bad.zip'));
        await file.writeAsBytes(const [9, 9, 9]);
        return (file.path, 1);
      },
    );
    await expectLater(
      sender.send(host: '127.0.0.1', port: receiver.port, pin: receiver.pin),
      throwsA(
        isA<SyncException>().having(
          (e) => e.message,
          'message',
          contains('备份文件'),
        ),
      ),
    );
    expect(state, isA<LanReceiveFailed>());
  });
}

Future<Uint8List> _rawGet(String url) async {
  final client = io.HttpClient();
  try {
    final resp = await (await client.getUrl(.parse(url))).close();
    final builder = BytesBuilder(copy: false);
    await for (final chunk in resp) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  } finally {
    client.close(force: true);
  }
}

Future<int> _rawStatus(
  String url,
  String token, {
  String method = 'GET',
  String? proto = '$lanProtoVersion',
}) async {
  final client = io.HttpClient();
  try {
    final req = await client.openUrl(method, .parse(url));
    req.headers.set(lanAuthHeader, token);
    if (proto != null) req.headers.set(lanProtoHeader, proto);
    if (method == 'POST') req.add(const [1, 2, 3]);
    final resp = await req.close();
    await resp.drain<void>();
    return resp.statusCode;
  } finally {
    client.close(force: true);
  }
}
