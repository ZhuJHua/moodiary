import 'package:flutter/scheduler.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:mui/mui.dart';

/// Mounts [MToastHost] for the current route: toasts hide behind the lock
/// screen and clear the home nav bar. The router notifies while the first
/// frame is still building, so route changes landing mid-build are applied
/// after that frame instead of calling setState during build.
class RouteToastHost extends StatefulWidget {
  const RouteToastHost({
    super.key,
    required this.router,
    required this.child,
    this.homeBottomInset = 0,
  });

  final double homeBottomInset;
  final GoRouter router;
  final Widget child;

  @override
  State<RouteToastHost> createState() => _RouteToastHostState();
}

class _RouteToastHostState extends State<RouteToastHost> {
  String? _path;

  String? _currentPath() => widget
      .router
      .routerDelegate
      .currentConfiguration
      .lastOrNull
      ?.matchedLocation;

  @override
  void initState() {
    super.initState();
    _path = _currentPath();
    widget.router.routerDelegate.addListener(_onRouteChanged);
  }

  @override
  void didUpdateWidget(RouteToastHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.router != widget.router) {
      oldWidget.router.routerDelegate.removeListener(_onRouteChanged);
      widget.router.routerDelegate.addListener(_onRouteChanged);
      _path = _currentPath();
    }
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_onRouteChanged);
    super.dispose();
  }

  void _onRouteChanged() {
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      scheduler.addPostFrameCallback((_) => _syncPath());
    } else {
      _syncPath();
    }
  }

  void _syncPath() {
    final next = _currentPath();
    if (!mounted || next == _path) return;
    setState(() => _path = next);
  }

  @override
  Widget build(BuildContext context) => MToastHost(
    navigatorKey: widget.router.routerDelegate.navigatorKey,
    obscured: _path == LockRoute.path,
    bottomInset: _path == DiaryHomeRoute.path ? widget.homeBottomInset : 0,
    child: widget.child,
  );
}
