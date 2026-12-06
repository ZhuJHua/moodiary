import 'package:clock/clock.dart';
import 'package:mui/mui.dart';

class MTooltip extends StatefulWidget {
  const MTooltip({
    super.key,
    required this.message,
    this.shortcut,
    this.commandId,
    this.excludeFromSemantics = false,
    this.beside = false,
    required this.child,
  });

  final String message;
  final ShortcutActivator? shortcut;
  final String? commandId;
  final bool excludeFromSemantics;

  /// Shows the hint at the end side of [child] instead of below it, for
  /// children stacked in a column.
  final bool beside;
  final Widget child;

  @override
  State<MTooltip> createState() => _MTooltipState();
}

class _MTooltipState extends State<MTooltip> {
  static final _lastHidden = Expando<({Object owner, DateTime at})>();
  static const _relayWindow = Duration(milliseconds: 600);
  final _owner = Object();
  var _tooltip = GlobalKey<RawTooltipState>();
  final _childKey = GlobalKey();
  bool _focused = false;
  bool _showForFocus = false;

  @override
  Widget build(BuildContext context) {
    if (widget.message.isEmpty) return widget.child;
    final pointer = MInputScope.pointerKindOf(context) == MuiInputMode.pointer;
    final theme = context.theme;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final overlay = Overlay.of(context);
    final id = widget.commandId;
    final shortcut =
        widget.shortcut ??
        (id == null ? null : MShortcuts.lookup(context, id)?.activator);
    final showForFocus = _focused && MInputScope.focusVisibleOf(context);
    final label = (pointer || showForFocus) && shortcut != null
        ? MShortcuts.labelOf(shortcut, platform: theme.platform)
        : null;
    if (_showForFocus != showForFocus) {
      _showForFocus = showForFocus;
      if (showForFocus) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _showForFocus) {
            _tooltip.currentState?.ensureTooltipVisible();
          }
        });
      } else {
        _tooltip = GlobalKey<RawTooltipState>();
      }
    }
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: (focused) => setState(() => _focused = focused),
      child: RawTooltip(
        key: _tooltip,
        semanticsTooltip: widget.excludeFromSemantics ? null : widget.message,
        hoverDelay: const Duration(milliseconds: 500),
        ignorePointer: true,
        positionDelegate: (position) {
          final preferred = positionDependentBox(
            size: position.overlaySize,
            childSize: position.tooltipSize,
            target: position.target,
            preferBelow: true,
            verticalOffset: 24,
          );
          final bottomLimit =
              position.overlaySize.height - position.tooltipSize.height;
          if (widget.beside) {
            final reach = position.targetSize.width / 2 + 8;
            final end = position.target.dx + reach;
            final start =
                position.target.dx - reach - position.tooltipSize.width;
            final fitsEnd =
                end + position.tooltipSize.width <= position.overlaySize.width;
            if (rtl ? start >= 0 : fitsEnd) {
              return Offset(
                rtl ? start : end,
                (position.target.dy - position.tooltipSize.height / 2)
                    .clamp(0.0, bottomLimit)
                    .toDouble(),
              );
            }
          }
          return Offset(
            preferred.dx,
            preferred.dy.clamp(0.0, bottomLimit).toDouble(),
          );
        },
        tooltipBuilder: (context, animation) => _TooltipLifetime(
          onHidden: () {
            if (pointer) {
              _lastHidden[overlay] = (owner: _owner, at: clock.now());
            }
          },
          child: ExcludeSemantics(
            child: FadeTransition(
              opacity: animation,
              child: Container(
                constraints: BoxConstraints(minHeight: pointer ? 24 : 32),
                padding: EdgeInsets.symmetric(
                  horizontal: pointer ? 8 : 16,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: theme.colors.inverseSurface,
                  borderRadius: BorderRadius.circular(MuiRadius.forHeight(28)),
                  boxShadow: pointer ? theme.elevations.high : null,
                ),
                child: Align(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text.rich(
                    TextSpan(
                      text: widget.message,
                      children: [
                        if (label != null)
                          TextSpan(
                            text: '  $label',
                            style: theme.typography.bodySmall.withColor(
                              theme.colors.onInverseSurface.withValues(
                                alpha: 0.72,
                              ),
                            ),
                          ),
                      ],
                    ),
                    style: theme.typography.bodySmall
                        .withColor(theme.colors.onInverseSurface)
                        .copyWith(
                          fontSize: pointer ? 12 : null,
                          height: pointer ? 16 / 12 : null,
                        ),
                  ),
                ),
              ),
            ),
          ),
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

class _TooltipLifetime extends StatefulWidget {
  const _TooltipLifetime({required this.onHidden, required this.child});
  final VoidCallback onHidden;
  final Widget child;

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
  Widget build(BuildContext context) => widget.child;
}
