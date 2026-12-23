import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

class AppLockObserver extends ConsumerStatefulWidget {
  final GoRouter router;
  final Widget child;

  const AppLockObserver({super.key, required this.router, required this.child});

  @override
  ConsumerState<AppLockObserver> createState() => _AppLockObserverState();
}

class _AppLockObserverState extends ConsumerState<AppLockObserver>
    with WidgetsBindingObserver {
  bool _locking = false;

  static const Set<String> _skip = {
    LockRoute.path,
    ShareRoute.path,
    NewDiaryRoute.path,
    DiaryRoute.path,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != .paused && state != .hidden) {
      return;
    }
    if (_locking) return;
    if (!ref.read(appLockEnabledProvider) ||
        MoodiaryKVs.lockNow.get() != true) {
      return;
    }
    final router = widget.router;
    final routes = router.routerDelegate.currentConfiguration;
    final location = routes.lastOrNull?.matchedLocation ?? routes.uri.path;
    if (_skip.contains(location)) return;

    _locking = true;
    router
        .pushRoute(const LockRoute(lockType: 'pause'))
        .whenComplete(() => _locking = false);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
