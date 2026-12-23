import 'package:synchronized/synchronized.dart';

final _mediaLock = Lock();

/// Serializes media staging-to-commit windows with cleanup. Not reentrant:
/// never await another owner while holding it.
Future<T> runMediaExclusive<T>(Future<T> Function() body) =>
    _mediaLock.synchronized(body);
