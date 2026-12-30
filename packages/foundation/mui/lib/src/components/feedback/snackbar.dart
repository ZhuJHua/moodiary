import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/foundation/input_mode.dart' show isEditableTextFocus;

class MSnackbarAction {
  const MSnackbarAction({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;
}

class MSnackbarHost extends StatefulWidget {
  const MSnackbarHost({
    super.key,
    required this.child,
    this.bottomInset = 0,
    this.obscured = false,
  });

  final Widget child;
  final double bottomInset;
  final bool obscured;

  @override
  State<MSnackbarHost> createState() => _MSnackbarHostState();
}

final class _ToastSlot {
  _ToastSlot({required this.builder});

  final Widget Function(bool compact) builder;
}

final class _SnackbarSlot {
  _SnackbarSlot({
    required this.builder,
    required this.actionKey,
    required this.onDismissed,
    required this.bottom,
  });

  final Widget Function() builder;
  final GlobalKey<_SnackbarState>? actionKey;
  final VoidCallback? onDismissed;
  bool get hasAction => actionKey != null;
  final double? bottom;
}

class _MSnackbarHostState extends State<MSnackbarHost> {
  final _portal = OverlayPortalController();
  final _pending = Queue<_SnackbarSlot>();
  final _toasts = Queue<_ToastSlot>();
  _SnackbarSlot? _snackbar;

  void showToast(_ToastSlot toast) {
    final limit =
        context.theme.density.mode == .pointer &&
            MWindowClass.of(context) != MWindowClass.compact
        ? 3
        : 1;
    while (_toasts.length >= limit) {
      _toasts.removeFirst();
    }
    _toasts.add(toast);
    _syncPortal();
  }

  void removeToast(_ToastSlot toast) {
    if (!_toasts.remove(toast)) return;
    _syncPortal();
  }

  void showSnackbar(_SnackbarSlot snackbar) {
    if (!snackbar.hasAction &&
        ((_snackbar?.hasAction ?? false) || _pending.isNotEmpty)) {
      _pending.add(snackbar);
      return;
    }
    _snackbar?.onDismissed?.call();
    _snackbar = snackbar;
    _syncPortal();
  }

  void removeSnackbar(_SnackbarSlot snackbar) {
    if (_snackbar != snackbar) {
      if (_pending.remove(snackbar)) snackbar.onDismissed?.call();
      return;
    }
    snackbar.onDismissed?.call();
    if (_pending.isEmpty) {
      _snackbar = null;
    } else {
      _snackbar = _pending.removeFirst();
    }
    _syncPortal();
  }

  bool _listening = false;

  void _syncShortcut() {
    final active = !widget.obscured && (_snackbar?.hasAction ?? false);
    if (active == _listening) return;
    _listening = active;
    if (active) {
      FocusManager.instance.addEarlyKeyEventHandler(_undo);
    } else {
      FocusManager.instance.removeEarlyKeyEventHandler(_undo);
    }
  }

  KeyEventResult _undo(KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.keyZ) {
      return .ignored;
    }
    final bar = _snackbar?.actionKey?.currentState;
    if (bar == null ||
        bar._closing ||
        widget.obscured ||
        isEditableTextFocus(FocusManager.instance.primaryFocus?.context)) {
      return .ignored;
    }
    final mac = bar.context.theme.platform == TargetPlatform.macOS;
    final shortcut = SingleActivator(
      LogicalKeyboardKey.keyZ,
      meta: mac,
      control: !mac,
    );
    if (!shortcut.accepts(event, HardwareKeyboard.instance)) return .ignored;
    bar._act();
    return .handled;
  }

  @override
  void didUpdateWidget(MSnackbarHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncShortcut();
  }

  @override
  void dispose() {
    _snackbar?.onDismissed?.call();
    for (final slot in _pending) {
      slot.onDismissed?.call();
    }
    if (_listening) FocusManager.instance.removeEarlyKeyEventHandler(_undo);
    super.dispose();
  }

  void _syncPortal() {
    _syncShortcut();
    if (_toasts.isEmpty && _snackbar == null) {
      _portal.hide();
    } else if (_portal.isShowing) {
      setState(() {});
    } else {
      _portal.show();
    }
  }

  Widget _buildOverlay(BuildContext context) {
    final theme = context.theme;
    final padding = MediaQuery.paddingOf(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final compact = MWindowClass.of(context) == MWindowClass.compact;
    final toast = _toasts.lastOrNull;
    final snackbar = _snackbar;

    final List<Widget> children;
    if (compact) {
      children = [
        if (toast != null)
          Positioned(
            top: viewPadding.top + 8,
            left: viewPadding.left + 16,
            right: viewPadding.right + 16,
            child: Align(
              alignment: Alignment.topCenter,
              heightFactor: 1,
              child: toast.builder(true),
            ),
          ),
        if (snackbar != null)
          Positioned(
            left: viewPadding.left + theme.spacing.md,
            right: viewPadding.right + theme.spacing.md,
            bottom:
                snackbar.bottom ??
                (padding.bottom + viewInsets.bottom + widget.bottomInset + 12),
            child: Align(
              alignment: Alignment.center,
              heightFactor: 1,
              child: snackbar.builder(),
            ),
          ),
      ];
    } else {
      final margin = theme.spacing.xl;
      final clearance = math.max(
        viewInsets.bottom,
        viewPadding.bottom + widget.bottomInset,
      );
      final bottom = snackbar?.bottom ?? (clearance + margin);
      children = [
        if (toast != null || snackbar != null)
          Positioned(
            left: viewPadding.left + margin,
            right: viewPadding.right + margin,
            bottom: bottom,
            child: Align(
              alignment: AlignmentDirectional.bottomEnd,
              heightFactor: 1,
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 8,
                children: [
                  for (final item in _toasts) item.builder(false),
                  if (snackbar != null) snackbar.builder(),
                ],
              ),
            ),
          ),
      ];
    }

    return Positioned.fill(
      child: ExcludeFocus(
        excluding: widget.obscured,
        child: Offstage(
          offstage: widget.obscured,
          child: Stack(children: children),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Overlay.wrap(
    child: OverlayPortal(
      controller: _portal,
      overlayChildBuilder: _buildOverlay,
      child: widget.child,
    ),
  );
}

abstract final class MSnackbar {
  static _Handle<_SnackbarState>? _currentSnackbar;
  static _Handle<_ToastState>? _currentToast;

  static void dismiss(BuildContext context) {
    final host = context.findAncestorStateOfType<_MSnackbarHostState>();
    if (host == null) {
      if (_currentSnackbar != null) {
        _currentSnackbar!.call();
      } else {
        _currentToast?.call();
      }
    } else if (host._snackbar != null) {
      host.removeSnackbar(host._snackbar!);
    } else if (host._toasts.isNotEmpty) {
      host.removeToast(host._toasts.last);
    }
  }

  /// Returns a callback that dismisses this snackbar. A null [duration] keeps
  /// it until closed; [bottom] overrides the host's clearance.
  /// [onDismissed] runs once after removal, including replacement.
  static VoidCallback show(
    BuildContext context, {
    required String message,
    MSnackbarAction? action,
    VoidCallback? onDismissed,
    IconData? icon,
    Duration? duration = const Duration(seconds: 5),
    double? bottom,
  }) {
    final host = context.findAncestorStateOfType<_MSnackbarHostState>();
    void dismissed() {
      if (onDismissed != null) scheduleMicrotask(onDismissed);
    }

    if (host == null) {
      _currentSnackbar?.remove();
      final overlay = Overlay.of(context, rootOverlay: true);
      final themes = InheritedTheme.capture(from: context, to: overlay.context);
      final handle = _Handle<_SnackbarState>(
        onClear: (h) {
          if (identical(_currentSnackbar, h)) {
            _currentSnackbar = null;
            dismissed();
          }
        },
        onClose: (state) => state.close(),
      );
      handle.entry = OverlayEntry(
        builder: (_) => themes.wrap(
          _UnhostedSnackbar(
            bottom: bottom,
            child: _Snackbar(
              key: handle.key,
              message: message,
              action: action,
              icon: icon,
              duration: duration,
              onClosed: handle.remove,
            ),
          ),
        ),
      );
      overlay.insert(handle.entry);
      _currentSnackbar = handle;
      return handle.call;
    }

    final key = GlobalKey<_SnackbarState>();
    final themes = InheritedTheme.capture(from: context, to: host.context);
    late final VoidCallback remove;
    late final _SnackbarSlot slot;
    slot = _SnackbarSlot(
      actionKey: action == null ? null : key,
      onDismissed: dismissed,
      bottom: bottom,
      builder: () => themes.wrap(
        _Snackbar(
          key: key,
          message: message,
          action: action,
          icon: icon,
          duration: duration,
          hosted: true,
          onClosed: () => remove(),
        ),
      ),
    );
    remove = () => _deferIfBuilding(() {
      if (host.mounted) host.removeSnackbar(slot);
    });
    host.showSnackbar(slot);
    return remove;
  }

  @internal
  static void showToast(
    BuildContext context, {
    required String message,
    required IconData icon,
    Color Function(MuiColors)? iconColor,
  }) {
    final host = context.findAncestorStateOfType<_MSnackbarHostState>();
    if (host == null) {
      _currentToast?.remove();
      final overlay = Overlay.of(context, rootOverlay: true);
      final themes = InheritedTheme.capture(from: context, to: overlay.context);
      final handle = _Handle<_ToastState>(
        onClear: (h) {
          if (identical(_currentToast, h)) _currentToast = null;
        },
        onClose: (state) => state.close(),
      );
      handle.entry = OverlayEntry(
        builder: (_) => themes.wrap(
          _UnhostedToast(
            builder: (compact) => _Toast(
              key: handle.key,
              message: message,
              icon: icon,
              iconColor: iconColor,
              compact: compact,
              onClosed: handle.remove,
            ),
          ),
        ),
      );
      overlay.insert(handle.entry);
      _currentToast = handle;
      return;
    }

    final key = GlobalKey<_ToastState>();
    final themes = InheritedTheme.capture(from: context, to: host.context);
    late final VoidCallback remove;
    late final _ToastSlot slot;
    slot = _ToastSlot(
      builder: (compact) => themes.wrap(
        _Toast(
          key: key,
          message: message,
          icon: icon,
          iconColor: iconColor,
          compact: compact,
          onClosed: () => remove(),
        ),
      ),
    );
    remove = () => _deferIfBuilding(() {
      if (host.mounted) host.removeToast(slot);
    });
    host.showToast(slot);
  }
}

void _deferIfBuilding(VoidCallback callback) {
  if (SchedulerBinding.instance.schedulerPhase ==
      SchedulerPhase.persistentCallbacks) {
    SchedulerBinding.instance.addPostFrameCallback((_) => callback());
  } else {
    callback();
  }
}

class _Handle<T extends State> {
  _Handle({required this.onClear, required this.onClose});

  final key = GlobalKey<T>();
  late final OverlayEntry entry;
  final void Function(_Handle<T>) onClear;
  final void Function(T) onClose;
  bool _removed = false;

  void call() {
    final state = key.currentState;
    if (state != null) {
      onClose(state);
    } else {
      remove();
    }
  }

  void remove() {
    if (!_removed) {
      _removed = true;
      entry.remove();
      entry.dispose();
    }
    onClear(this);
  }
}

class _UnhostedSnackbar extends StatelessWidget {
  const _UnhostedSnackbar({required this.bottom, required this.child});

  final double? bottom;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final clearance = math.max(viewInsets.bottom, viewPadding.bottom);
    return Positioned(
      left: 12,
      right: 12,
      bottom: bottom ?? (clearance + 12),
      child: Align(alignment: Alignment.center, heightFactor: 1, child: child),
    );
  }
}

class _UnhostedToast extends StatelessWidget {
  const _UnhostedToast({required this.builder});

  final Widget Function(bool compact) builder;

  @override
  Widget build(BuildContext context) {
    final viewPadding = MediaQuery.viewPaddingOf(context);
    // Top-center, so unhosted toasts never overlap unhosted snackbars.
    return Positioned(
      top: viewPadding.top + 8,
      left: viewPadding.left + 16,
      right: viewPadding.right + 16,
      child: Align(
        alignment: Alignment.topCenter,
        heightFactor: 1,
        child: builder(true),
      ),
    );
  }
}

class _Toast extends StatefulWidget {
  const _Toast({
    super.key,
    required this.message,
    required this.icon,
    required this.iconColor,
    required this.compact,
    required this.onClosed,
  });

  final String message;
  final IconData icon;
  final Color Function(MuiColors)? iconColor;
  final bool compact;
  final VoidCallback onClosed;

  @override
  State<_Toast> createState() => _ToastState();
}

class _Expiry {
  _Expiry(this.duration, this.onExpire);

  final Duration duration;
  final VoidCallback onExpire;
  final _elapsed = clock.stopwatch();
  Timer? _timer;

  void resume() {
    _elapsed.start();
    _timer = Timer(duration - _elapsed.elapsed, onExpire);
  }

  void pause() {
    _elapsed.stop();
    _timer?.cancel();
  }
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  static const _duration = Duration(seconds: 3);

  late final _appearance = AnimationController(vsync: this);
  late final _expiry = _Expiry(_duration, close);
  bool _closing = false, _started = false;
  int _holds = 0;
  double _dragOffset = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    final motion = context.theme.motion;
    _appearance
      ..duration = still ? Duration.zero : motion.enter
      ..reverseDuration = still ? Duration.zero : motion.exit;
    if (_started) return;
    _started = true;
    _appearance.forward();
    _expiry.resume();
  }

  void _hold() {
    if (_holds++ > 0 || _closing) return;
    _expiry.pause();
  }

  void _release() {
    if (_holds == 0 || --_holds > 0 || _closing) return;
    _expiry.resume();
  }

  void close() {
    if (_closing || !mounted) return;
    _closing = true;
    _expiry.pause();
    _appearance.reverse().whenComplete(widget.onClosed);
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    if (_closing) return;
    final delta = details.primaryDelta ?? 0;
    final next = widget.compact
        ? math.min(0.0, _dragOffset + delta)
        : math.max(0.0, _dragOffset + delta);
    if (next != _dragOffset) {
      setState(() => _dragOffset = next);
    }
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    if (_closing) return;
    final velocity = details.primaryVelocity ?? 0;
    final dismiss = widget.compact
        ? _dragOffset <= -20 || velocity <= -200
        : _dragOffset >= 20 || velocity >= 200;
    if (dismiss) {
      close();
    } else if (_dragOffset != 0) {
      setState(() => _dragOffset = 0);
    }
  }

  void _onVerticalDragCancel() {
    if (!_closing && _dragOffset != 0) {
      setState(() => _dragOffset = 0);
    }
  }

  @override
  void dispose() {
    _appearance.dispose();
    _expiry.pause();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final maxWidth = widget.compact ? math.max(0.0, viewportWidth - 32) : 360.0;
    final iconColor = widget.iconColor?.call(colors) ?? colors.textMuted;

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: AnimatedBuilder(
        animation: _appearance,
        builder: (context, child) {
          final t = theme.motion.enterCurve.transform(_appearance.value);
          final slide = widget.compact ? -(1 - t) * 14 : (1 - t) * 14;
          final scale = 0.96 + 0.04 * t;
          return Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, slide + _dragOffset),
              child: Transform.scale(scale: scale, child: child),
            ),
          );
        },
        child: ExcludeFocus(
          child: Semantics(
            container: true,
            liveRegion: true,
            onTap: close,
            onTapHint: context.muiL10n.close,
            onDismiss: close,
            child: Listener(
              onPointerDown: (_) => _hold(),
              onPointerUp: (_) => _release(),
              onPointerCancel: (_) => _release(),
              child: MouseRegion(
                onEnter: (event) {
                  if (event.kind != PointerDeviceKind.mouse) return;
                  _hold();
                },
                onExit: (event) {
                  if (event.kind != PointerDeviceKind.mouse) return;
                  _release();
                },
                child: GestureDetector(
                  excludeFromSemantics: true,
                  behavior: HitTestBehavior.opaque,
                  onTap: close,
                  onLongPress: () {},
                  onVerticalDragUpdate: _onVerticalDragUpdate,
                  onVerticalDragEnd: _onVerticalDragEnd,
                  onVerticalDragCancel: _onVerticalDragCancel,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: colors.raised,
                      shadows: theme.elevations.high,
                      shape: StadiumBorder(
                        side: BorderSide(
                          color: colors.divider,
                          width: theme.borders.hairline,
                        ),
                      ),
                    ),
                    child: Padding(
                      padding: const .symmetric(horizontal: 14, vertical: 9),
                      child: Row(
                        mainAxisSize: .min,
                        spacing: 8,
                        children: [
                          Icon(widget.icon, size: 16, color: iconColor),
                          Flexible(
                            child: Text(
                              widget.message,
                              maxLines: 2,
                              overflow: .ellipsis,
                              style: theme.typography.labelLarge.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Snackbar extends StatefulWidget {
  const _Snackbar({
    super.key,
    required this.message,
    required this.action,
    required this.icon,
    required this.duration,
    this.hosted = false,
    required this.onClosed,
  });

  final String message;
  final MSnackbarAction? action;
  final IconData? icon;
  final Duration? duration;
  final bool hosted;
  final VoidCallback onClosed;

  @override
  State<_Snackbar> createState() => _SnackbarState();
}

class _SnackbarState extends State<_Snackbar> with TickerProviderStateMixin {
  late final _appearance = AnimationController(vsync: this);
  late final _expiry = widget.action == null && widget.duration != null
      ? _Expiry(widget.duration!, close)
      : null;
  late final _countdown = widget.action == null || widget.duration == null
      ? null
      : (AnimationController(
          vsync: this,
          duration: widget.duration,
          animationBehavior: AnimationBehavior.preserve,
        )..addStatusListener((status) {
          if (status == .completed) close();
        }));
  bool _closing = false, _started = false, _closeFocused = false;
  bool _focused = false;
  int _holds = 0;
  int _hoveringMice = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    final motion = context.theme.motion;
    _appearance
      ..duration = still ? Duration.zero : motion.enter
      ..reverseDuration = still ? Duration.zero : motion.exit;
    if (_started) return;
    _started = true;
    _appearance.forward();
    _resume();
  }

  void _resume() {
    _expiry?.resume();
    _countdown?.forward();
  }

  void _hold() {
    if (_holds++ > 0 || _closing) return;
    _expiry?.pause();
    _countdown?.stop();
    if (_countdown != null) setState(() {});
  }

  void _release() {
    if (_holds == 0 || --_holds > 0 || _closing) return;
    _resume();
    if (_countdown != null) setState(() {});
  }

  void close() {
    if (_closing || !mounted) return;
    _closing = true;
    _expiry?.pause();
    _countdown?.stop();
    _appearance.reverse().whenComplete(widget.onClosed);
  }

  void _act() {
    if (_closing) return;
    close();
    widget.action!.onPressed();
  }

  @override
  void dispose() {
    _appearance.dispose();
    _expiry?.pause();
    _countdown?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final radius = theme.containerBorderRadius(.group);
    const double inset = 4;
    final controlHeight = theme.density.controlMd;
    final action = widget.action;
    final hosted = widget.hosted;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: theme.density.mode == .pointer ? 360 : 420,
        minHeight: controlHeight + inset * 2,
      ),
      child: AnimatedBuilder(
        animation: _appearance,
        builder: (context, child) {
          final t = theme.motion.enterCurve.transform(_appearance.value);
          return Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, (1 - t) * 16),
              child: child,
            ),
          );
        },
        child: ExcludeFocus(
          excluding: widget.duration != null && action == null,
          child: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            includeSemantics: false,
            onFocusChange: (focused) {
              if (_focused == focused) return;
              _focused = focused;
              if (focused) {
                _hold();
              } else {
                _release();
              }
            },
            child: Semantics(
              container: true,
              liveRegion: true,
              child: Listener(
                onPointerDown: (_) => _hold(),
                onPointerUp: (_) => _release(),
                onPointerCancel: (_) => _release(),
                child: MouseRegion(
                  onEnter: (event) {
                    if (hosted) {
                      if (event.kind != PointerDeviceKind.mouse) return;
                      setState(() => _hoveringMice++);
                    }
                    _hold();
                  },
                  onExit: (event) {
                    if (hosted) {
                      if (event.kind != PointerDeviceKind.mouse) return;
                      setState(() => _hoveringMice--);
                    }
                    _release();
                  },
                  child: DecoratedBox(
                    decoration: MuiShape.decoration(
                      color: colors.raised,
                      borderRadius: radius,
                      side: BorderSide(
                        color: colors.divider,
                        width: theme.borders.hairline,
                      ),
                      shadows: theme.elevations.high,
                    ),
                    child: MClip(
                      borderRadius: radius,
                      child: MuiRadiusScope(
                        radius: radius,
                        child: Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            16,
                            inset,
                            inset,
                            inset,
                          ),
                          child: Row(
                            spacing: 4,
                            children: [
                              if (widget.icon case final icon?)
                                Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    end: 8,
                                  ),
                                  child: Icon(
                                    icon,
                                    size: 20,
                                    color: colors.text,
                                  ),
                                ),
                              Expanded(
                                child: Text(
                                  widget.message,
                                  maxLines: 2,
                                  overflow: .ellipsis,
                                  style: theme.typography.bodyMedium.text,
                                ),
                              ),
                              if (action != null)
                                MInkWell(
                                  onTap: _act,
                                  backgroundColor: colors.fill,
                                  hoverColor: colors.fillHover,
                                  pressedColor: colors.fillPressed,
                                  borderRadius: MuiRadius.inside(radius, inset),
                                  child: Container(
                                    constraints: BoxConstraints(
                                      minHeight: controlHeight,
                                    ),
                                    alignment: .center,
                                    padding: const .symmetric(horizontal: 12),
                                    child: Row(
                                      mainAxisSize: .min,
                                      spacing: 4,
                                      children: [
                                        Text(
                                          action.label,
                                          style: theme
                                              .typography
                                              .labelLarge
                                              .emphasized
                                              .text,
                                        ),
                                        if (hosted &&
                                            theme.density.mode == .pointer)
                                          Text(
                                            MKeys.label(
                                              MKeys.primary(
                                                LogicalKeyboardKey.keyZ,
                                                platform: theme.platform,
                                              ),
                                              platform: theme.platform,
                                            ),
                                            style: theme
                                                .typography
                                                .bodySmall
                                                .textMuted,
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              _closeButton(context, controlHeight),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _closeButton(BuildContext context, double controlHeight) {
    final colors = context.theme.colors;
    final persistent = widget.duration == null;
    final showIcon =
        !widget.hosted ||
        MInputScope.pointerKindOf(context) == MPointerKind.touch ||
        _hoveringMice > 0 ||
        _closeFocused;
    final interactive = showIcon || persistent || widget.action != null;
    final indicator = SizedBox.square(
      dimension: controlHeight,
      child: Stack(
        alignment: .center,
        children: [
          if (_countdown case final countdown?)
            RepaintBoundary(
              child: CustomPaint(
                key: const Key('snackbar countdown ring'),
                size: Size.square(controlHeight - 8),
                painter: _CountdownRing(
                  progress: countdown,
                  track: colors.divider,
                  color: _holds > 0 ? colors.border : colors.accent,
                ),
              ),
            ),
          if (showIcon) Icon(LucideIcons.x, size: 16, color: colors.textMuted),
        ],
      ),
    );
    if (!interactive) return indicator;
    return Semantics(
      button: true,
      label: context.muiL10n.close,
      excludeSemantics: true,
      onTap: close,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onFocusChange: (focused) {
          if (_closeFocused != focused) setState(() => _closeFocused = focused);
        },
        child: MInkWell(
          semanticButton: false,
          onTap: close,
          shape: const CircleBorder(),
          child: indicator,
        ),
      ),
    );
  }
}

class _CountdownRing extends CustomPainter {
  _CountdownRing({
    required this.progress,
    required this.track,
    required this.color,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final Color track, color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 2.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = .stroke
      ..strokeWidth = stroke
      ..strokeCap = .round;
    canvas.drawOval(rect, paint..color = track);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * (1 - progress.value),
      false,
      paint..color = color,
    );
  }

  @override
  bool shouldRepaint(_CountdownRing old) =>
      old.track != track || old.color != color;
}
