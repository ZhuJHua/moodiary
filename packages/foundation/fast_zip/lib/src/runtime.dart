import 'rust/frb_generated.dart';

abstract final class FastZip {
  static Future<void>? _init;

  // FRB's init must not be called twice, except after a failure.
  static Future<void> ensureInitialized() async {
    if (FastZipLib.instance.initialized) return;
    try {
      await (_init ??= FastZipLib.init());
    } catch (_) {
      _init = null;
      rethrow;
    }
  }
}
