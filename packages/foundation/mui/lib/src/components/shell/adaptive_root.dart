import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:mui/mui.dart';

enum MuiDensityPreference { auto, touch, pointer }

class MAdaptiveRoot extends StatelessWidget {
  const MAdaptiveRoot({
    super.key,
    required this.child,
    required this.onDensityChanged,
    this.preference = MuiDensityPreference.auto,
  });
  final Widget child;
  final ValueChanged<MuiDensity> onDensityChanged;
  final MuiDensityPreference preference;

  @override
  Widget build(BuildContext context) => MInputScope(
    child: MWindowClassScope(child: _DensityObserver(root: this)),
  );
}

class _DensityObserver extends StatefulWidget {
  const _DensityObserver({required this.root});
  final MAdaptiveRoot root;
  @override
  State<_DensityObserver> createState() => _DensityObserverState();
}

class _DensityObserverState extends State<_DensityObserver> {
  late int _viewId;
  MuiInputMode _recent = switch (defaultTargetPlatform) {
    TargetPlatform.windows ||
    TargetPlatform.macOS ||
    TargetPlatform.linux => MuiInputMode.pointer,
    _ => MuiInputMode.touch,
  };
  final _active = <int>{};
  Timer? _timer;
  MuiDensity? _pending;
  MuiDensity? _published;

  @override
  void initState() {
    super.initState();
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointer);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _viewId = View.of(context).viewId;
    _schedule();
  }

  @override
  void didUpdateWidget(_DensityObserver oldWidget) {
    super.didUpdateWidget(oldWidget);
    _schedule();
  }

  void _pointer(PointerEvent event) {
    if (event.viewId != _viewId) return;
    if (event is PointerDownEvent || event is PointerPanZoomStartEvent) {
      _active.add(event.pointer);
    }
    if (event is PointerUpEvent ||
        event is PointerCancelEvent ||
        event is PointerPanZoomEndEvent) {
      _active.remove(event.pointer);
    }
    if (event is PointerDownEvent && event.kind == PointerDeviceKind.touch) {
      _recent = MuiInputMode.touch;
    } else if (event.kind == PointerDeviceKind.mouse &&
        (event is PointerDownEvent || event is PointerScrollEvent)) {
      _recent = MuiInputMode.pointer;
    }
    _schedule();
  }

  void _schedule() {
    final preference = widget.root.preference;
    final target = switch (preference) {
      MuiDensityPreference.pointer => const MuiDensity.pointer(),
      MuiDensityPreference.touch => const MuiDensity.touch(),
      MuiDensityPreference.auto =>
        _recent == MuiInputMode.pointer
            ? const MuiDensity.pointer()
            : const MuiDensity.touch(),
    };
    if (target == _published ||
        (preference == MuiDensityPreference.auto && _active.isNotEmpty)) {
      _timer?.cancel();
      _pending = null;
      return;
    }
    if (_pending == target) return;
    _timer?.cancel();
    _pending = target;
    _timer = Timer(
      preference == MuiDensityPreference.auto
          ? const Duration(milliseconds: 300)
          : Duration.zero,
      () {
        _pending = null;
        _published = target;
        widget.root.onDensityChanged(target);
      },
    );
  }

  @override
  void dispose() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointer);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.root.child;
}

abstract final class MuiThemeAnimation {
  /// Returns a zero-duration style when [next] differs from [previous]
  /// only in density, so geometry switches in a single frame instead of being
  /// interpolated by `AnimatedTheme`; returns null otherwise (keep the app's
  /// normal theme animation, e.g. for brightness or accent changes).
  ///
  /// Both themes are expected to come from `buildMuiTheme`, so density-only is
  /// decided from the inputs that theme projects: tokens (with density
  /// normalised), color scheme, text theme and brightness.
  static AnimationStyle? forDensityChange(ThemeData previous, ThemeData next) {
    final before = previous.extension<MuiTokens>();
    final after = next.extension<MuiTokens>();
    if (before == null || after == null || before.density == after.density) {
      return null;
    }
    final onlyDensity =
        previous.brightness == next.brightness &&
        previous.colorScheme == next.colorScheme &&
        previous.textTheme == next.textTheme &&
        before.copyWith(density: after.density) == after;
    return onlyDensity ? const AnimationStyle(duration: Duration.zero) : null;
  }
}
