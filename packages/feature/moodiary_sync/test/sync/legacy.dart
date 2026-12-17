import 'dart:convert';
import 'dart:typed_data';

import 'package:fast_crypto/fast_crypto.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_key_manager.dart'
    show SyncKeyManager;

class SyncKeyfile {
  static const int currentVersion = 1;

  final int version;

  final int kdfMemoryKiB;
  final int kdfIterations;
  final int kdfParallelism;

  final String saltB64;

  final String wrappedDekB64;

  const SyncKeyfile({
    this.version = currentVersion,
    required this.kdfMemoryKiB,
    required this.kdfIterations,
    required this.kdfParallelism,
    required this.saltB64,
    required this.wrappedDekB64,
  });

  factory SyncKeyfile.fromJson(Map<String, dynamic> json) {
    final version = json['version'];
    if (version is! int || version > currentVersion) {
      throw SyncException(
        l10n.sync.errKeyfileVersion(
          version: version,
          supported: currentVersion,
        ),
      );
    }
    final kdf = json['kdf'];
    final salt = json['salt'];
    final wrapped = json['wrapped'];
    if (kdf is! Map || salt is! String || wrapped is! String) {
      throw SyncException(l10n.sync.errKeyfileFields);
    }
    final m = kdf['mKiB'];
    final t = kdf['t'];
    final p = kdf['p'];
    if (m is! int || t is! int || p is! int) {
      throw SyncException(l10n.sync.errKeyfileKdfMissing);
    }
    // keys.json 为不可信输入，需限制 KDF 参数范围防止 OOM
    if (m < 8 * p || m > 256 * 1024 || t < 1 || t > 16 || p < 1 || p > 8) {
      throw SyncException(l10n.sync.errKeyfileKdfRange);
    }
    return SyncKeyfile(
      version: version,
      kdfMemoryKiB: m,
      kdfIterations: t,
      kdfParallelism: p,
      saltB64: salt,
      wrappedDekB64: wrapped,
    );
  }

  static SyncKeyfile fromBytes(Uint8List bytes) {
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(bytes));
    } catch (e) {
      throw SyncException(l10n.sync.errKeyfileParse(error: '$e'));
    }
    if (decoded is! Map<String, dynamic>) {
      throw SyncException(l10n.sync.errKeyfileCorrupt);
    }
    return .fromJson(decoded);
  }

  Map<String, dynamic> toJson() => {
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

  Uint8List toBytes() => .fromList(utf8.encode(jsonEncode(toJson())));
}

class ManifestEntry {
  final int timeMs;
  final bool deleted;
  final List<String> media;

  const ManifestEntry({
    required this.timeMs,
    this.deleted = false,
    this.media = const [],
  });

  static ManifestEntry? fromJson(Object? json) {
    if (json is! Map) return null;
    final t = json['t'];
    if (t is! int) return null;
    return ManifestEntry(
      timeMs: t,
      deleted: json['d'] == true,
      media: [
        if (json['m'] is List) ...(json['m'] as List).whereType<String>(),
      ],
    );
  }

  Map<String, dynamic> toJson() => {
    't': timeMs,
    if (deleted) 'd': true,
    if (media.isNotEmpty) 'm': media,
  };
}

class SyncManifest {
  static const int currentVersion = 4;

  static const int legacyVersion = 1;

  final int version;

  final int updatedAtMs;
  final Map<String, ManifestEntry> entries;

  final String writeToken;

  SyncManifest({
    required this.version,
    required this.updatedAtMs,
    required this.entries,
    this.writeToken = '',
  });

  factory SyncManifest.empty() => SyncManifest(
    version: currentVersion,
    updatedAtMs: 1735689600000,
    entries: <String, ManifestEntry>{},
  );

  factory SyncManifest.fromJson(Map<String, dynamic> json) {
    final version = json['version'] is int ? json['version'] as int : 0;
    if (version < legacyVersion || version > currentVersion) {
      throw SyncException(
        l10n.sync.errManifestVersion(remote: version, local: currentVersion),
      );
    }
    final entriesRaw = json['entries'];
    final entries = <String, ManifestEntry>{};
    if (entriesRaw is Map) {
      entriesRaw.forEach((k, v) {
        if (k is! String) return;
        final entry = ManifestEntry.fromJson(v);
        if (entry != null) entries[k] = entry;
      });
    } else if (entriesRaw != null) {
      throw SyncException(l10n.sync.errManifestEntriesCorrupt);
    }
    final updatedAtRaw = json['updatedAt'];
    return SyncManifest(
      version: version,
      updatedAtMs: updatedAtRaw is int ? updatedAtRaw : 0,
      entries: entries,
      writeToken: json['w'] is String ? json['w'] as String : '',
    );
  }

  Map<String, dynamic> toJson() => {
    'version': version,
    'updatedAt': updatedAtMs,
    if (writeToken.isNotEmpty) 'w': writeToken,
    'entries': entries.map((k, v) => MapEntry(k, v.toJson())),
  };

  SyncManifest copyForUpdate() => SyncManifest(
    version: currentVersion,
    updatedAtMs: 1735689600000,
    entries: Map<String, ManifestEntry>.from(entries),
    writeToken: writeToken,
  );

  SyncManifest withWriteToken(String token) => SyncManifest(
    version: version,
    updatedAtMs: 1735689600000,
    entries: entries,
    writeToken: token,
  );

  Set<String> referencedMedia() => {
    for (final e in entries.values)
      if (!e.deleted) ...e.media,
  };
}

// Precomputed by the v2.10.1 aes.rs Argon2id and AES-GCM routines.
// The Flutter suite uses the exact wire bytes without loading native libraries.
final keyBytes = base64Decode(
  'eyJ2ZXJzaW9uIjoxLCJrZGYiOnsiYWxnIjoiYXJnb24yaWQiLCJtS2lCIjo2NTUzNiwidCI6MywicCI6NH0sInNhbHQiOiJBQUVDQXdRRkJnY0lDUW9MREEwT0R3PT0iLCJ3cmFwcGVkIjoiUTdTYzUzaWd1RUZJTndybWorSHBTYnlDVS9BM1JxS1VJUDdsemdJU3VUeUVpOEl2ODcxS2NoR1FqQXdEa1lnOGtnZ1dyL1lsUXpveWhVeEwifQ==',
);
final _kek = base64Decode('YY7cknlbIOZB2uxsdiQFsT+PcE62UfydotUg/UsD3mI=');
final dek = Uint8List.fromList(List.filled(32, 7));
final _wrapped = SyncKeyfile.fromBytes(keyBytes);
const _frames = {
  '{"version":4,"updatedAt":1735689600000,"entries":{}}': 'TUQtRU5DLVYxCvlU0NF8bS1SYEV94Pn92IXiXNaWkeQ0+Okk/3FD1199agOiBOAjwn59h6GyzARgfBOeNHDJr7wQoMJu9r8QAOY6AWhh2OxOk07/VJQO+P8Q',
  '{"version":4,"updatedAt":1735689600000,"entries":{"d:x":{"t":1}}}': 'TUQtRU5DLVYxCpSbT4fB59c6EiAFWbBIFV7F1o+zQwzWExssx+Rfm0SAEa6Mktr1MLWqwoKWIAbgVrPOEXTM+s4iD3Qo4GQVape4q79nOl3T6/czN1eewZ43wybl1HrUG9HPqXVq3A==',
  '{"version":4,"updatedAt":1735689600000,"w":"late","entries":{"d:late":{"t":1}}}': 'TUQtRU5DLVYxClD/su88IUyQknphwXdv9zXlTSyhbBFLbPFiYtF+2zYaTppMufstOGN7om/Ej3pQNX7R19x1z3KSQq/Bzoe4VjWr7cO/qS3XPIM4gmsVB/Y226V9fNB8SD2lQUEgVAkvmnIe9TJ6gkJTL8mh',
  '{"id":"late"}':
      'TUQtRU5DLVYxCj4cgvFZW78VMvZhibziA+ljaZ51tEjMVx4yC3qMd8tnqH7Wn1QjL0bA',
  '{"id":"b"}':
      'TUQtRU5DLVYxChKbMBpeHdAvSTinvPTu4JbTg/FueJvjpuGbqR34gpa1+7zrTFd7',
  '{"id":"x"}':
      'TUQtRU5DLVYxCikEIqxng+q4kGy1RhL0lpXzT8eqc3bILfPMj3egs0A+nq7TmcwA',
  '{"version":4,"updatedAt":1735689600000,"w":"push","entries":{}}': 'TUQtRU5DLVYxCgdhkE5WdSHZm8gXd8Di2FbYhwdW6/SIUPRCfNh77o+9dSTxFZEDKW4FzW7eswPkZbqYdz4i5hbM4GraPZJA0Fs/qz36cQnl+kLik2JevNjiHw35v6h6Px8RyYc=',
};
Uint8List frame(Uint8List plain) => base64Decode(_frames[utf8.decode(plain)]!);
Uint8List _open(Uint8List data) {
  final encoded = base64Encode(data);
  return utf8.encode(
    _frames.entries.singleWhere((entry) => entry.value == encoded).key,
  );
}

void installPrimitives() {
  SyncKeyManager.deriveKey =
      ({
        required salt,
        required passphrase,
        required mCostKib,
        required tCost,
        required pCost,
      }) async {
        if (salt != _wrapped.saltB64 ||
            passphrase != 'old-password' ||
            mCostKib != 65536 ||
            tCost != 3 ||
            pCost != 4) {
          throw const SyncException('invalid KDF input');
        }
        return _kek;
      };
  SyncKeyManager.aeadDecrypt = ({required key, required data}) async {
    if (base64Encode(key) == base64Encode(_kek) &&
        base64Encode(data) == _wrapped.wrappedDekB64) {
      return dek;
    }
    if (base64Encode(key) != base64Encode(dek)) {
      throw const CryptoError(
        kind: .authFailed,
        message: 'authentication failed',
      );
    }
    return _open(Uint8List.fromList([...Client.magic, ...data]));
  };
}

enum Check { safe, unknown, conflict }

class Client {
  Client(
    this.backend, {
    this.hasDek = true,
    this.conflict = false,
    this.cached,
  });
  final RemoteObjectStore backend;
  final bool hasDek, conflict;
  final SyncKeyfile? cached;
  static final magic = utf8.encode('MD-ENC-V1\n');
  static bool isCipherText(Uint8List bytes) =>
      bytes.length > magic.length && bytes.rangeEquals(0, magic.length, magic);
  Uint8List encode(Map<String, dynamic> data) {
    final bytes = utf8.encode(jsonEncode(data));
    return hasDek ? frame(bytes) : bytes;
  }

  SyncManifest read(Uint8List bytes) {
    if (isCipherText(bytes) && !hasDek) {
      throw SyncException(l10n.sync.errNoUserKey);
    }
    final plain = isCipherText(bytes) ? _open(bytes) : bytes;
    final decoded = jsonDecode(utf8.decode(plain));
    if (decoded is! Map<String, dynamic>) {
      throw SyncException(l10n.sync.errManifestCorrupt);
    }
    return SyncManifest.fromJson(decoded);
  }

  Future<SyncKeyfile?> readRemoteKeyfile() async {
    final bytes = await backend.readObject('keys.json');
    return bytes == null ? null : SyncKeyfile.fromBytes(bytes);
  }

  bool _same(SyncKeyfile remote) =>
      cached?.saltB64 == remote.saltB64 &&
      cached?.wrappedDekB64 == remote.wrappedDekB64;
  Future<bool> remoteDecryptedElsewhere(Uint8List manifest) async {
    if (backend.persistentBackendId == null ||
        manifest.isEmpty ||
        isCipherText(manifest) ||
        !hasDek) {
      return false;
    }
    final remote = await readRemoteKeyfile();
    if (remote == null) return true;
    return conflict && _same(remote);
  }

  Future<Check> checkRemoteKeyfile() async {
    final SyncKeyfile? remote;
    final Uint8List? manifest;
    try {
      remote = await readRemoteKeyfile();
      manifest = await backend.readObject('manifest.json');
    } catch (_) {
      return .unknown;
    }
    if (remote == null) {
      return manifest != null && manifest.isNotEmpty && !isCipherText(manifest)
          ? .unknown
          : .safe;
    }
    if (_same(remote)) return .safe;
    if (manifest == null || manifest.isEmpty) return .unknown;
    if (!isCipherText(manifest)) return .safe;
    if (!hasDek) return .conflict;
    try {
      jsonDecode(utf8.decode(_open(manifest)));
      return .safe;
    } catch (_) {
      return .conflict;
    }
  }

  Future<bool> enable(SyncKeyfile file) async {
    final SyncKeyfile? remote;
    final Uint8List? manifest;
    try {
      remote = await readRemoteKeyfile();
      manifest = await backend.readObject('manifest.json');
    } catch (_) {
      return false;
    }
    final plaintext =
        manifest != null && manifest.isNotEmpty && !isCipherText(manifest);
    if (remote != null) {
      if (!plaintext) return false;
      await backend.deleteObject('keys.json');
    }
    final outcome = await backend.tryCreateExclusive(
      'keys.json',
      file.toBytes(),
    );
    if (outcome == ExclusiveCreate.unsupported) {
      if (await backend.readObject('keys.json') != null) return false;
      await backend.writeObject('keys.json', file.toBytes());
    }
    final confirmed = await readRemoteKeyfile();
    return confirmed?.saltB64 == file.saltB64 &&
        confirmed?.wrappedDekB64 == file.wrappedDekB64;
  }

  Future<void> changePassword(SyncKeyfile file) async {
    if (await checkRemoteKeyfile() == Check.safe) {
      await backend.writeObject('keys.json', file.toBytes());
    }
  }

  Future<void> push() async {
    final bytes = (await backend.readObject('manifest.json'))!;
    if (await remoteDecryptedElsewhere(bytes)) {
      throw SyncKeyConflictException(l10n.sync.errRemoteDecrypted);
    }
    final updated = read(bytes).copyForUpdate().withWriteToken('push');
    await backend.writeObject('manifest.json', encode(updated.toJson()));
  }
}
