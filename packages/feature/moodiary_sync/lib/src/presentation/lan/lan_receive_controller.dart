import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_sync/src/data/lan/lan_discovery.dart';
import 'package:moodiary_sync/src/data/lan/lan_protocol.dart';
import 'package:moodiary_sync/src/data/lan/lan_receiver.dart';
import 'package:moodiary_sync/src/presentation/lan/lan_widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../data/sync_cancellation_token.dart';
import '../../data/sync_data_providers.dart';

part 'lan_receive_controller.g.dart';

typedef LanReceiverFactory = LanReceiverService Function(
  ValueChanged<LanReceiveState> onState,
);

@riverpod
LanReceiverFactory lanReceiverFactory(Ref ref) {
  final archive = ref.watch(localArchiveProvider);
  final createServer = ref.watch(httpServerFactoryProvider);
  return (onState) => LanReceiverService(
    createServer: createServer,
    manifestBuilder: archive.buildLocalManifest,
    archiveApplier: (path, password) => archive.import(
      path,
      password: password,
      cancellation: SyncCancellationToken(),
    ),
    onState: onState,
  );
}

class LanReceiveController extends ChangeNotifier {
  LanReceiveController(LanReceiverFactory createReceiver, this.register) {
    _service = createReceiver(_onState);
  }
  final VoidCallback? Function(String? Function()) register;
  bool _disposed = false;
  String get pin => _service.pin;
  LanReceiveState state = const LanReceiveWaiting();
  late final LanReceiverService _service;

  final LanAdvertiser _advertiser = LanAdvertiser();
  List<String> addresses = const [];
  String? startError;
  bool ready = false;
  VoidCallback? _finish;

  String? _progress() => switch (state) {
    LanReceiveReceiving(:final received, :final total) =>
      total == null
          ? lanFmtBytes(received)
          : '${lanFmtBytes(received)} / ${lanFmtBytes(total)}',
    _ => null,
  };

  void _finishTransfer() {
    _finish?.call();
    _finish = null;
  }

  void _onState(LanReceiveState next) {
    if (_disposed) return;
    state = next;
    if (next is LanReceiveReceiving || next is LanReceiveImporting) {
      _finish ??= register(_progress);
    } else if (!_service.importing) {
      _finishTransfer();
    }
    notifyListeners();
  }

  Future<void> start() async {
    try {
      await _service.start();
      if (_disposed) {
        await _service.stop();
        return;
      }
      await _advertiser.start(port: _service.port, version: _service.version);
      if (_disposed) {
        await _advertiser.stop();
        return;
      }
      final ips = await NetworkStatus.getLocalIPv4s();
      if (_disposed) return;

      ready = true;
      addresses = [
        for (final ip in ips)
          _service.port == lanDefaultPort ? ip : '$ip:${_service.port}',
      ];
      notifyListeners();
    } catch (e) {
      if (_disposed) return;
      startError = l10n.sync.lanStartFailed(error: '$e');
      notifyListeners();
    }
  }

  Future<void> _stop() async {
    try {
      await _service.stop();
    } finally {
      await _service.waitForImport();
      _finishTransfer();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _advertiser.stop();
    _stop();
    super.dispose();
  }
}
