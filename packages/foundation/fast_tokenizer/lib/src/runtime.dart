import 'rust/frb_generated.dart';

abstract final class FastTokenizer {
  static Future<void>? _init;

  // FRB's init must not be called twice, except after a failure.
  static Future<void> ensureInitialized() async {
    if (FastTokenizerLib.instance.initialized) return;
    try {
      await (_init ??= FastTokenizerLib.init());
    } catch (_) {
      _init = null;
      rethrow;
    }
  }
}
