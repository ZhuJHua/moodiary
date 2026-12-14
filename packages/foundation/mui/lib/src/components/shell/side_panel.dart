part of 'scaffold.dart';

class MSidePanel extends StatelessWidget {
  const MSidePanel({
    super.key,
    required this.child,
    this.width = 304,
    this.enableOpenDragGesture = true,
    this.semanticLabel,
  }) : assert(width > 0 && width < double.infinity);

  final Widget child;
  final double width;
  final bool enableOpenDragGesture;
  final String? semanticLabel;

  static void close(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_PanelDismiss>()?.onClose();

  @override
  Widget build(BuildContext context) => Semantics(
    scopesRoute: true,
    namesRoute: semanticLabel != null,
    label: semanticLabel,
    explicitChildNodes: true,
    child: ColoredBox(
      color: context.theme.colors.fillSubtle,
      child: ContentDefaults(
        child: SafeArea(
          minimum: const EdgeInsets.symmetric(vertical: 8),
          child: child,
        ),
      ),
    ),
  );
}

enum _Side { start, end }

class _PanelDismiss extends InheritedWidget {
  const _PanelDismiss({required this.onClose, required super.child});
  final VoidCallback onClose;

  @override
  bool updateShouldNotify(_PanelDismiss oldWidget) => false;
}

class _PanelLayer extends StatefulWidget {
  const _PanelLayer({
    super.key,
    required this.start,
    required this.end,
    required this.child,
  });
  final MSidePanel? start;
  final MSidePanel? end;
  final Widget child;

  MSidePanel? panel(_Side? side) => switch (side) {
    _Side.start => start,
    _Side.end => end,
    null => null,
  };

  @override
  State<_PanelLayer> createState() => _PanelLayerState();
}

class _PanelLayerState extends State<_PanelLayer>
    with SingleTickerProviderStateMixin {
  static const _edgeWidth = 20.0;
  static const _minFlingSpeed = 365.0;
  final _focus = FocusScopeNode(
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
  );
  late final _slide = AnimationController(vsync: this)..addListener(_update);
  (FocusNode, ModalRoute<dynamic>?)? _previousFocus;
  LocalHistoryEntry? _history;
  _Side? _side;
  _Side? openSide;
  bool _dragging = false;
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (ModalRoute.isCurrentOf(context) != false) _restoreFocusAfterFrame();
    if (_reduced && _slide.isAnimating) _slide.value = openSide == null ? 0 : 1;
  }

  @override
  void didUpdateWidget(_PanelLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_side != null && widget.panel(_side) == null) {
      settle(false, immediate: true);
    }
  }

  @override
  void dispose() {
    _removeHistory();
    _slide.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _update() {
    if (_side != null && !_dragging && openSide == null && _slide.value == 0) {
      setState(() => _side = null);
    }
  }

  void _removeHistory() {
    final entry = _history;
    _history = null;
    entry?.remove();
  }

  void _activate(_Side side) {
    final route = ModalRoute.of(context);
    if (FocusManager.instance.primaryFocus case final previous?) {
      _previousFocus ??= (previous, route);
    }
    if (_side != side) _slide.value = 0;
    setState(() => _side = side);
    if (_history == null && route != null) {
      // A vetoing page PopScope runs before LocalHistoryRoute.popDisposition.
      // Consume that back request before maybePop notifies the page's callbacks.
      Future<bool> handleBack() async {
        if (route.popDisposition != RoutePopDisposition.doNotPop) return true;
        settle(false);
        return false;
      }

      _history = LocalHistoryEntry(
        impliesAppBarDismissal: false,
        onRemove: () {
          // ignore: deprecated_member_use
          route.removeScopedWillPopCallback(handleBack);
          if (_history == null) return;
          _history = null;
          settle(false);
        },
      );
      route.addLocalHistoryEntry(_history!);
      // ignore: deprecated_member_use
      route.addScopedWillPopCallback(handleBack);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _side == side && (openSide != null || _dragging)) {
        _focus.requestFocus();
      }
    });
  }

  void open(_Side side) {
    if (widget.panel(side) == null) return;
    _activate(side);
    settle(true);
  }

  void settle(bool open, {bool immediate = false}) {
    if (_side == null) return;
    setState(() {
      _dragging = false;
      openSide = open ? _side : null;
    });
    if (!open) {
      _removeHistory();
      _restoreFocusAfterFrame();
    }
    final target = open ? 1.0 : 0.0;
    if (_reduced || immediate || _slide.value == target) {
      _slide.value = target;
    } else {
      final motion = context.theme.motion;
      _slide.animateTo(
        target,
        duration: open ? motion.enter : motion.exit,
        curve: open ? motion.enterCurve : motion.exitCurve,
      );
    }
  }

  void _restoreFocusAfterFrame() {
    if (_previousFocus == null || openSide != null || _dragging) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || openSide != null || _dragging) return;
      if (_previousFocus case (final previous, final route)) {
        if (route != null && !route.isCurrent) return;
        _previousFocus = null;
        if (previous.context != null && previous.canRequestFocus) {
          previous.requestFocus();
        }
      }
    });
  }

  Widget _gesture(_Side side, MSidePanel panel, double availableWidth) {
    final start = side == _Side.start;
    final textDirection = Directionality.of(context);
    final rtl = textDirection == TextDirection.rtl;
    final fromLeft = start != rtl;
    final active = side == _side;
    final width = math.min(panel.width, availableWidth);
    final direction = fromLeft ? 1.0 : -1.0;
    final visible = active && width > 0;
    final theme = context.theme;
    final corner = Radius.circular(theme.containerRadius(.group));
    final panelRadius = start
        ? BorderRadiusDirectional.horizontal(end: corner)
        : BorderRadiusDirectional.horizontal(start: corner);
    return PositionedDirectional(
      key: ValueKey(side),
      start: start || visible ? 0 : null,
      end: !start || visible ? 0 : null,
      width: visible ? null : _edgeWidth,
      top: 0,
      bottom: 0,
      child: GestureDetector(
        behavior: .translucent,
        excludeFromSemantics: true,
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragStart: (_) {
          _slide.stop();
          _dragging = true;
          _activate(side);
        },
        onHorizontalDragUpdate: (details) {
          if (_dragging && _side == side && width > 0) {
            _slide.value += direction * details.delta.dx / width;
          }
        },
        onHorizontalDragEnd: (details) {
          if (!_dragging || _side != side) return;
          final speed = direction * details.velocity.pixelsPerSecond.dx;
          settle(
            speed.abs() >= _minFlingSpeed ? speed > 0 : _slide.value >= 0.5,
          );
        },
        onHorizontalDragCancel: () {
          if (_dragging && _side == side) settle(openSide == side);
        },
        child: visible
            ? BlockSemantics(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Semantics(
                      button: true,
                      label: context.muiL10n.close,
                      child: GestureDetector(
                        onTap: () => settle(false),
                        child: FadeTransition(
                          opacity: _slide,
                          child: ColoredBox(
                            color: theme.colors.scrim.withValues(
                              alpha: theme.states.barrierOpacity,
                            ),
                          ),
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      start: start ? 0 : null,
                      end: start ? null : 0,
                      width: width,
                      top: 0,
                      bottom: 0,
                      child: SlideTransition(
                        textDirection: textDirection,
                        position: _slide.drive(
                          Tween(
                            begin: Offset(start ? -1 : 1, 0),
                            end: Offset.zero,
                          ),
                        ),
                        child: RepaintBoundary(
                          child: MClip(
                            borderRadius: panelRadius,
                            child: MuiRadiusScope(
                              radius: panelRadius.resolve(textDirection),
                              child: Actions(
                                actions: {
                                  DismissIntent: CallbackAction<DismissIntent>(
                                    onInvoke: (_) => settle(false),
                                  ),
                                },
                                child: FocusScope(
                                  node: _focus,
                                  child: _PanelDismiss(
                                    onClose: () => settle(false),
                                    child: panel,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) => Stack(
        fit: StackFit.expand,
        children: [
          ExcludeFocus(
            excluding: openSide != null || _dragging,
            child: widget.child,
          ),
          for (final side in _Side.values)
            if (widget.panel(side) case final panel?)
              if (side == _side ||
                  (_side == null && panel.enableOpenDragGesture))
                _gesture(side, panel, constraints.maxWidth),
        ],
      ),
    );
  }
}
