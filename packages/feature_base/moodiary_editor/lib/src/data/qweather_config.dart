import 'package:moodiary_storage/moodiary_storage.dart';

typedef QweatherCredentials = ({String host, String key});

String normalizeQweatherHost(String? raw) {
  if (raw == null) return '';
  var host = raw.trim();
  if (host.startsWith('https://')) {
    host = host.substring('https://'.length);
  } else if (host.startsWith('http://')) {
    host = host.substring('http://'.length);
  }
  while (host.endsWith('/')) {
    host = host.substring(0, host.length - 1);
  }
  return host.trim();
}

Future<QweatherCredentials?> qweatherCredentials() async {
  final host = normalizeQweatherHost(MoodiaryKVs.qweatherApiHost.get());
  if (host.isEmpty) return null;
  final key = (await MoodiarySecureKVs.qweatherKey.get())?.trim();
  if (key == null || key.isEmpty) return null;
  return (host: host, key: key);
}
