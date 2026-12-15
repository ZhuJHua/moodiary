import 'package:mui/mui.dart';

import 'toast.dart' show obscureBlockingTaskHost;

abstract final class MBlockingTask {
  static final _routes = Expando<_BlockingRoute>();

  static MBlockingTaskHandle run(BuildContext context, {String? label}) {
    final navigator = Navigator.of(context, rootNavigator: true);
    final indicator = InheritedTheme.capture(
      from: context,
      to: navigator.context,
    ).wrap(_BlockingIndicator(label: label));
    final observers = navigator.widget.observers
        .whereType<MBlockingTaskObserver>();
    if (observers.isNotEmpty) {
      return observers.single._start(indicator, navigator);
    }

    var route = _routes[navigator];
    if (route == null || !route.isActive) {
      route = _BlockingRoute();
      _routes[navigator] = route;
      navigator.push(route);
    }
    return route._start(indicator, navigator);
  }
}

final class MBlockingTaskHandle {
  MBlockingTaskHandle._(this._tasks, this._releaseHost);

  MBlockingTaskHandle.completed() : _completion = Future<void>.value();

  _BlockingTasks? _tasks;
  VoidCallback? _releaseHost;
  Future<void>? _completion;

  Future<void> done() {
    _releaseHost?.call();
    _releaseHost = null;
    final tasks = _tasks;
    _tasks = null;
    return _completion ??= tasks!._finish(this);
  }
}

mixin _BlockingTasks {
  final _indicators = <MBlockingTaskHandle, Widget>{};

  MBlockingTaskHandle _start(Widget indicator, NavigatorState navigator) {
    final handle = MBlockingTaskHandle._(
      this,
      obscureBlockingTaskHost(navigator.context),
    );
    _indicators[handle] = indicator;
    _update();
    return handle;
  }

  Future<void> _finish(MBlockingTaskHandle handle) {
    _indicators.remove(handle);
    _update();
    return _updated;
  }

  void _update();
  Future<void> get _updated;
}

class _BlockingRoute extends PopupRoute<void> with _BlockingTasks {
  _BlockingRoute() : super(requestFocus: true);

  @override
  bool get barrierDismissible => false;

  @override
  Color get barrierColor => MColors.transparent;

  @override
  String? get barrierLabel => null;

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  RoutePopDisposition get popDisposition => .doNotPop;

  @override
  void _update() {
    if (!isActive) return;
    if (_indicators.isEmpty) {
      final owner = navigator!;
      MBlockingTask._routes[owner] = null;
      owner.removeRoute(this);
    } else {
      changedExternalState();
    }
  }

  @override
  Future<void> get _updated =>
      isActive ? WidgetsBinding.instance.endOfFrame : completed;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => _indicators.values.lastOrNull ?? const SizedBox.shrink();
}

/// Install one observer on each window's root navigator. [coversTasks] lets
/// the window present a lock screen above any outstanding tasks.
final class MBlockingTaskObserver extends NavigatorObserver
    with _BlockingTasks {
  MBlockingTaskObserver({this.coversTasks});

  final RoutePredicate? coversTasks;
  final _guard = _BlockingPopEntry();
  Route<dynamic>? _top;
  ModalRoute<dynamic>? _guarded;
  OverlayEntry? _entry;
  final _focusKey = GlobalKey();
  FocusNode? _previousFocus;

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    _top = topRoute;
    if (_indicators.isNotEmpty) _update(raiseEntry: true);
    if (_entry != null) _focusAfterLayout();
  }

  void _focusAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _focusKey.currentContext;
      if (context != null && _entry != null) {
        FocusScope.of(context).requestFocus();
      }
    });
  }

  @override
  Future<void> get _updated => navigator == null
      ? Future<void>.value()
      : WidgetsBinding.instance.endOfFrame;

  @override
  void _update({bool raiseEntry = false}) {
    if (navigator == null) {
      _entry?.remove();
      _entry?.dispose();
      _entry = null;
      _guarded = null;
      _top = null;
      _previousFocus = null;
      return;
    }
    final top = _top;
    final visible =
        _indicators.isNotEmpty &&
        top != null &&
        !(coversTasks?.call(top) ?? false);
    final guarded = visible && top is ModalRoute<dynamic> ? top : null;
    if (_guarded != guarded) {
      _guarded?.unregisterPopEntry(_guard);
      guarded?.registerPopEntry(_guard);
      _guarded = guarded;
    }
    final entry = _entry;
    if (!visible) {
      entry?.remove();
      entry?.dispose();
      _entry = null;
      final previous = _previousFocus;
      _previousFocus = null;
      final context = previous?.context;
      if (context != null &&
          context.mounted &&
          ModalRoute.isCurrentOf(context) == true &&
          previous!.canRequestFocus) {
        previous.requestFocus();
      }
    } else if (entry == null) {
      final focus = FocusManager.instance.primaryFocus;
      _previousFocus =
          focus != null && focus.ancestors.contains(navigator!.focusNode)
          ? focus
          : null;
      final created = OverlayEntry(builder: _build);
      navigator!.overlay!.insert(created);
      _entry = created;
      _focusAfterLayout();
    } else if (raiseEntry) {
      entry.remove();
      navigator!.overlay!.insert(entry);
      entry.markNeedsBuild();
    } else {
      entry.markNeedsBuild();
    }
  }

  Widget _build(BuildContext context) {
    return FocusScope(
      autofocus: true,
      onKeyEvent: (_, _) => KeyEventResult.handled,
      child: Stack(
        key: _focusKey,
        fit: StackFit.expand,
        children: [
          const ModalBarrier(dismissible: false, color: MColors.transparent),
          _indicators.values.last,
        ],
      ),
    );
  }
}

class _BlockingIndicator extends StatelessWidget {
  const _BlockingIndicator({required this.label});

  final String? label;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    if (theme.density.mode == .pointer) {
      return Center(
        child: Semantics(
          liveRegion: true,
          child: MSurface.floating(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(
              mainAxisSize: .min,
              spacing: 10,
              children: [
                const MSpinner(size: 18),
                if (label case final message?)
                  Flexible(
                    child: Text(
                      message,
                      style: theme.typography.labelLarge.text,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    return SafeArea(
      child: Center(
        child: DecoratedBox(
          decoration: MuiShape.decoration(
            color: theme.colors.inverse.withValues(alpha: 0.9),
            borderRadius: theme.containerBorderRadius(.group),
          ),
          child: Padding(
            padding: const .all(16),
            child: Column(
              mainAxisSize: .min,
              spacing: 8,
              children: [
                MSpinner(size: MSpinner.lg, color: theme.colors.onInverse),
                if (label case final message?)
                  Text(
                    message,
                    textAlign: .center,
                    style: theme.typography.titleSmall.onInverse,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BlockingPopEntry extends PopEntry<Object?> {
  @override
  final canPopNotifier = ValueNotifier(false);
}
