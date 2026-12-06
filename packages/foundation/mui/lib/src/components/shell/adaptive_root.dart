import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:mui/mui.dart';

import 'content_defaults.dart';

class MAdaptiveRoot extends StatelessWidget {
  const MAdaptiveRoot({
    super.key,
    required this.child,
    required this.onDensityChanged,
  });
  final Widget child;
  final ValueChanged<MuiDensity> onDensityChanged;

  @override
  Widget build(BuildContext context) => MInputScope(
    child: MWindowClassScope(
      child: ContentDefaults(child: _DensityObserver(root: this)),
    ),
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
    final target = _recent == MuiInputMode.pointer
        ? const MuiDensity.pointer()
        : const MuiDensity.touch();
    if (target == _published || _active.isNotEmpty) {
      _timer?.cancel();
      _pending = null;
      return;
    }
    if (_pending == target) return;
    _timer?.cancel();
    _pending = target;
    _timer = Timer(const Duration(milliseconds: 300), () {
      _pending = null;
      _published = target;
      widget.root.onDensityChanged(target);
    });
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
