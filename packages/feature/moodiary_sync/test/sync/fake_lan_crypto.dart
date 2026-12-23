import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:moodiary_sync/src/data/lan/lan_protocol.dart';

final class FakeLanCrypto implements LanCrypto {
  @override
  Future<List<int>> deriveKey({
    required String salt,
    required String pin,
  }) async => utf8.encode('$salt|$pin');

  @override
  Future<Uint8List> encrypt(List<int> key, List<int> plain) async =>
      .fromList([...key, ...plain]);

  @override
  Future<Uint8List> decrypt(List<int> key, List<int> cipher) async {
    if (cipher.length < key.length ||
        !listEquals(cipher.sublist(0, key.length), key)) {
      throw Exception('密钥不匹配');
    }
    return .fromList(cipher.sublist(key.length));
  }
}
