import 'rust/frb_generated.dart';

abstract final class FastCrypto {
  static Future<void>? _init;

  // FRB's init must not be called twice.
  static Future<void> ensureInitialized() async {
    if (FastCryptoLib.instance.initialized) return;
    try {
      await (_init ??= FastCryptoLib.init());
    } catch (_) {
      _init = null;
      rethrow;
    }
  }
}
