import 'rust/frb_generated.dart';

abstract final class FastImageRuntime {
  static String? _imageDir;
  static String? _thumbDir;
  static void Function(String message) _log = (_) {};

  // init() loads the library; configure() must follow before any use.
  static Future<void> init() => FastImageLib.init();

  static void configure({
    required String imageDir,
    required String thumbDir,
    void Function(String message)? log,
  }) {
    _imageDir = imageDir;
    _thumbDir = thumbDir;
    if (log != null) _log = log;
  }

  static String get imageDir =>
      _imageDir ?? (throw StateError('FastImageRuntime.configure 还没调用'));

  static String get thumbDir =>
      _thumbDir ?? (throw StateError('FastImageRuntime.configure 还没调用'));

  static void log(String message) => _log(message);
}
