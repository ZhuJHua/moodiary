import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:network_info_plus/network_info_plus.dart';

class NetworkStatus {
  static const _virtualPrefixes = [
    'utun',
    'tun',
    'tap',
    'ppp',
    'ipsec',
    'wg',
    'tailscale',
  ];

  @visibleForTesting
  static bool isUsableLanIPv4(String ip, {String interfaceName = ''}) {
    final lower = interfaceName.toLowerCase();
    if (_virtualPrefixes.any(lower.startsWith)) return false;
    final parts = ip.split('.');
    if (parts.length != 4) return false;
    final a = int.tryParse(parts[0]);
    final b = int.tryParse(parts[1]);
    if (a == null || b == null) return false;
    if (a == 0 || a == 127) return false;
    // Link-local 169.254.0.0/16 and RFC 2544 / proxy fake-IP 198.18.0.0/15.
    if (a == 169 && b == 254) return false;
    if (a == 198 && (b == 18 || b == 19)) return false;
    return true;
  }

  static Stream<List<ConnectivityResult>> get changes =>
      Connectivity().onConnectivityChanged;

  static Stream<bool> get onlineChanges => changes
      .map((r) => r.isNotEmpty && !r.contains(ConnectivityResult.none))
      .distinct();

  static Future<bool> isWifiConnected() async {
    final connectivityResult = await Connectivity().checkConnectivity();
    return connectivityResult.contains(ConnectivityResult.wifi);
  }

  static Future<bool> isNetworkConnected() async {
    final connectivityResult = await Connectivity().checkConnectivity();
    return !connectivityResult.contains(ConnectivityResult.none);
  }

  static Future<List<String>> getLocalIPv4s() async {
    final interfaces = await NetworkInterface.list(type: .IPv4);
    final seen = <String>{};
    return [
      for (final interface in interfaces)
        for (final address in interface.addresses)
          if (isUsableLanIPv4(address.address, interfaceName: interface.name) &&
              seen.add(address.address))
            address.address,
    ];
  }

  static Future<String?> getDeviceIP() async {
    final connectivityResult = await Connectivity().checkConnectivity();
    if (connectivityResult.isEmpty ||
        connectivityResult.contains(ConnectivityResult.none)) {
      return null;
    }
    if (connectivityResult.contains(ConnectivityResult.wifi)) {
      // Android 13+ 权限拦截，getWifiIP() 会返回 null
      final ip = await NetworkInfo().getWifiIP();
      if (ip != null && ip.isNotEmpty) return ip;
    }
    final ips = await getLocalIPv4s();
    return ips.isEmpty ? null : ips.first;
  }
}
