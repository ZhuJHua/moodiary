import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

abstract final class RecoveryKey {
  static const _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
  static List<int> _check(List<int> dek) => sha256
      .convert([...utf8.encode('moodiary-recovery-key/v1'), ...dek])
      .bytes
      .sublist(0, 2);
  static String encode(List<int> dek) {
    if (dek.length != 32) throw const FormatException();
    final bits =
        '${[...dek, ..._check(dek)].map((b) => b.toRadixString(2).padLeft(8, '0')).join()}000';
    final out = StringBuffer('MDK1');
    for (var i = 0; i < bits.length; i += 5) {
      if (i % 20 == 0) out.write('-');
      out.write(_alphabet[int.parse(bits.substring(i, i + 5), radix: 2)]);
    }
    return out.toString();
  }

  static Uint8List decode(String input) {
    final key = input.replaceAll(RegExp('[ -]'), '').toUpperCase();
    if (key.length != 59 || !key.startsWith('MDK1')) {
      throw const FormatException();
    }
    final bits = key
        .substring(4)
        .replaceAll(RegExp('[IL]'), '1')
        .replaceAll('O', '0')
        .split('')
        .map((c) {
          final value = _alphabet.indexOf(c);
          if (value < 0) throw const FormatException();
          return value.toRadixString(2).padLeft(5, '0');
        })
        .join();
    final bytes = Uint8List.fromList(
      List.generate(
        34,
        (i) => int.parse(bits.substring(i * 8, i * 8 + 8), radix: 2),
      ),
    );
    final dek = bytes.sublist(0, 32);
    final check = _check(dek);
    if (!bits.endsWith('000') ||
        check.first != bytes[32] ||
        check.last != bytes[33]) {
      throw const FormatException();
    }
    return dek;
  }
}
