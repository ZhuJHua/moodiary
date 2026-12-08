import 'dart:ui' show ViewFocusEvent, ViewFocusState;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The kind of pointer the user last used. Unlike the theme's density mode,
/// which an app fixes, this follows the live device and only drives feedback
/// such as hover affordances and shortcut hints.
enum MPointerKind { touch, mouse }

class MInputTracker extends ChangeNotifier {
  MPointerKind _pointerKind = MPointerKind.touch;
  bool _focusVisible = false;

  MPointerKind get pointerKind => _pointerKind;
  bool get focusVisible => _focusVisible;

  void _update(MPointerKind kind, bool visible) {
    if (kind == _pointerKind && visible == _focusVisible) return;
    _pointerKind = kind;
    _focusVisible = visible;
    notifyListeners();
  }

  void _pointer(PointerEvent event) {
    if (event is PointerRemovedEvent ||
        event is PointerUpEvent ||
        event is PointerCancelEvent) {
      return;
    }
    final kind = switch (event.kind) {
      PointerDeviceKind.mouse ||
      PointerDeviceKind.trackpad => MPointerKind.mouse,
      PointerDeviceKind.touch ||
      PointerDeviceKind.stylus ||
      PointerDeviceKind.invertedStylus => MPointerKind.touch,
      PointerDeviceKind.unknown => _pointerKind,
    };
    _update(kind, event is! PointerDownEvent && _focusVisible);
  }
}

class MInputScope extends StatefulWidget {
  const MInputScope({super.key, required this.child});

  final Widget child;

  static MInputTracker? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_InputValue>()?.notifier;

  /// Whether an [MInputScope] is above [context], without listening to it.
  static bool isScoped(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_InputValue>() != null;

  static bool focusVisibleOf(BuildContext context) =>
      maybeOf(context)?.focusVisible ?? false;

  static MPointerKind pointerKindOf(BuildContext context) =>
      maybeOf(context)?.pointerKind ?? MPointerKind.touch;

  @override
  State<MInputScope> createState() => _MInputScopeState();
}

class _InputValue extends InheritedNotifier<MInputTracker> {
  const _InputValue({required super.notifier, required super.child});
}

class _MInputScopeState extends State<MInputScope> with WidgetsBindingObserver {
  final _tracker = MInputTracker();
  late int _viewId;
  bool? _viewFocused;
  static final _navigationKeys = {
    LogicalKeyboardKey.tab,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.home,
    LogicalKeyboardKey.end,
    LogicalKeyboardKey.pageUp,
    LogicalKeyboardKey.pageDown,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointer);
    HardwareKeyboard.instance.addHandler(_key);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _viewId = View.of(context).viewId;
  }

  @override
  void didChangeViewFocus(ViewFocusEvent event) {
    if (event.viewId == _viewId) {
      _viewFocused = event.state == ViewFocusState.focused;
    }
  }

  void _pointer(PointerEvent event) {
    if (event.viewId == _viewId) _tracker._pointer(event);
  }

  bool _key(KeyEvent event) {
    if (event is KeyDownEvent && _navigationKeys.contains(event.logicalKey)) {
      final focusContext = FocusManager.instance.primaryFocus?.context;
      final focusView = focusContext == null
          ? null
          : View.maybeOf(focusContext);
      if (_viewFocused ??
          (focusView?.viewId == _viewId ||
              WidgetsBinding.instance.platformDispatcher.views.length == 1)) {
        _tracker._update(_tracker.pointerKind, true);
      }
    }
    return false;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointer);
    HardwareKeyboard.instance.removeHandler(_key);
    _tracker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _InputValue(notifier: _tracker, child: widget.child);
}
