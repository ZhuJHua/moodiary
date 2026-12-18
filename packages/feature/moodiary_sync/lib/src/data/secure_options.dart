part of 'sync_data_providers.dart';

enum OptionStatus { unset, valid, corrupt, failed }

String destinationId(SyncProviderType type, List<String> options) {
  final ssl = options.length < 6 || options[5] != '0';
  final raw = options.first.replaceFirst(RegExp(r'/+$'), '');
  final endpoint = Uri.parse(
    raw.contains('://') ? raw : "${ssl ? 'https' : 'http'}://$raw",
  ).replace(userInfo: '').toString();
  final fields = type == SyncProviderType.webdav
      ? [endpoint, options[1]]
      : [endpoint, ssl, options[4], options[2]];
  return '${type.value}:${sha256.convert(utf8.encode(jsonEncode(fields))).toString().substring(0, 16)}';
}

class SecureOptions {
  SecureOptions(this._key, this._storage);

  final ISecureKVStorage _storage;

  final MoodiarySecureKVs _key;

  SyncProviderType get type => _key == MoodiarySecureKVs.webDavOption
      ? SyncProviderType.webdav
      : SyncProviderType.s3;
  String? id;
  List<String>? _cached;
  Future<({OptionStatus status, List<String> values})> read() async {
    if (_cached case final cached?) {
      return (status: OptionStatus.valid, values: cached);
    }
    final String? raw;
    try {
      raw = await _storage.get(_key.name);
    } catch (e, s) {
      logger.e('sync options read failed', error: e, stackTrace: s);
      return (status: OptionStatus.failed, values: const <String>[]);
    }
    if (raw == null || raw.isEmpty) {
      id = null;
      SyncKeyManager.migrate(type.value, null);
      return (status: OptionStatus.unset, values: const <String>[]);
    }
    try {
      final values = List<String>.unmodifiable(jsonDecode(raw) as List);
      final endpoint = Uri.parse(
        values.first.contains('://') ? values.first : 'https://${values.first}',
      );
      if (endpoint.host.isEmpty ||
          !{'https', 'http'}.contains(endpoint.scheme)) {
        throw const FormatException();
      }
      final required = type == SyncProviderType.s3 ? [0, 2, 3, 4] : [0, 1];
      if (required.any((i) => values[i].isEmpty)) throw const FormatException();
      id = destinationId(type, values);
      SyncKeyManager.migrate(type.value, id);
      _cached = values;
      return (status: OptionStatus.valid, values: values);
    } catch (_) {
      return (status: OptionStatus.corrupt, values: const <String>[]);
    }
  }

  Future<List<String>> values() async => (await read()).values;
  Future<void> _save(List<String> options) =>
      _storage.set(_key.name, jsonEncode(options));

  Future<void> _clear() => _storage.remove(_key.name);
}
