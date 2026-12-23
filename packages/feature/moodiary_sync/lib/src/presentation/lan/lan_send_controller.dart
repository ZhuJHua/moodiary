import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/src/data/lan/lan_discovery.dart';
import 'package:moodiary_sync/src/data/lan/lan_protocol.dart';
import 'package:moodiary_sync/src/data/lan/lan_sender.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/presentation/lan/lan_widgets.dart';

import '../../data/impl/local_archive.dart';
import '../../data/sync_cancellation_token.dart';

class LanSendController extends ChangeNotifier {
  bool _disposed = false;
  String? get savedTarget => MoodiaryKVs.lanSendTarget.get();
  List<LanPeer> peers = const [];
  late final _browser = LanBrowser((peers) {
    if (!_disposed) {
      this.peers = peers;
      notifyListeners();
    }
  });

  bool running = false;
  LanSendProgress? progress;
  String? result;
  String? error;

  void start() => _browser.start();

  @override
  void dispose() {
    _disposed = true;
    _browser.stop();
    super.dispose();
  }

  String peerAddress(LanPeer peer) =>
      peer.port == lanDefaultPort ? peer.host : '${peer.host}:${peer.port}';

  String? progressLabel() {
    final p = progress;
    if (p == null) return null;
    return p.total == null
        ? lanFmtBytes(p.sent)
        : '${lanFmtBytes(p.sent)} / ${lanFmtBytes(p.total!)}';
  }

  bool canSend(String address, String code) =>
      !running && code.length == 6 && address.trim().isNotEmpty;

  Future<String?> send(
    String address,
    String code, {
    required LocalArchive Function() archive,
    required IHttpClient Function() http,
    required VoidCallback? Function() register,
  }) async {
    if (_disposed || !canSend(address, code)) return null;
    final target = address.trim();
    final String host;
    int port = lanDefaultPort;
    final colonIdx = target.lastIndexOf(':');
    if (colonIdx > 0 && !target.contains('::')) {
      host = target.substring(0, colonIdx);
      final parsed = int.tryParse(target.substring(colonIdx + 1));
      if (parsed == null || parsed <= 0 || parsed > 65535) {
        return l10n.sync.lanBadAddress;
      }
      port = parsed;
    } else {
      host = target;
    }
    MoodiaryKVs.lanSendTarget.set(target);

    running = true;
    progress = null;
    result = null;
    error = null;

    notifyListeners();
    VoidCallback? finish;
    try {
      finish = register();
      final local = archive();
      final result =
          await LanSender(
            http: http(),
            archiveBuilder: (remote, password) => local.exportDelta(
              remote: remote,
              zipPassword: password,
              cancellation: SyncCancellationToken(),
            ),
          ).send(
            host: host,
            port: port,
            pin: code,
            onProgress: (p) {
              if (!_disposed) {
                progress = p;
                notifyListeners();
              }
            },
          );

      this.result = result.describe();
    } on SyncException catch (e) {
      error = e.message;
    } catch (e) {
      error = e.toString();
    } finally {
      finish?.call();
      running = false;
      if (!_disposed) notifyListeners();
    }
    return null;
  }
}
