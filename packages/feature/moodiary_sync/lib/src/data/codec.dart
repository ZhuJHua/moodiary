import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:fast_crypto/fast_crypto.dart' as crypto;
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_key_manager.dart';

class SyncCipher {
  static const String magic = 'MD-ENC-V1\n';

  static const magicV2 = 'MD-ENC-V2\n';
  @visibleForTesting
  static var seal = crypto.SyncFrame.seal;
  @visibleForTesting
  static var open = crypto.SyncFrame.open;
  @visibleForTesting
  static var sealFile = crypto.SyncFrame.sealFile;
  @visibleForTesting
  static var openFile = crypto.SyncFrame.openFile;
  final List<int>? aesKey;

  const SyncCipher.withKey(this.aesKey);

  static const SyncCipher plaintext = .withKey(null);

  static Future<SyncCipher> current() => SyncKeyManager.currentCipher();

  bool get encrypted => aesKey != null;

  static const int isolateThresholdBytes = 64 * 1024;

  Future<Uint8List> encode(String path, Object value) async {
    final plain = await _encodeJson(value);
    if (!encrypted) return plain;
    return encryptBytes(path, plain);
  }

  Future<dynamic> decode(String path, Uint8List bytes) async {
    final plain = await decryptBytes(path, bytes);
    try {
      if (plain.length < isolateThresholdBytes) {
        return jsonDecode(utf8.decode(plain));
      }
      return await Isolate.run(() => jsonDecode(utf8.decode(plain)));
    } catch (e) {
      throw SyncException(l10n.sync.errBackupParse(error: '$e'));
    }
  }

  static Future<Uint8List> _encodeJson(Object value) async {
    final entries = value is Map ? value['entries'] : null;
    if (entries is Map && entries.length > 512) {
      return Isolate.run(() => utf8.encode(jsonEncode(value)));
    }
    return utf8.encode(jsonEncode(value));
  }

  Future<Uint8List> encryptBytes(String path, Uint8List bytes) async =>
      encrypted ? seal(aesKey!, path, bytes) : bytes;
  Future<Uint8List> decryptBytes(String path, Uint8List bytes) async {
    if (encrypted) return open(aesKey!, path, bytes);
    if (isCipherText(bytes)) throw SyncException(l10n.sync.errNoUserKey);
    return bytes;
  }

  Future<void> encryptFileTo(String path, String src, String dst) async {
    if (encrypted) return sealFile(aesKey!, path, src, dst);
    await File(src).copy(dst);
  }

  Future<void> decryptFileTo(String path, String src, String dst) async {
    if (encrypted) return openFile(aesKey!, path, src, dst);
    if (isCipherText(await head(src))) {
      throw SyncException(l10n.sync.errNoUserKey);
    }
    await File(src).copy(dst);
  }

  static Future<Uint8List> head(String path) async {
    final f = await File(path).open();
    try {
      return await f.read(magic.length);
    } finally {
      await f.close();
    }
  }

  static bool isV1(Uint8List bytes) =>
      bytes.length >= magic.length &&
      bytes.rangeEquals(0, magic.length, utf8.encode(magic));
  static bool isV2(Uint8List bytes) =>
      bytes.length >= magicV2.length &&
      bytes.rangeEquals(0, magicV2.length, utf8.encode(magicV2));
  static bool isCipherText(Uint8List bytes) => isV1(bytes) || isV2(bytes);
}
