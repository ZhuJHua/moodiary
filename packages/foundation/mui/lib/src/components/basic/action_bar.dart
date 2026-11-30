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
  final bool alert;
  final int? autofocusIndex;

  const MActionBar({
    super.key,
    required this.actions,
    required this.layout,
    required this.height,
    required this.gap,
    this.alert = false,
    this.autofocusIndex,
  });

  @override
  State<MActionBar<T>> createState() => _MActionBarState<T>();
}

class _MActionBarState<T> extends State<MActionBar<T>> {
  int? _busyIndex;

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
        autofocus: widget.autofocusIndex == index,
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
    final style = context.theme.typography.labelLarge.emphasized.onSurface;
    final actions = widget.actions;
    final gap = widget.gap;

    return PopScope(
      canPop: _busyIndex == null,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final pointerAlert =
              widget.alert &&
              context.theme.density.mode == MuiInputMode.pointer;
          final horizontal = switch (widget.layout) {
            .horizontal => true,
            .vertical => false,
            .auto =>
              actions.length == 1 ||
                  ((pointerAlert || actions.length == 2) &&
                      _fitsInRow(context, constraints.maxWidth, style)),
          };

          if (pointerAlert) {
            final windows =
                context.theme.raw.platform == TargetPlatform.windows;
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

class MActionButton<T> extends StatelessWidget {
  final MAction<T> action;
  final TextStyle? textStyle;
  final double height;
  final bool busy;
  final bool enabled;
  final VoidCallback onTap;
  final bool autofocus;

  const MActionButton({
    super.key,
    required this.action,
    required this.textStyle,
    required this.height,
    required this.busy,
    required this.enabled,
    required this.onTap,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final Color background;
    final Color foreground;
    if (action.isDestructive) {
      background = scheme.error;
      foreground = scheme.onError;
    } else if (action.isPrimary) {
      background = scheme.primary;
      foreground = scheme.onPrimary;
    } else {
      background = scheme.surfaceContainerHighest;
      foreground = scheme.onSurfaceVariant;
    }

    final pointer = context.theme.density.mode == MuiInputMode.pointer;
    return FilledButton(
      autofocus: autofocus,
      onPressed: enabled ? onTap : null,
      style: FilledButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        disabledBackgroundColor: scheme.onSurface.withValues(
          alpha: context.theme.states.disabledContainerOpacity,
        ),
        disabledForegroundColor: scheme.onSurface.withValues(
          alpha: context.theme.states.disabledOpacity,
        ),
        minimumSize: Size(pointer ? 0 : double.infinity, height),
        tapTargetSize: pointer ? MaterialTapTargetSize.shrinkWrap : null,
        visualDensity: pointer ? VisualDensity.standard : null,
        padding: const .symmetric(horizontal: 12),
        textStyle: textStyle,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MuiRadius.forHeight(height)),
        ),
      ),
      child: busy
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: foreground,
              ),
            )
          : Text(action.label, maxLines: 1, overflow: .ellipsis),
    );
  }
}
