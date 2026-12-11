import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:mui/mui.dart';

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

class _MSnackbarHostState extends State<MSnackbarHost> {
  final _portal = OverlayPortalController();
  final _pending = Queue<Widget Function(double)>();
  Widget Function(double)? current;
  bool _hasAction = false;

  void show(Widget Function(double) snackbar, {required bool hasAction}) {
    if (!hasAction && (_hasAction || _pending.isNotEmpty)) {
      _pending.add(snackbar);
      return;
    }
    current = snackbar;
    _hasAction = hasAction;
    _portal.show();
  }

  void remove(Widget Function(double) snackbar) {
    if (current != snackbar) {
      _pending.remove(snackbar);
      return;
    }
    _hasAction = false;
    if (_pending.isEmpty) {
      current = null;
      _portal.hide();
    } else {
      current = _pending.removeFirst();
      _portal.show();
    }
  }

  @override
  Widget build(BuildContext context) => Overlay.wrap(
    child: OverlayPortal(
      controller: _portal,
      overlayChildBuilder: (_) => Positioned.fill(
        child: Offstage(
          offstage: widget.obscured,
          child: Stack(children: [current!(widget.bottomInset)]),
        ),
      ),
      child: widget.child,
    ),
  );
}

abstract final class MSnackbar {
  static _Handle? _current;

  static void dismiss(BuildContext context) {
    final host = context.findAncestorStateOfType<_MSnackbarHostState>();
    if (host == null) {
      _current?.call();
    } else if (host.current != null) {
      host.remove(host.current!);
    }
  }

  /// Shows [message] and returns a callback that dismisses this snackbar.
  /// A host queues ordinary messages while an action is available.
  ///
  /// A null [duration] keeps it until it is closed. [bottom] overrides the
  /// host's clearance.
  static VoidCallback show(
    BuildContext context, {
    required String message,
    MSnackbarAction? action,
    IconData? icon,
    Duration? duration = const Duration(seconds: 5),
    double? bottom,
  }) => _show(
    context,
    message: message,
    action: action,
    icon: icon,
    duration: duration,
    bottom: bottom,
  );

  @internal
  static void showToast(
    BuildContext context, {
    required String message,
    required IconData icon,
  }) {
    _show(
      context,
      message: message,
      icon: icon,
      duration: const Duration(seconds: 3),
      inverse: true,
    );
  }

  static VoidCallback _show(
    BuildContext context, {
    required String message,
    MSnackbarAction? action,
    IconData? icon,
    required Duration? duration,
    double? bottom,
    bool inverse = false,
  }) {
    final host = context.findAncestorStateOfType<_MSnackbarHostState>();
    if (host == null) {
      _current?.remove();
      final overlay = Overlay.of(context, rootOverlay: true);
      final themes = InheritedTheme.capture(from: context, to: overlay.context);
      final handle = _Handle();
      handle.entry = OverlayEntry(
        builder: (_) => themes.wrap(
          _Snackbar(
            key: handle.key,
            inverse: inverse,
            message: message,
            action: action,
            icon: icon,
            duration: duration,
            bottom: bottom,
            onClosed: handle.remove,
          ),
        ),
      );
      overlay.insert(handle.entry);
      _current = handle;
      return handle.call;
    }
    final key = UniqueKey();
    final themes = InheritedTheme.capture(from: context, to: host.context);
    late final VoidCallback remove;
    Widget snackbar(double bottomInset) => themes.wrap(
      _Snackbar(
        key: key,
        inverse: inverse,
        message: message,
        action: action,
        icon: icon,
        duration: duration,
        bottom: bottom,
        hosted: true,
        bottomInset: bottomInset,
        onClosed: () => remove(),
      ),
    );
    remove = () {
      void hide() {
        if (host.mounted) host.remove(snackbar);
      }

      if (SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks) {
        SchedulerBinding.instance.addPostFrameCallback((_) => hide());
      } else {
        hide();
      }
    };
    host.show(snackbar, hasAction: action != null);
    return remove;
  }
}

class _Handle {
  final key = GlobalKey<_SnackbarState>();
  late final OverlayEntry entry;

  void call() => key.currentState?.close();

  void remove() {
    if (entry.mounted) entry.remove();
    if (identical(MSnackbar._current, this)) MSnackbar._current = null;
  }
}

class _Snackbar extends StatefulWidget {
  const _Snackbar({
    super.key,
    required this.message,
    required this.action,
    required this.icon,
    required this.duration,
    required this.bottom,
    required this.inverse,
    this.hosted = false,
    this.bottomInset = 0,
    required this.onClosed,
  });

  final String message;
  final MSnackbarAction? action;
  final IconData? icon;
  final Duration? duration;
  final double? bottom;
  final bool inverse, hosted;
  final double bottomInset;
  final VoidCallback onClosed;

  @override
  State<_Snackbar> createState() => _SnackbarState();
}

class _SnackbarState extends State<_Snackbar> with TickerProviderStateMixin {
  late final _appearance = AnimationController(vsync: this);
  late final _countdown =
      AnimationController(vsync: this, duration: widget.duration)
        ..addStatusListener((status) {
          if (status == .completed) close();
        });
  bool _closing = false, _started = false, _closeFocused = false;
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
    if (widget.duration != null && !_closing) _countdown.forward();
  }

  void _hold() {
    if (_holds++ > 0 || _closing) return;
    _countdown.stop();
    setState(() {});
  }

  void _release() {
    if (--_holds > 0 || _closing) return;
    _resume();
    setState(() {});
  }

  void close() {
    if (_closing || !mounted) return;
    _closing = true;
    _countdown.stop();
    _appearance.reverse().whenComplete(widget.onClosed);
  }

  void _act() {
    close();
    widget.action!.onPressed();
  }

  @override
  void dispose() {
    _appearance.dispose();
    _countdown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final radius = theme.containerBorderRadius(.group);
    const double inset = 4;
    final controlHeight = theme.density.controlMd;
    final padding = MediaQuery.paddingOf(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final action = widget.action;
    final hosted = widget.hosted;
    final compact = !hosted || MWindowClass.of(context) == MWindowClass.compact;
    final margin = compact ? theme.spacing.md : theme.spacing.xl;
    final clearance = math.max(viewInsets.bottom, viewPadding.bottom);
    final bottom =
        widget.bottom ??
        (hosted && compact
            ? padding.bottom + viewInsets.bottom + widget.bottomInset + 12
            : clearance + (hosted ? margin : 12));
    return Positioned(
      left: hosted ? viewPadding.left + margin : 12,
      right: hosted ? viewPadding.right + margin : 12,
      bottom: bottom,
      child: Align(
        alignment: compact
            ? Alignment.center
            : AlignmentDirectional.centerStart,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 420,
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
              excluding: widget.duration != null,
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
                        color: widget.inverse ? colors.inverse : colors.raised,
                        borderRadius: radius,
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
                                      color: widget.inverse
                                          ? colors.onInverse
                                          : colors.text,
                                    ),
                                  ),
                                Expanded(
                                  child: Text(
                                    widget.message,
                                    maxLines: 2,
                                    overflow: .ellipsis,
                                    style: theme.typography.bodyMedium
                                        .withColor(
                                          widget.inverse
                                              ? colors.onInverse
                                              : colors.text,
                                        ),
                                  ),
                                ),
                                if (action != null)
                                  MInkWell(
                                    onTap: _act,
                                    borderRadius: MuiRadius.inside(
                                      radius,
                                      inset,
                                    ),
                                    child: Container(
                                      constraints: BoxConstraints(
                                        minHeight: controlHeight,
                                      ),
                                      alignment: .center,
                                      padding: const .symmetric(horizontal: 12),
                                      child: Text(
                                        action.label,
                                        style: theme
                                            .typography
                                            .labelLarge
                                            .emphasized
                                            .text,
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
    final interactive = showIcon || persistent;
    final indicator = SizedBox.square(
      dimension: controlHeight,
      child: Stack(
        alignment: .center,
        children: [
          if (widget.action != null && widget.duration != null)
            CustomPaint(
              key: const Key('snackbar countdown ring'),
              size: Size.square(controlHeight - 8),
              painter: _CountdownRing(
                progress: _countdown,
                track: colors.divider,
                color: _holds > 0 ? colors.border : colors.accent,
              ),
            ),
          if (showIcon)
            Icon(
              LucideIcons.x,
              size: 16,
              color: widget.inverse ? colors.onInverse : colors.textMuted,
            ),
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
          overlayColor: widget.inverse
              ? colors.onInverse.withValues(
                  alpha: context.theme.states.pressedOpacity,
                )
              : null,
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
