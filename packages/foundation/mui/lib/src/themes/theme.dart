import 'package:flutter/widgets.dart';
import 'package:mui/src/themes/build.dart';
import 'package:mui/src/themes/theme_data.dart';

enum MThemeMode { system, light, dark }

class MuiTheme extends InheritedTheme {
  MuiTheme({super.key, required this.data, required Widget child})
    : super(
        child: IconTheme(
          data: IconThemeData(color: data.colors.text),
          child: DefaultSelectionStyle(
            cursorColor: data.colors.accentText,
            selectionColor: data.colors.selection,
            child: child,
          ),
        ),
      );

  final MuiThemeData data;

  static final _fallback = buildMuiTheme(brightness: Brightness.light);

  static MuiThemeData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MuiTheme>()?.data ?? _fallback;

  /// Reads the theme without rebuilding [context] when it changes, for values
  /// read once, such as a route's transition or a scroll view's platform.
  static MuiThemeData read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<MuiTheme>()?.data ?? _fallback;

  @override
  bool updateShouldNotify(MuiTheme oldWidget) => data != oldWidget.data;

  @override
  Widget wrap(BuildContext context, Widget child) =>
      MuiTheme(data: data, child: child);
}

abstract final class MuiThemeAnimation {
  static AnimationStyle? forDensityChange(
    MuiThemeData previous,
    MuiThemeData next,
  ) {
    if (previous.density == next.density) return null;
    final normalized = previous.copyWith(
      tokens: previous.tokens.copyWith(density: next.density),
    );
    return normalized == next
        ? const AnimationStyle(duration: Duration.zero)
        : null;
  }
}

class AnimatedMuiTheme extends StatefulWidget {
  const AnimatedMuiTheme({
    super.key,
    required this.data,
    required this.child,
    this.duration,
    this.curve = Curves.linear,
  });

  final MuiThemeData data;
  final Widget child;
  final Duration? duration;
  final Curve curve;

  @override
  State<AnimatedMuiTheme> createState() => _AnimatedMuiThemeState();
}

class _AnimatedMuiThemeState extends State<AnimatedMuiTheme>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, value: 1);
  late MuiThemeData _begin = widget.data;
  bool _reduceMotion = false;

  MuiThemeData _frame(MuiThemeData target, Curve curve) =>
      _controller.isCompleted
      ? target
      : MuiThemeData.lerp(_begin, target, curve.transform(_controller.value));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_reduceMotion && !_controller.isCompleted) _controller.value = 1;
  }

  @override
  void didUpdateWidget(AnimatedMuiTheme oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data == widget.data) return;
    final duration =
        MuiThemeAnimation.forDensityChange(
          oldWidget.data,
          widget.data,
        )?.duration ??
        widget.duration ??
        widget.data.motion.themeSwitch;
    if (_reduceMotion || duration == Duration.zero) {
      _controller.value = 1;
      return;
    }
    _begin = _frame(oldWidget.data, oldWidget.curve);
    _controller.duration = duration;
    _controller.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, child) =>
        MuiTheme(data: _frame(widget.data, widget.curve), child: child!),
    child: widget.child,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

extension MuiThemeContext on BuildContext {
  MuiThemeData get theme => MuiTheme.of(this);

  Duration motion(Duration duration) =>
      MediaQuery.disableAnimationsOf(this) ? Duration.zero : duration;

  double get safeBottom => MediaQuery.paddingOf(this).bottom;
}
