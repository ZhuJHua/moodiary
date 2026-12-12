import 'package:flutter/widgets.dart';
import 'package:mui/src/routes/page_transitions.dart';
import 'package:mui/src/themes/theme.dart';

abstract class _MuiRoute<T> extends PageRoute<T> {
  _MuiRoute({
    super.settings,
    super.fullscreenDialog,
    super.allowSnapshotting,
    super.barrierDismissible,
  });

  Widget buildContent(BuildContext context);

  PageTransitionsBuilder? get _transitions {
    final nav = navigator;
    if (nav == null || !nav.mounted) return null;
    return muiPageTransitions(MuiTheme.read(nav.context));
  }

  bool get _disableAnimations {
    final nav = navigator;
    return nav != null &&
        nav.mounted &&
        MediaQuery.maybeDisableAnimationsOf(nav.context) == true;
  }

  @override
  Duration get transitionDuration => _disableAnimations
      ? Duration.zero
      : _transitions?.transitionDuration ?? Duration.zero;

  @override
  Duration get reverseTransitionDuration => _disableAnimations
      ? Duration.zero
      : _transitions?.reverseTransitionDuration ?? Duration.zero;

  // The controller outlives a platform change.
  @override
  TickerFuture didPush() {
    controller?.duration = transitionDuration;
    return super.didPush();
  }

  @override
  bool didPop(T? result) {
    controller?.reverseDuration = reverseTransitionDuration;
    return super.didPop(result);
  }

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  DelegatedTransitionBuilder? get delegatedTransition => _delegatedTransition;

  static Widget? _delegatedTransition(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    bool allowSnapshotting,
    Widget? child,
  ) => muiPageTransitions(context.theme).delegatedTransition
      ?.call(context, animation, secondaryAnimation, allowSnapshotting, child);

  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) {
    if (nextRoute is PageRoute && nextRoute.fullscreenDialog) return false;
    return nextRoute is _MuiRoute ||
        nextRoute is ModalRoute && nextRoute.delegatedTransition != null;
  }

  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) =>
      previousRoute is PageRoute && !fullscreenDialog;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => Semantics(
    scopesRoute: true,
    explicitChildNodes: true,
    child: buildContent(context),
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _RouteTransitions<T>(
    route: this,
    animation: animation,
    secondaryAnimation: secondaryAnimation,
    child: child,
  );
}

class _RouteTransitions<T> extends StatefulWidget {
  const _RouteTransitions({
    required this.route,
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
  });

  final PageRoute<T> route;
  final Animation<double> animation, secondaryAnimation;
  final Widget child;

  @override
  State<_RouteTransitions<T>> createState() => _RouteTransitionsState<T>();
}

class _RouteTransitionsState<T> extends State<_RouteTransitions<T>> {
  PageTransitionsBuilder? _gestureTransitions;

  @override
  Widget build(BuildContext context) {
    var transitions = muiPageTransitions(context.theme);
    // A gesture finishes with the transition it began with.
    if (widget.route.popGestureInProgress) {
      transitions = _gestureTransitions ??= transitions;
    } else {
      _gestureTransitions = null;
    }
    return transitions.buildTransitions<T>(
      widget.route,
      context,
      widget.animation,
      widget.secondaryAnimation,
      widget.child,
    );
  }
}

class MPageRoute<T> extends _MuiRoute<T> {
  MPageRoute({
    required this.builder,
    this.maintainState = true,
    super.settings,
    super.fullscreenDialog,
    super.allowSnapshotting,
    super.barrierDismissible,
  });

  final WidgetBuilder builder;

  @override
  final bool maintainState;

  @override
  Widget buildContent(BuildContext context) => builder(context);
}

class MPage<T> extends Page<T> {
  const MPage({
    required this.child,
    this.maintainState = true,
    this.fullscreenDialog = false,
    this.allowSnapshotting = true,
    super.key,
    super.name,
    super.arguments,
    super.restorationId,
    super.canPop,
    super.onPopInvoked,
  });

  final Widget child;
  final bool maintainState;
  final bool fullscreenDialog;
  final bool allowSnapshotting;

  @override
  PageRoute<T> createRoute(BuildContext context) => _PageRoute<T>(this);
}

class _PageRoute<T> extends _MuiRoute<T> {
  _PageRoute(MPage<T> page)
    : super(settings: page, allowSnapshotting: page.allowSnapshotting);

  MPage<T> get _page => settings as MPage<T>;

  @override
  bool get maintainState => _page.maintainState;

  @override
  bool get fullscreenDialog => _page.fullscreenDialog;

  @override
  Widget buildContent(BuildContext context) => _page.child;
}
