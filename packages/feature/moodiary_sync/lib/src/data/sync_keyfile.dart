import 'dart:convert';
import 'dart:typed_data';

import 'package:moodiary_i18n/moodiary_i18n.dart';

import 'sync.dart';

class UnsupportedCloudVersion extends SyncException {
  UnsupportedCloudVersion() : super(l10n.sync.cloudUpdate);
}

typedef JsonMap = Map<String, dynamic>;

class SyncKeyfile {
  static const currentVersion = 2;
  static final sentinel = utf8.encode('{"version":2,"mode":"plaintext"}');
  final int version;
  final String? keyId;
  final int kdfMemoryKiB, kdfIterations, kdfParallelism;
  final String saltB64, wrappedDekB64;
  final JsonMap? _raw;
  final Uint8List? _original;
  final List<SyncKeyfile> passwords;
  final bool plaintext;
  bool get needsRecovery => version == 2 && !plaintext && passwords.isEmpty;
  const SyncKeyfile({
    this.version = 1,
    this.keyId,
    required this.kdfMemoryKiB,
    required this.kdfIterations,
    required this.kdfParallelism,
    required this.saltB64,
    required this.wrappedDekB64,
    this._raw,
    this._original,
    this.passwords = const [],
    this.plaintext = false,
  });

  static SyncException get _bad => SyncException(l10n.sync.errKeyfileCorrupt);
  static bool _valid(dynamic s, int size) {
    if (s is! String) return false;
    try {
      return base64Decode(s).length == size;
    } on FormatException {
      return false;
    }
  }

  static SyncKeyfile? _password(
    dynamic w, {
    bool legacy = false,
    Uint8List? original,
  }) {
    if (w is! JsonMap || (!legacy && w['type'] != 'password')) return null;
    final k = w['kdf'];
    if (k is! JsonMap ||
        k['alg'] != 'argon2id' ||
        (!legacy || k.containsKey('v')) && k['v'] != 19) {
      return null;
    }
    final m = k['mKiB'], t = k['t'], p = k['p'];
    if (m is! int ||
        p is! int ||
        t is! int ||
        p < 1 ||
        p > 4 ||
        t < 1 ||
        t > 8 ||
        m < 8 * p ||
        m > 131072 ||
        !_valid(w['salt'], 16) ||
        !_valid(w['wrapped'], 60)) {
      return null;
    }
    return SyncKeyfile(
      kdfMemoryKiB: m,
      kdfIterations: t,
      kdfParallelism: p,
      saltB64: w['salt'] as String,
      wrappedDekB64: w['wrapped'] as String,
      raw: w,
      original: original,
    );
  }

  factory SyncKeyfile.fromJson(JsonMap json) => _parse(json);

  static SyncKeyfile _parse(JsonMap json, {Uint8List? original}) {
    final v = json['version'];
    if (v is! int || v < 1) throw _bad;
    if (v > 2) throw UnsupportedCloudVersion();
    if (v == 1) {
      return _password(json, legacy: true, original: original) ?? (throw _bad);
    }
    final plain = json['mode'] == 'plaintext';
    if (!plain && json['mode'] != 'encrypted') throw UnsupportedCloudVersion();
    final ws = plain ? [] : json['wrappers'];
    if (ws is! List || ws.length > 8 || !plain && !_valid(json['keyId'], 16)) {
      throw _bad;
    }
    final passwords = ws.map((w) => _password(w)).nonNulls.toList();
    final w = passwords.firstOrNull;
    return SyncKeyfile(
      version: 2,
      keyId: plain ? null : json['keyId'] as String,
      plaintext: plain,
      raw: json,
      original: original,
      passwords: passwords,
      kdfMemoryKiB: w?.kdfMemoryKiB ?? 0,
      kdfIterations: w?.kdfIterations ?? 0,
      kdfParallelism: w?.kdfParallelism ?? 0,
      saltB64: w?.saltB64 ?? '',
      wrappedDekB64: w?.wrappedDekB64 ?? '',
    );
  }

  static SyncKeyfile fromBytes(Uint8List bytes) {
    if (bytes.length > 65536) throw _bad;
    try {
      final obj = jsonDecode(utf8.decode(bytes));
      if (obj is! JsonMap) throw _bad;
      return _parse(obj, original: bytes);
    } on FormatException {
      throw _bad;
    }
  }

  JsonMap toJson() =>
      _raw ??
      {
        'version': version,
        'kdf': {
          'alg': 'argon2id',
          'mKiB': kdfMemoryKiB,
          't': kdfIterations,
          'p': kdfParallelism,
        },
        'salt': saltB64,
        'wrapped': wrappedDekB64,
      };
  Uint8List toBytes() {
    final b = _original ?? utf8.encode(jsonEncode(toJson()));
    if (b.length > 65536) throw _bad;
    return b;
  }

  SyncKeyfile upgrade(String id) {
    if (version == 2) {
      if (keyId != id) throw SyncKeyConflictException(l10n.sync.errKeyConflict);
      return this;
    }
    final w = Map.of(toJson())..remove('version');
    return SyncKeyfile.fromJson({
      'version': 2,
      'mode': 'encrypted',
      'keyId': id,
      'wrappers': <dynamic>[
        {
          ...w,
          'type': 'password',
          'kdf': {...w['kdf'] as JsonMap, 'v': 19},
        },
      ],
    });
  }

  SyncKeyfile replacePassword(SyncKeyfile replacement) {
    if (keyId != replacement.keyId) {
      throw SyncKeyConflictException(l10n.sync.errKeyConflict);
    }
    final raw = toJson();
    final previous = passwords.firstOrNull?.toJson();
    final fresh = replacement.passwords.first.toJson();
    return SyncKeyfile.fromJson({
      ...raw,
      'wrappers': [
        {
          ...?previous,
          ...fresh,
          'kdf': {...?previous?['kdf'] as JsonMap?, ...fresh['kdf'] as JsonMap},
        },
        for (final w in raw['wrappers'] as List)
          if (_password(w) == null) w,
      ],
    });
  }
}
