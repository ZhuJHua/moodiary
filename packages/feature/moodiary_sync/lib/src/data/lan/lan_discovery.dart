import 'dart:async';

import 'package:bonsoir/bonsoir.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_sync/src/data/lan/lan_protocol.dart';

// Must be in NSBonjourServices, or iOS silently finds nothing.
const String lanServiceType = '_moodiary._tcp';

class LanAdvertiser {
  BonsoirBroadcast? _broadcast;

  Future<void> start({required int port, required String version}) async {
    if (_broadcast != null) return;
    try {
      final broadcast = BonsoirBroadcast(
        service: BonsoirService(
          name: 'Moodiary · ${await AppInfo.getDeviceName()}',
          type: lanServiceType,
          port: port,
          attributes: lanTxtRecord(version),
        ),
      );
      _broadcast = broadcast;
      await broadcast.initialize();
      await broadcast.start();
    } catch (_) {
      _broadcast = null;
    }
  }

  Future<void> stop() async {
    final broadcast = _broadcast;
    _broadcast = null;
    if (broadcast != null) {
      try {
        await broadcast.stop();
      } catch (_) {}
    }
  }
}

class LanPeer {
  final String name;
  final String host;
  final int port;

  final int? proto;

  final String? version;

  const LanPeer({
    required this.name,
    required this.host,
    required this.port,
    this.proto,
    this.version,
  });

  bool get compatible => proto == null || proto == lanProtoVersion;
}

class LanBrowser {
  BonsoirDiscovery? _discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? _subscription;

  final Map<String, LanPeer> _found = {};

  LanBrowser(this._onPeers);

  final void Function(List<LanPeer>) _onPeers;

  Future<void> start() async {
    if (_discovery != null) return;
    try {
      final discovery = BonsoirDiscovery(type: lanServiceType);
      _discovery = discovery;
      await discovery.initialize();
      if (!identical(discovery, _discovery)) return;
      // Subscribe before start, or services already on the network are missed.
      _subscription = discovery.eventStream?.listen(_onEvent);
      await discovery.start();
    } catch (_) {
      _discovery = null;
    }
  }

  void _onEvent(BonsoirDiscoveryEvent event) {
    if (_discovery == null) return;
    switch (event) {
      // A found event has only the name; hostAddresses needs a resolve.
      case BonsoirDiscoveryServiceFoundEvent(:final service):
        final resolver = _discovery?.serviceResolver;
        if (resolver != null) {
          unawaited(
            Future.sync(() => service.resolve(resolver)).catchError((_) {}),
          );
        }
      case BonsoirDiscoveryServiceResolvedEvent(:final service) ||
          BonsoirDiscoveryServiceUpdatedEvent(:final service):
        if (_hostOf(service) case final String host) {
          _found[service.name] = LanPeer(
            name: service.name,
            host: host,
            port: service.port,
            proto: int.tryParse(service.attributes['proto'] ?? ''),
            version: service.attributes['ver'],
          );
          _publish();
        }
      case BonsoirDiscoveryServiceLostEvent(:final service):
        if (_found.remove(service.name) != null) _publish();
      default:
        break;
    }
  }

  void _publish() => _onPeers(List.unmodifiable(_found.values));

  // Android can't resolve .local names; use a numeric address, IPv4 first.
  static String? _hostOf(BonsoirService service) {
    final addresses = service.hostAddresses;
    if (addresses.isEmpty) return null;
    for (final address in addresses) {
      if (!address.contains(':')) return address;
    }
    return null;
  }

  Future<void> stop() async {
    final discovery = _discovery;
    final subscription = _subscription;
    _discovery = null;
    _subscription = null;
    _found.clear();
    await subscription?.cancel();
    if (discovery != null) {
      try {
        await discovery.stop();
      } catch (_) {}
    }
  }
}
