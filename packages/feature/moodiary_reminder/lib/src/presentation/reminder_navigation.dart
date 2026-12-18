import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:mui/mui.dart';

import '../application/reminder_service.dart';

class ReminderNavigation extends ConsumerStatefulWidget {
  const ReminderNavigation({
    super.key,
    required this.router,
    required this.child,
  });

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<ReminderNavigation> createState() => _ReminderNavigationState();
}

class _ReminderNavigationState extends ConsumerState<ReminderNavigation> {
  late final _service = ref.read(reminderServiceProvider);
  StreamSubscription<void>? _subscription;
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    _subscription = _service.taps.listen((_) => _drain());
    widget.router.routerDelegate.addListener(_drain);
    _drain();
  }

  @override
  void didUpdateWidget(ReminderNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.router != widget.router) {
      oldWidget.router.routerDelegate.removeListener(_drain);
      widget.router.routerDelegate.addListener(_drain);
      _drain();
    }
  }

  void _drain() {
    if (!_service.launchedFromNotification || _scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted || !_service.launchedFromNotification) return;
      final newDiary = _service.tapAction == ReminderTapAction.newDiary;
      final routes = widget.router.routerDelegate.currentConfiguration;
      if (routes.isEmpty) return;
      final path = routes.lastOrNull?.matchedLocation ?? routes.uri.path;
      if (isGateRoute(path)) {
        return;
      }
      var openEditor = newDiary && !_hasNewDiary(routes.matches);
      while (_service.consumeTap()) {
        if (openEditor) {
          widget.router.pushRoute(const NewDiaryRoute());
          openEditor = false;
        }
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  bool _hasNewDiary(Iterable<RouteMatchBase> matches) => matches.any(
    (match) =>
        match.matchedLocation == NewDiaryRoute.path ||
        (match is ImperativeRouteMatch &&
            _hasNewDiary(match.matches.matches)) ||
        (match is ShellRouteMatch && _hasNewDiary(match.matches)),
  );

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_drain);
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
