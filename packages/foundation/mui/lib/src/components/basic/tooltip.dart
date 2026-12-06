import 'package:clock/clock.dart';
import 'package:mui/mui.dart';

class MTooltip extends StatefulWidget {
  const MTooltip({
    super.key,
    required this.message,
    this.shortcut,
    this.commandId,
    required this.child,
  });

  final String message;
  final ShortcutActivator? shortcut;
  final String? commandId;
  final Widget child;

  @override
  State<MTooltip> createState() => _MTooltipState();
}

class _MTooltipState extends State<MTooltip> {
  static final _lastHidden = Expando<({Object owner, DateTime at})>();
  static const _relayWindow = Duration(milliseconds: 600);
  final _owner = Object();
  var _tooltip = GlobalKey<TooltipState>();
  final _childKey = GlobalKey();
  bool _focused = false;
  bool _showForFocus = false;

  @override
  Widget build(BuildContext context) {
    if (MInputScope.pointerKindOf(context) == MuiInputMode.touch ||
        widget.message.isEmpty) {
      _focused = false;
      _showForFocus = false;
      return Tooltip(message: widget.message, child: widget.child);
    }
    final theme = context.theme;
    final decoration =
        TooltipTheme.of(context).decoration ??
        BoxDecoration(
          color: theme.colors.inverseSurface,
          borderRadius: MuiRadius.sm,
        );
    final overlay = Overlay.of(context);
    final id = widget.commandId;
    final shortcut =
        widget.shortcut ??
        (id == null ? null : MShortcuts.lookup(context, id)?.activator);
    final label = shortcut != null
        ? MShortcuts.labelOf(shortcut, platform: theme.raw.platform)
        : null;
    final showForFocus = _focused && MInputScope.focusVisibleOf(context);
    if (_showForFocus != showForFocus) {
      _showForFocus = showForFocus;
      if (showForFocus) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _showForFocus) {
            _tooltip.currentState?.ensureTooltipVisible();
          }
        });
      } else {
        _tooltip = GlobalKey<TooltipState>();
      }
    }
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) => setState(() => _focused = focused),
      child: Tooltip(
        key: _tooltip,
        decoration: decoration is BoxDecoration
            ? decoration.copyWith(boxShadow: theme.elevations.high)
            : decoration,
        waitDuration: const Duration(milliseconds: 500),
        ignorePointer: true,
        richMessage: TextSpan(
          text: widget.message,
          children: [
            if (label != null)
              TextSpan(
                text: '  $label',
                style: theme.typography.bodySmall.withColor(
                  theme.colors.onInverseSurface.withValues(alpha: 0.72),
                ),
              ),
            _LifetimeSpan(
              child: _TooltipLifetime(
                onHidden: () =>
                    _lastHidden[overlay] = (owner: _owner, at: clock.now()),
              ),
            ),
          ],
        ),
        child: MouseRegion(
          onEnter: (_) {
            final hidden = _lastHidden[overlay];
            if (hidden != null &&
                hidden.owner != _owner &&
                clock.now().difference(hidden.at) <= _relayWindow) {
              _tooltip.currentState?.ensureTooltipVisible();
            }
          },
          child: KeyedSubtree(key: _childKey, child: widget.child),
        ),
      ),
    );
  }
}

class _LifetimeSpan extends WidgetSpan {
  const _LifetimeSpan({required super.child});

  @override
  void computeToPlainText(
    StringBuffer buffer, {
    bool includeSemanticsLabels = true,
    bool includePlaceholders = true,
  }) {}
}

class _TooltipLifetime extends StatefulWidget {
  const _TooltipLifetime({required this.onHidden});
  final VoidCallback onHidden;

  @override
  State<_TooltipLifetime> createState() => _TooltipLifetimeState();
}

class _TooltipLifetimeState extends State<_TooltipLifetime> {
  @override
  void dispose() {
    widget.onHidden();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
