import 'package:mui/mui.dart';

enum MActionRole { none, cancel, confirm }

class MAction<T> {
  final MActionRole role;
  final T? value;
  final String label;
  final bool isPrimary;
  final bool isDestructive;
  final bool enabled;

  final bool busy;

  final VoidCallback? onPressed;

  final bool Function()? onIntercept;

  final Future<bool> Function()? onSubmit;

  const MAction({
    required this.label,
    this.value,
    this.role = MActionRole.none,
    this.isPrimary = false,
    this.isDestructive = false,
    this.enabled = true,
    this.busy = false,
    this.onPressed,
    this.onIntercept,
    this.onSubmit,
  });
}

enum MActionsLayout { auto, horizontal, vertical }

class MActionBar<T> extends StatefulWidget {
  final List<MAction<T>> actions;
  final MActionsLayout layout;
  final double height;
  final double gap;

  /// Sizes the buttons to their labels and aligns them to the right.
  final bool trailing;
  final int? autofocusIndex;

  const MActionBar({
    super.key,
    required this.actions,
    required this.layout,
    required this.height,
    required this.gap,
    this.trailing = false,
    this.autofocusIndex,
  });

  @override
  State<MActionBar<T>> createState() => _MActionBarState<T>();
}

class _MActionBarState<T> extends State<MActionBar<T>> {
  int? _busyIndex;
  final _initialFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _queueInitialFocus();
  }

  @override
  void didUpdateWidget(MActionBar<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.autofocusIndex == null) _queueInitialFocus();
  }

  void _queueInitialFocus() {
    if (widget.autofocusIndex == null) return;
    // EditableText requests its autofocus in a post-frame callback of its own,
    // so a field in the same scope is queued first and keeps the focus.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) FocusScope.of(context).autofocus(_initialFocus);
    });
  }

  @override
  void dispose() {
    _initialFocus.dispose();
    super.dispose();
  }

  bool _fitsInRow(BuildContext context, double maxWidth, TextStyle? style) {
    final actions = widget.actions;
    final gap = widget.gap;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    var total = gap * (actions.length - 1);
    for (final action in actions) {
      final painter = TextPainter(
        text: TextSpan(text: action.label, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      total += painter.width + 32;
    }
    return total <= maxWidth;
  }

  Future<void> _tap(int index) async {
    if (_busyIndex != null) return;
    final action = widget.actions[index];
    final onPressed = action.onPressed;
    if (onPressed != null) {
      onPressed();
      return;
    }
    if (action.onIntercept?.call() == false) return;
    final submit = action.onSubmit;
    if (submit != null) {
      setState(() => _busyIndex = index);
      var ok = false;
      try {
        ok = await submit();
      } finally {
        if (mounted) setState(() => _busyIndex = null);
      }
      if (!ok || !mounted) return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(action.value);
  }

  Widget _button(int index, TextStyle style) {
    final action = widget.actions[index];
    final busyIndex = _busyIndex;
    return FocusTraversalOrder(
      key: ValueKey(index),
      order: NumericFocusOrder(index.toDouble()),
      child: MActionButton<T>(
        focusNode: widget.autofocusIndex == index ? _initialFocus : null,
        action: action,
        textStyle: style,
        height: widget.height,
        busy: action.busy || busyIndex == index,
        enabled: action.enabled && busyIndex == null,
        onTap: () => _tap(index),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = context.theme.typography.labelLarge.emphasized.text;
    final actions = widget.actions;
    final gap = widget.gap;

    return PopScope(
      canPop: _busyIndex == null,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final trailing = widget.trailing;
          final horizontal = switch (widget.layout) {
            .horizontal => true,
            .vertical => false,
            .auto =>
              actions.length == 1 ||
                  ((trailing || actions.length == 2) &&
                      _fitsInRow(context, constraints.maxWidth, style)),
          };

          if (trailing) {
            final windows = context.theme.platform == TargetPlatform.windows;
            int rank(MActionRole role) => switch (role) {
              .cancel => windows ? 2 : 0,
              .confirm => windows ? 0 : 2,
              .none => 1,
            };
            final order = List.generate(actions.length, (index) => index)
              ..sort((left, right) {
                final comparison = rank(actions[left].role)
                    .compareTo(rank(actions[right].role));
                return comparison != 0 ? comparison : left.compareTo(right);
              });
            return FocusTraversalGroup(
              policy: OrderedTraversalPolicy(),
              child: Align(
                alignment: Alignment.centerRight,
                child: horizontal
                    ? Wrap(
                        alignment: WrapAlignment.end,
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (final index in order) _button(index, style),
                        ],
                      )
                    : Column(
                        mainAxisSize: .min,
                        crossAxisAlignment: .end,
                        spacing: gap,
                        children: [
                          for (final index in order) _button(index, style),
                        ],
                      ),
              ),
            );
          }
          if (horizontal) {
            return Row(
              children: [
                for (var index = 0; index < actions.length; index++) ...[
                  if (index > 0) SizedBox(width: gap),
                  Expanded(child: _button(index, style)),
                ],
              ],
            );
          }
          return Column(
            crossAxisAlignment: .stretch,
            mainAxisSize: .min,
            children: [
              for (var index = actions.length - 1; index >= 0; index--) ...[
                if (index < actions.length - 1) SizedBox(height: gap),
                _button(index, style),
              ],
            ],
          );
        },
      ),
    );
  }
}

class MActionButton<T> extends StatefulWidget {
  final MAction<T> action;
  final TextStyle? textStyle;
  final double height;
  final bool busy;
  final bool enabled;
  final VoidCallback onTap;
  final FocusNode? focusNode;

  const MActionButton({
    super.key,
    required this.action,
    required this.textStyle,
    required this.height,
    required this.busy,
    required this.enabled,
    required this.onTap,
    this.focusNode,
  });

  @override
  State<MActionButton<T>> createState() => _MActionButtonState<T>();
}

class _MActionButtonState<T> extends State<MActionButton<T>> {
  bool _hovered = false;
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final MActionButton(
      :action,
      :textStyle,
      :height,
      :busy,
      :enabled,
      :onTap,
      :focusNode,
    ) = widget;
    final scheme = context.theme.colors;
    final accentFilled = action.isPrimary && !action.isDestructive;
    final Color background;
    final Color foreground;
    if (action.isDestructive) {
      background = scheme.danger.solid;
      foreground = scheme.danger.onSolid;
    } else if (accentFilled) {
      background = _hovered || _pressed ? scheme.accentHover : scheme.accent;
      foreground = scheme.onAccent;
    } else {
      background = scheme.fillStronger;
      foreground = scheme.text;
    }

    final pointer = context.theme.density.mode == MuiInputMode.pointer;
    final radius = BorderRadius.circular(MuiRadius.forHeight(height));
    final ink = enabled ? foreground : context.theme.disabledForeground;
    Widget button = MInkWell(
      semanticButton: false,
      focusNode: focusNode,
      enabled: enabled,
      onTap: enabled ? onTap : null,
      borderRadius: radius,
      overlayColor: accentFilled ? MColors.transparent : null,
      child: AnimatedContainer(
        duration: context.motion(context.theme.motion.themeSwitch),
        constraints: BoxConstraints(
          minWidth: pointer ? 0 : double.infinity,
          minHeight: height,
        ),
        padding: const .symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: enabled ? background : context.theme.disabledFill,
          borderRadius: radius,
        ),
        child: Align(
          widthFactor: 1,
          heightFactor: 1,
          child: busy
              ? const MSpinner()
              : Text(
                  action.label,
                  style: (textStyle ?? context.theme.typography.labelLarge.text)
                      .copyWith(color: ink),
                  maxLines: 1,
                  overflow: .ellipsis,
                ),
        ),
      ),
    );
    if (accentFilled) {
      button = MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Listener(
          onPointerDown: enabled ? (_) => _setPressed(true) : null,
          onPointerUp: (_) => _setPressed(false),
          onPointerCancel: (_) => _setPressed(false),
          child: button,
        ),
      );
    }
    return Semantics(button: true, enabled: enabled, child: button);
  }
}
