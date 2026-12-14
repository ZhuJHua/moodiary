import 'dart:ui' show ViewFocusEvent, ViewFocusState;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, internal;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The kind of pointer the user last used. Unlike the theme's density mode,
/// which an app fixes, this follows the live device and only drives feedback
/// such as hover affordances and shortcut hints.
enum MPointerKind { touch, mouse }

MPointerKind _defaultPointerKind() => switch (defaultTargetPlatform) {
  TargetPlatform.macOS ||
  TargetPlatform.windows ||
  TargetPlatform.linux => MPointerKind.mouse,
  _ => MPointerKind.touch,
};

class MInputTracker extends ChangeNotifier {
  MPointerKind _pointerKind = _defaultPointerKind();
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

@internal
bool isEditableTextFocus(BuildContext? focusContext) =>
    focusContext != null &&
    (focusContext.widget is EditableText ||
        focusContext.findAncestorStateOfType<EditableTextState>() != null);

@internal
void showInputFocus(BuildContext context) {
  final tracker = context
      .getInheritedWidgetOfExactType<_InputScopeModel>()
      ?.tracker;
  tracker?._update(tracker.pointerKind, true);
}

enum _InputAspect { pointerKind, focusVisible }

class MInputScope extends StatefulWidget {
  const MInputScope({super.key, required this.child});

  final Widget child;

  static MInputTracker? maybeOf(BuildContext context) =>
      InheritedModel.inheritFrom<_InputScopeModel>(context)?.tracker;

  /// Whether an [MInputScope] is above [context], without listening to it.
  static bool isScoped(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_InputScopeModel>() != null;

  static bool focusVisibleOf(BuildContext context) =>
      InheritedModel.inheritFrom<_InputScopeModel>(
        context,
        aspect: _InputAspect.focusVisible,
      )?.focusVisible ??
      false;

  static MPointerKind pointerKindOf(BuildContext context) =>
      InheritedModel.inheritFrom<_InputScopeModel>(
        context,
        aspect: _InputAspect.pointerKind,
      )?.pointerKind ??
      _defaultPointerKind();

  /// Reads the live [MPointerKind] without registering a rebuild dependency.
  static MPointerKind readPointerKind(BuildContext context) =>
      context
          .getInheritedWidgetOfExactType<_InputScopeModel>()
          ?.tracker
          .pointerKind ??
      _defaultPointerKind();

  @override
  State<MInputScope> createState() => _MInputScopeState();
}

class _InputScopeModel extends InheritedModel<_InputAspect> {
  const _InputScopeModel({
    required this.tracker,
    required this.pointerKind,
    required this.focusVisible,
    required super.child,
  });

  final MInputTracker tracker;
  final MPointerKind pointerKind;
  final bool focusVisible;

  @override
  bool updateShouldNotify(_InputScopeModel oldWidget) =>
      tracker != oldWidget.tracker ||
      pointerKind != oldWidget.pointerKind ||
      focusVisible != oldWidget.focusVisible;

  @override
  bool updateShouldNotifyDependent(
    _InputScopeModel oldWidget,
    Set<_InputAspect> dependencies,
  ) =>
      tracker != oldWidget.tracker ||
      (dependencies.contains(_InputAspect.pointerKind) &&
          pointerKind != oldWidget.pointerKind) ||
      (dependencies.contains(_InputAspect.focusVisible) &&
          focusVisible != oldWidget.focusVisible);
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
      if (event.logicalKey != LogicalKeyboardKey.tab &&
          isEditableTextFocus(focusContext)) {
        return false;
      }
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
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _tracker,
    builder: (_, child) => _InputScopeModel(
      tracker: _tracker,
      pointerKind: _tracker.pointerKind,
      focusVisible: _tracker.focusVisible,
      child: child!,
    ),
    child: widget.child,
  );
}
