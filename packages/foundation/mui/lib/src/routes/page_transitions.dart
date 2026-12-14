import 'package:flutter/widgets.dart';
import 'package:mui/src/components/primitives/shape.dart';
import 'package:mui/src/foundation/back_gesture.dart';
import 'package:mui/src/themes/theme.dart';
import 'package:mui/src/themes/theme_data.dart';
import 'package:mui/src/themes/tokens.dart';
import 'package:swift_transitions/swift_transitions.dart'
    show SwiftPageTransitionsBuilder;

const double _kParallaxFraction = 1 / 3;

const double _kScrimOpacity = 0.32;

const double _kFadeForwardsShift = 0.25;

const Duration _kFadeForwardsDuration = Duration(milliseconds: 450);

PageTransitionsBuilder muiPageTransitions(MuiThemeData theme) {
  if (theme.platform == TargetPlatform.iOS) {
    return const SwiftPageTransitionsBuilder();
  }
  if (theme.platform.isDesktop) return const _DesktopPageTransitionsBuilder();
  return _PageTransitionsBuilder(
    motion: theme.motion,
    scrim: theme.colors.scrim,
    radius: theme.radii.md,
  );
}

class _PageTransitionsBuilder extends PageTransitionsBuilder {
  const _PageTransitionsBuilder({
    required this.motion,
    required this.scrim,
    required this.radius,
  });

  final MuiMotion motion;

  final Color scrim;

  final double radius;

  @override
  Duration get transitionDuration => _kFadeForwardsDuration;

  static final Tween<Offset> _enter = Tween<Offset>(
    begin: const Offset(1, 0),
    end: Offset.zero,
  );

  static final Tween<Offset> _parallax = Tween<Offset>(
    begin: Offset.zero,
    end: const Offset(-_kParallaxFraction, 0),
  );

  static final Tween<double> _scrimAlpha = Tween<double>(
    begin: 0,
    end: _kScrimOpacity,
  );

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final content = route.popGestureInProgress
        ? _gestureTransition(context, animation, secondaryAnimation, child)
        : MediaQuery.disableAnimationsOf(context)
        ? child
        : _FadeForwards(
            animation: animation,
            secondaryAnimation: secondaryAnimation,
            allowSnapshotting: route.allowSnapshotting,
            child: child,
          );
    return MPredictiveBack(
      route: route,
      motion: motion,
      renderCurve: const _FadeForwardsShift(),
      child: content,
    );
  }

  Widget _gestureTransition(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final direction = Directionality.of(context);
    return SlideTransition(
      position: _parallax.animate(secondaryAnimation),
      textDirection: direction,
      transformHitTests: false,
      child: SlideTransition(
        position: _enter.animate(animation),
        textDirection: direction,
        child: MClip(
          borderRadius: BorderRadiusDirectional.horizontal(
            start: Radius.circular(radius),
          ).resolve(direction),
          child: _Scrim(
            color: scrim,
            opacity: _scrimAlpha.animate(secondaryAnimation),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _DesktopPageTransitionsBuilder extends PageTransitionsBuilder {
  const _DesktopPageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 150);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) {
      final dismissing =
          animation.status == AnimationStatus.reverse ||
          animation.status == AnimationStatus.dismissed;
      return FadeTransition(
        opacity: dismissing
            ? kAlwaysDismissedAnimation
            : kAlwaysCompleteAnimation,
        child: child,
      );
    }
    final progress = animation.drive(CurveTween(curve: Curves.easeOut));
    return FadeTransition(
      opacity: progress,
      child: AnimatedBuilder(
        animation: progress,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, 4 * (1 - progress.value)),
          child: child,
        ),
        child: child,
      ),
    );
  }
}

/// The Android activity transition: pages shift a quarter of the width while
/// they cross-fade. A page is painted as a snapshot while it moves.
class _FadeForwards extends StatelessWidget {
  const _FadeForwards({
    required this.animation,
    required this.secondaryAnimation,
    required this.allowSnapshotting,
    required this.child,
  });

  final Animation<double> animation, secondaryAnimation;
  final bool allowSnapshotting;
  final Widget child;

  static final _fadeIn = CurveTween(curve: const Interval(0, 0.75));
  static final _fadeOut = Tween<double>(
    begin: 1,
    end: 0,
  ).chain(CurveTween(curve: const Interval(0, 0.25)));

  static Animatable<Offset> _shift(double begin, double end) => Tween<Offset>(
    begin: Offset(begin, 0),
    end: Offset(end, 0),
  ).chain(CurveTween(curve: Curves.easeInOutCubicEmphasized));

  static final _enter = _shift(_kFadeForwardsShift, 0);
  static final _exit = _shift(0, _kFadeForwardsShift);
  static final _uncover = _shift(-_kFadeForwardsShift, 0);
  static final _cover = _shift(0, -_kFadeForwardsShift);

  Widget _move(
    TextDirection direction,
    Animation<double> animation,
    Animatable<double> fade,
    Animatable<Offset> shift,
    Widget? child,
  ) => FadeTransition(
    opacity: fade.animate(animation),
    child: SlideTransition(
      position: shift.animate(animation),
      textDirection: direction,
      child: _MovingSnapshot(
        animation: animation,
        enabled: allowSnapshotting,
        child: child,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final direction = Directionality.of(context);
    return DualTransitionBuilder(
      animation: animation,
      forwardBuilder: (_, animation, child) =>
          _move(direction, animation, _fadeIn, _enter, child),
      reverseBuilder: (_, animation, child) => IgnorePointer(
        ignoring: animation.status == AnimationStatus.forward,
        child: _move(direction, animation, _fadeOut, _exit, child),
      ),
      child: ColoredBox(
        // Keeps the window behind both fading pages from showing through.
        color: secondaryAnimation.isAnimating
            ? context.theme.colors.background
            : const Color(0x00000000),
        child: DualTransitionBuilder(
          animation: ReverseAnimation(secondaryAnimation),
          forwardBuilder: (_, animation, child) =>
              _move(direction, animation, _fadeIn, _uncover, child),
          reverseBuilder: (_, animation, child) =>
              _move(direction, animation, _fadeOut, _cover, child),
          child: child,
        ),
      ),
    );
  }
}

class _MovingSnapshot extends StatefulWidget {
  const _MovingSnapshot({
    required this.animation,
    required this.enabled,
    this.child,
  });

  final Animation<double> animation;
  final bool enabled;
  final Widget? child;

  @override
  State<_MovingSnapshot> createState() => _MovingSnapshotState();
}

class _MovingSnapshotState extends State<_MovingSnapshot> {
  final _controller = SnapshotController();

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(_MovingSnapshot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      _unlisten(oldWidget.animation);
      _listen();
    } else {
      _update();
    }
  }

  @override
  void dispose() {
    _unlisten(widget.animation);
    _controller.dispose();
    super.dispose();
  }

  // DualTransitionBuilder can swap the proxied animation without a status
  // change, so values are watched too.
  void _listen() {
    widget.animation
      ..addListener(_update)
      ..addStatusListener(_onStatus);
    _update();
  }

  void _unlisten(Animation<double> animation) => animation
    ..removeListener(_update)
    ..removeStatusListener(_onStatus);

  void _onStatus(AnimationStatus _) => _update();

  void _update() => _controller.allowSnapshotting =
      widget.enabled && widget.animation.isAnimating;

  @override
  Widget build(BuildContext context) => SnapshotWidget(
    controller: _controller,
    mode: SnapshotMode.permissive,
    autoresize: true,
    child: widget.child,
  );
}

class _FadeForwardsShift extends Curve {
  const _FadeForwardsShift();

  @override
  double transformInternal(double t) =>
      1 -
      _kFadeForwardsShift * (1 - Curves.easeInOutCubicEmphasized.transform(t));
}

class _Scrim extends AnimatedWidget {
  const _Scrim({
    required Animation<double> opacity,
    required this.color,
    required this.child,
  }) : super(listenable: opacity);

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final opacity = (listenable as Animation<double>).value;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: opacity <= 0
          ? const BoxDecoration()
          : BoxDecoration(color: color.withValues(alpha: opacity)),
      child: child,
    );
  }
}
