import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_platform/moodiary_platform.dart';

void main() {
  group('NetworkStatus.isUsableLanIPv4', () {
    test('accepts standard private and LAN IPv4 addresses', () {
      expect(
        NetworkStatus.isUsableLanIPv4('10.200.4.174', interfaceName: 'en0'),
        isTrue,
      );
      expect(
        NetworkStatus.isUsableLanIPv4('192.168.1.25', interfaceName: 'wlan0'),
        isTrue,
      );
      expect(
        NetworkStatus.isUsableLanIPv4('172.16.0.10', interfaceName: 'eth0'),
        isTrue,
      );
    });

    test(
      'filters proxy fake-IP 198.18.0.0/15, tunnel interfaces, and link-local',
      () {
        expect(
          NetworkStatus.isUsableLanIPv4('198.18.0.1', interfaceName: 'en0'),
          isFalse,
        );
        expect(
          NetworkStatus.isUsableLanIPv4('198.19.255.12', interfaceName: 'en0'),
          isFalse,
        );
        expect(
          NetworkStatus.isUsableLanIPv4('10.0.0.2', interfaceName: 'utun4'),
          isFalse,
        );
        expect(
          NetworkStatus.isUsableLanIPv4('169.254.10.20', interfaceName: 'en0'),
          isFalse,
        );
        expect(
          NetworkStatus.isUsableLanIPv4('127.0.0.1', interfaceName: 'lo0'),
          isFalse,
        );
        expect(
          NetworkStatus.isUsableLanIPv4('10.0.999.1', interfaceName: 'en0'),
          isFalse,
        );
      },
    );

    test('filters Windows virtual adapters and keeps physical adapters', () {
      for (final name in const [
        'vEthernet (Default Switch)',
        'vEthernet (WSL (Hyper-V firewall))',
        'VMware Network Adapter VMnet8',
        'VirtualBox Host-Only Ethernet Adapter',
        'Hyper-V Virtual Ethernet Adapter',
        'Loopback Pseudo-Interface 1',
        'WireGuard Tunnel',
        'Tailscale',
        'ZeroTier One [a1b2c3]',
        'Npcap Loopback Adapter',
        'Radmin VPN',
        'WSL',
      ]) {
        expect(
          NetworkStatus.isUsableLanIPv4('192.168.56.1', interfaceName: name),
          isFalse,
          reason: name,
        );
      }

      for (final name in const ['Ethernet', 'Wi-Fi', 'WLAN']) {
        expect(
          NetworkStatus.isUsableLanIPv4('192.168.1.42', interfaceName: name),
          isTrue,
          reason: name,
        );
      }
    });
  });
}
