import 'package:flutter/foundation.dart' show internal, visibleForTesting;
import 'package:mui/mui.dart';
import 'package:mui/src/components/primitives/button_surface.dart';

const _actionPadding = EdgeInsets.symmetric(horizontal: 12);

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

@internal
class MActionBar<T> extends StatefulWidget {
  final List<MAction<T>> actions;
  final MActionsLayout layout;
  final double height;
  final double gap;

  /// Sizes the buttons to their labels and aligns them to the right.
  final bool trailing;
  final int? autofocusIndex;
  final BorderRadius? buttonRadius;

  const MActionBar({
    super.key,
    required this.actions,
    required this.layout,
    required this.height,
    required this.gap,
    this.trailing = false,
    this.autofocusIndex,
    this.buttonRadius,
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
    if (widget.autofocusIndex != null) {
      // EditableText requests its autofocus in a post-frame callback of its own,
      // so a field in the same scope is queued first and keeps the focus.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _initialFocus.context != null) {
          FocusScope.of(context).autofocus(_initialFocus);
        }
      });
    }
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
    final available = maxWidth - gap * (actions.length - 1);
    final slot = available / actions.length;
    var total = 0.0;
    for (final action in actions) {
      final width =
          TextPainter.computeWidth(
            text: TextSpan(text: action.label, style: style),
            textDirection: direction,
            textScaler: scaler,
            maxLines: 1,
          ) +
          _actionPadding.horizontal;
      if (!widget.trailing && width > slot) return false;
      total += width;
    }
    return total <= available;
  }

  Future<void> _tap(int index) async {
    if (_busyIndex != null) return;
    final action = widget.actions[index];
    final onPressed = action.onPressed;
    if (onPressed != null) {
      if (action.isDestructive) MHaptics.heavy(context);
      onPressed();
      return;
    }
    if (action.onIntercept?.call() == false) return;
    if (action.isDestructive) MHaptics.heavy(context);
    final route = ModalRoute.of(context);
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
    if (route == null) {
      Navigator.of(context).pop(action.value);
      return;
    }
    if (!route.isActive) return;
    final navigator = route.navigator ?? Navigator.of(context);
    if (route.isCurrent) {
      navigator.pop(action.value);
    } else {
      navigator.removeRoute(route, action.value);
    }
  }

  Widget _button(
    int index,
    TextStyle style, {
    required int traversalOrder,
    required bool expand,
  }) {
    final action = widget.actions[index];
    final busyIndex = _busyIndex;
    return FocusTraversalOrder(
      key: ValueKey(index),
      order: NumericFocusOrder(traversalOrder.toDouble()),
      child: MActionButton<T>(
        focusNode: widget.autofocusIndex == index ? _initialFocus : null,
        action: action,
        textStyle: style,
        height: widget.height,
        borderRadius: widget.buttonRadius,
        expand: expand,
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
              child: horizontal
                  ? Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Wrap(
                        alignment: WrapAlignment.end,
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (
                            var position = 0;
                            position < order.length;
                            position++
                          )
                            _button(
                              order[position],
                              style,
                              traversalOrder: position,
                              expand: false,
                            ),
                        ],
                      ),
                    )
                  : Column(
                      mainAxisSize: .min,
                      crossAxisAlignment: .stretch,
                      spacing: gap,
                      children: [
                        for (
                          var position = 0;
                          position < order.length;
                          position++
                        )
                          _button(
                            order[position],
                            style,
                            traversalOrder: position,
                            expand: true,
                          ),
                      ],
                    ),
            );
          }
          if (horizontal) {
            return Row(
              children: [
                for (var index = 0; index < actions.length; index++) ...[
                  if (index > 0) SizedBox(width: gap),
                  Expanded(
                    child: _button(
                      index,
                      style,
                      traversalOrder: index,
                      expand: true,
                    ),
                  ),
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
                _button(
                  index,
                  style,
                  traversalOrder: actions.length - 1 - index,
                  expand: true,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

@visibleForTesting
class MActionButton<T> extends StatelessWidget {
  final MAction<T> action;
  final TextStyle? textStyle;
  final double height;
  final BorderRadius? borderRadius;
  final bool expand;
  final bool busy;
  final bool enabled;
  final VoidCallback onTap;
  final FocusNode? focusNode;

  const MActionButton({
    super.key,
    required this.action,
    required this.textStyle,
    required this.height,
    this.borderRadius,
    this.expand = false,
    required this.busy,
    required this.enabled,
    required this.onTap,
    this.focusNode,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final (background, hover, pressed, foreground) = action.isDestructive
        ? (
            scheme.danger.solid,
            scheme.danger.solidHover,
            scheme.danger.solidPressed,
            scheme.danger.onSolid,
          )
        : action.isPrimary
        ? (
            scheme.accent,
            scheme.accentHover,
            scheme.accentPressed,
            scheme.onAccent,
          )
        : (scheme.fill, scheme.fillHover, scheme.fillPressed, scheme.text);

    final radius =
        borderRadius ?? BorderRadius.circular(MuiRadius.forHeight(height));
    final ink = enabled ? foreground : context.theme.disabledForeground;
    final button = ButtonSurface(
      focusNode: focusNode,
      onTap: enabled ? onTap : null,
      fill: background,
      hoverFill: hover,
      pressedFill: pressed,
      borderRadius: radius,
      child: Container(
        constraints: BoxConstraints(
          minWidth: expand ? double.infinity : 0,
          minHeight: height,
        ),
        padding: _actionPadding,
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
    return Semantics(button: true, enabled: enabled, child: button);
  }
}
