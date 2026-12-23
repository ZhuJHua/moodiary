import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_semantic/moodiary_semantic.dart';

void installAppErrorHandlers() {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    logger.e(
      'Flutter error',
      error: details.exception,
      stackTrace: details.stack,
    );
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    logger.f('Error', error: error, stackTrace: stack);
    return true;
  };
}

/// Release the deferred frame once, including when startup settled before mount.
class AppStartupFrame extends ConsumerStatefulWidget {
  const AppStartupFrame({
    super.key,
    required this.startup,
    required this.syncWatcher,
    required this.onFirstFrameReady,
    required this.errorBuilder,
    required this.child,
  });

  final ProviderListenable<AsyncValue<void>> startup;
  final ProviderListenable<Object> syncWatcher;
  final VoidCallback? onFirstFrameReady;
  final Widget Function(Object, StackTrace) errorBuilder;
  final Widget child;

  @override
  ConsumerState<AppStartupFrame> createState() => _AppStartupFrameState();
}

class _AppStartupFrameState extends ConsumerState<AppStartupFrame> {
  bool _released = false;

  void _release(AsyncValue<void> value) {
    if (_released || value.isLoading) return;
    _released = true;
    final ready = widget.onFirstFrameReady;
    if (ready != null) Future<void>.microtask(ready);
  }

  @override
  Widget build(BuildContext context) {
    // Hidden windows may never schedule a rebuild when startup completes.
    ref.listen(widget.startup, (_, next) => _release(next));
    final startup = ref.watch(widget.startup);
    _release(startup);
    if (startup.isLoading) return const SizedBox.expand();
    if (startup case AsyncError(:final error, :final stackTrace)) {
      return widget.errorBuilder(error, stackTrace);
    }
    ref.watch(widget.syncWatcher);
    ref.watch(embedQueueWatcherProvider);
    return widget.child;
  }
}
