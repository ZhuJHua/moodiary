import 'rust/frb_generated.dart';

abstract final class FastLlama {
  static Future<void>? _init;

  // FRB's init must not be called twice, except after a failure.
  static Future<void> ensureInitialized() async {
    if (FastLlamaLib.instance.initialized) return;
    try {
      await (_init ??= FastLlamaLib.init());
    } catch (_) {
      _init = null;
      rethrow;
    }
  }
}
