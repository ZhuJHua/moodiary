import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:moodiary_native/moodiary_native.dart';
import 'package:mui/mui.dart';

import 'ime_height.dart';

// The native event channel takes one listener; every container shares it.
final _nativeKeyboardHeights = keyboardHeight();

enum ImePanelType { none, keyboard, custom }

abstract interface class ImeTarget {
  ValueListenable<bool> get focused;

  Future<bool> suppressKeyboard(bool suppressed);

  Future<void> dismiss();
}

class ImePanelController<T> extends ChangeNotifier {
  _ImePanelContainerState<T>? _state;
  bool _notificationPending = false;
  bool _disposed = false;

  ImePanelType _type = .none;
  T? _panel;
  bool _keyboardSuppressed = false;

  ImePanelType get type => _type;

  T? get panel => _panel;
  double heightOf(T panel) => _state?._heightOf(panel) ?? defaultImeHeight;

  void setKeyboardSuppressed(bool suppressed) {
    _keyboardSuppressed = suppressed;
  }

  void showPanel(T panel) => _state?._switchTo(.custom, panel: panel);

  void showKeyboard() => _state?._switchTo(.keyboard);

  void hide() => _state?._switchTo(.none);

  // Returns once the keyboard is really gone, so overlays don't move with it.
  Future<void> release() async => _state?._release();

  Future<void> keyboardGone() async => _state?._untilKeyboardGone();

  void _sync(ImePanelType type, T? panel) {
    if (_type == type && _panel == panel) return;
    _type = type;
    _panel = panel;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      if (_notificationPending) return;
      _notificationPending = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _notificationPending = false;
        if (!_disposed) notifyListeners();
      });
    } else {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _attach(_ImePanelContainerState<T> state) => _state = state;

  // Notify asynchronously to avoid a build during unmount.
  void _detach(_ImePanelContainerState<T> state) {
    if (!identical(_state, state)) return;
    _state = null;
    if (_type == .none) return;
    scheduleMicrotask(() {
      if (_state == null) _sync(.none, null);
    });
  }
}

class ImePanelContainer<T> extends StatefulWidget {
  final ImePanelController<T> controller;
  final ImeTarget target;

  final Widget Function(BuildContext context, T panel) panelBuilder;

  final bool Function(T panel)? compact;

  // Taller than the keyboard, for panels that browse content.
  final bool Function(T panel)? raised;

  final Color? backgroundColor;

  @visibleForTesting
  final Stream<double>? keyboardHeights;

  const ImePanelContainer({
    super.key,
    required this.controller,
    required this.target,
    required this.panelBuilder,
    this.compact,
    this.raised,
    this.backgroundColor,
    this.keyboardHeights,
  });

  @override
  State<ImePanelContainer<T>> createState() => _ImePanelContainerState<T>();
}

class _ImePanelContainerState<T> extends State<ImePanelContainer<T>>
    with WidgetsBindingObserver {
  ImePanelType _type = .none;
  ImePanelType _lastType = .none;
  // Still painted while the keyboard takes over or the panel closes.
  T? _displayPanel;

  double? _measured;

  // The system already animates the insets; animate only to or from a panel.
  bool _animate = false;

  // A visible event between our own hide request and the hide event is stale.
  bool _awaitingHide = false;
  bool _ignoreFocus = false;

  Completer<void>? _keyboardGone;

  double _lastKeyboardHeight = 0;
  // Final keyboard height from the native event, known as the animation starts.
  double? _target;
  StreamSubscription<double>? _heightSub;
  Timer? _ensureTimer, _rememberTimer;
  // A hide reported before the keyboard came back after a resume is stale.
  bool _shownSinceResume = false;

  @override
  void initState() {
    super.initState();
    widget.controller._attach(this);
    widget.target.focused.addListener(_onFocusChanged);
    WidgetsBinding.instance.addObserver(this);
    _heightSub = (widget.keyboardHeights ?? _nativeKeyboardHeights).listen(
      _onKeyboardHeight,
    );
  }

  @override
  void didUpdateWidget(covariant ImePanelContainer<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _built = null;
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller._detach(this);
      widget.controller._attach(this);
    }
    if (oldWidget.target != widget.target) {
      oldWidget.target.focused.removeListener(_onFocusChanged);
      widget.target.focused.addListener(_onFocusChanged);
    }
  }

  @override
  void dispose() {
    if (_type == .custom) unawaited(widget.target.suppressKeyboard(false));
    widget.controller._detach(this);
    widget.target.focused.removeListener(_onFocusChanged);
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_heightSub?.cancel());
    _ensureTimer?.cancel();
    _rememberTimer?.cancel();
    _keyboardGone?.complete();
    super.dispose();
  }

  bool get _landscape {
    final size = MediaQuery.sizeOf(context);
    return size.width > size.height;
  }

  double get _insets => MediaQuery.viewInsetsOf(context).bottom;

  double get _safeBottom => MediaQuery.viewPaddingOf(context).bottom;

  double _panelHeight() {
    final cached =
        validImeHeight(_measured) ?? ImeHeightCache.read(landscape: _landscape);
    return max(
      resolveImePanelHeight(cached, MediaQuery.sizeOf(context).height),
      _safeBottom,
    );
  }

  bool _isRaised(T panel) => widget.raised?.call(panel) ?? false;

  // A raised panel covers the editor, so it outlives the focus.
  bool get _browsing => switch (_displayPanel) {
    final panel? => _type == .custom && _isRaised(panel),
    null => false,
  };

  double _heightOf(T panel) => _isRaised(panel)
      ? raisedImePanelHeight(_panelHeight(), MediaQuery.sizeOf(context))
      : _panelHeight();

  void _onFocusChanged() {
    if (_ignoreFocus || !mounted) return;
    if (widget.target.focused.value) {
      if (_type == .none) _switchTo(.keyboard, fromFocus: true);
    } else if (_type != .none && !_browsing) {
      _switchTo(.none, fromFocus: true);
    }
  }

  // Switch as it starts moving; the insets only move the placeholder.
  void _onKeyboardHeight(double height) {
    if (!mounted) return;
    if (height <= 0) {
      _target = null;
      _awaitingHide = false;
      if (_type == .keyboard) _keyboardHidden();
      return;
    }
    _target = height;
    _shownSinceResume = true;
    _remember(height);
    if ((_type == .custom && !_awaitingHide) ||
        (_type == .none && widget.target.focused.value)) {
      unawaited(_switchTo(.keyboard, fromFocus: true));
    } else if (_type == .keyboard && _lastType == .custom) {
      setState(() {});
    }
  }

  void _keyboardHidden() {
    if (widget.controller._keyboardSuppressed) return;
    final userHide =
        _android &&
        _shownSinceResume &&
        WidgetsBinding.instance.lifecycleState == .resumed;
    unawaited(_switchTo(.none, fromFocus: !userHide));
  }

  void _syncKeyboard(double height) {
    final previous = _lastKeyboardHeight;
    if (height == previous) return;
    _lastKeyboardHeight = height;
    if (height <= 0) {
      _awaitingHide = false;
      // May be an old hide ending under a keyboard already on its way back.
      if (_type == .keyboard && previous > 0 && _target == null) {
        _keyboardHidden();
      }
      return;
    }
    if (height > previous) _shownSinceResume = true;
    // Without the native height, keep only a height the insets settle on.
    _rememberTimer?.cancel();
    _rememberTimer = Timer(const Duration(milliseconds: 150), () {
      if (!mounted || _target != null || _lastKeyboardHeight != height) return;
      _remember(height);
      if (_type == .keyboard) _settleFromPanel();
    });
    // A shrinking keyboard is on its way out, not coming back.
    if (height > previous &&
        ((_type == .custom && !_awaitingHide) ||
            (_type == .none && widget.target.focused.value))) {
      unawaited(_switchTo(.keyboard, fromFocus: true));
    }
    if (_type != .keyboard) return;
    if (_lastType == .custom) {
      if (height >= _handoffHeight()) _settleFromPanel();
    } else {
      _animate = false;
    }
  }

  double _handoffHeight() => _target ?? _panelHeight();

  // Hold the panel height until the keyboard covers it.
  void _settleFromPanel() {
    if (_lastType != .custom) return;
    setState(() {
      _lastType = .keyboard;
      _displayPanel = null;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncKeyboard(_insets);
  }

  void _remember(double height) {
    if (height <= 0) return;
    _measured = height;
    ImeHeightCache.write(height, landscape: _landscape);
  }

  bool get _keyboardOnScreen => View.of(context).viewInsets.bottom > 0;

  static bool get _android => defaultTargetPlatform == .android;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != .resumed) _shownSinceResume = false;
  }

  @override
  void didChangeMetrics() {
    final view = View.of(context);
    _syncKeyboard(view.viewInsets.bottom / view.devicePixelRatio);
    if (_keyboardGone != null && !_keyboardOnScreen) {
      _keyboardGone!.complete();
      _keyboardGone = null;
    }
    if (_type != .keyboard) return;
    _ensureKeyboardVisible();
  }

  Future<void> _release() async {
    if (_type != .none) {
      await _switchTo(.none);
    } else if (widget.target.focused.value) {
      await widget.target.dismiss();
    }
    await _untilKeyboardGone();
  }

  Future<void> _untilKeyboardGone() async {
    if (!mounted || !_keyboardOnScreen) return;
    await (_keyboardGone ??= Completer<void>()).future;
  }

  // Floating and hardware keyboards take no viewInsets.
  void _ensureKeyboardVisible() {
    _ensureTimer?.cancel();
    _ensureTimer = Timer(const Duration(milliseconds: 200), () {
      if (!mounted || _type != .keyboard || _insets > 0) return;
      _ensureTimer = Timer(const Duration(milliseconds: 100), () {
        if (!mounted || _type != .keyboard || _insets > 0) return;
        _switchTo(.none, fromFocus: true);
      });
    });
  }

  Future<void> _switchTo(
    ImePanelType type, {
    T? panel,
    bool fromFocus = false,
  }) async {
    final previous = _type;
    if (previous == type && (type != .custom || panel == _displayPanel)) return;
    if (type != .custom) {
      _awaitingHide = false;
    } else if (previous == .keyboard) {
      _awaitingHide = true;
    }
    _lastType = previous;
    _type = type;
    if (type == .custom || previous == .none) _displayPanel = panel;
    _animate = type == .custom || previous == .custom || _displayPanel != null;
    widget.controller._sync(type, panel);
    setState(() {});
    if (!fromFocus) {
      _ignoreFocus = true;
      try {
        switch (type) {
          case .custom:
            if (previous != .custom) {
              await widget.target.suppressKeyboard(true);
            }
          case .keyboard:
            await widget.target.suppressKeyboard(false);
          case .none:
            await widget.target.dismiss();
        }
      } finally {
        _ignoreFocus = false;
      }
    } else if (previous == .custom) {
      // Restore the editor input connection when leaving a custom panel.
      unawaited(widget.target.suppressKeyboard(false));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _type == .keyboard) _ensureKeyboardVisible();
    });
  }

  double _keyboardPlaceholder() {
    var height = _insets;
    if (_lastType == .custom) height = max(height, _handoffHeight());
    return max(height, _safeBottom);
  }

  // Reused while only the insets change, as on every frame of the keyboard.
  ({T panel, bool active, Widget child})? _built;

  Widget _content(T panel, bool active) {
    if (_built case final built?
        when built.panel == panel && built.active == active) {
      return built.child;
    }
    final child = TickerMode(
      enabled: active,
      child: ExcludeSemantics(
        excluding: !active,
        child: IgnorePointer(
          ignoring: !active,
          child: Builder(
            builder: (context) => widget.panelBuilder(context, panel),
          ),
        ),
      ),
    );
    _built = (panel: panel, active: active, child: child);
    return child;
  }

  @override
  Widget build(BuildContext context) {
    final panel = _displayPanel;
    final active = _type == .custom;
    final compact = panel != null && (widget.compact?.call(panel) ?? false);
    final height = switch (_type) {
      .custom => compact || panel == null ? _safeBottom : _heightOf(panel),
      .keyboard => _keyboardPlaceholder(),
      .none => max(_insets, _safeBottom),
    };
    final closing = _type == .none && panel != null && !compact;
    final contentHeight = closing ? _heightOf(panel) : height;
    return ColoredBox(
      color: widget.backgroundColor ?? MColors.transparent,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: height),
        onEnd: closing ? () => _displayPanel = null : null,
        duration: _animate
            ? context.motion(context.theme.motion.enter)
            : Duration.zero,
        curve: context.theme.motion.enterCurve,
        builder: (context, value, child) => SizedBox(
          width: double.infinity,
          height: value,
          child: ClipRect(
            child: OverflowBox(
              alignment: .topCenter,
              minHeight: contentHeight,
              maxHeight: contentHeight,
              child: closing && value <= height ? null : child,
            ),
          ),
        ),
        child: panel == null || (!active && compact)
            ? null
            : _content(panel, active),
      ),
    );
  }
}
