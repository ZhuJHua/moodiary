import 'package:clock/clock.dart';
import 'package:mui/mui.dart';

class MTooltip extends StatefulWidget {
  const MTooltip({
    super.key,
    required this.message,
    this.shortcut,
    this.excludeFromSemantics = false,
    this.beside = false,
    required this.child,
  });

  final String message;
  final ShortcutActivator? shortcut;
  final bool excludeFromSemantics;

  /// Shows the hint beside [child], for children stacked in a column.
  final bool beside;
  final Widget child;

  @override
  State<MTooltip> createState() => _MTooltipState();
}

class _MTooltipState extends State<MTooltip> {
  static final _lastHidden = Expando<({Object owner, DateTime at})>();
  static const _relayWindow = Duration(milliseconds: 600);
  static const double _maxWidth = 280;
  static Object? _focusedOwner;
  final _owner = Object();
  final _tooltip = GlobalKey<RawTooltipState>();
  bool _focused = false;
  bool _showForFocus = false;

  @override
  void dispose() {
    if (identical(_focusedOwner, _owner)) _focusedOwner = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.message.isEmpty) return widget.child;
    final liveMouse = MInputScope.pointerKindOf(context) == MPointerKind.mouse;
    final theme = context.theme;
    final pointerDensity = theme.density.mode == MuiDensityMode.pointer;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final overlay = Overlay.of(context);
    final shortcut = widget.shortcut;
    final showForFocus = _focused && MInputScope.focusVisibleOf(context);
    final label = (liveMouse || showForFocus) && shortcut != null
        ? MKeys.label(shortcut, platform: theme.platform)
        : null;
    if (_showForFocus != showForFocus) {
      _showForFocus = showForFocus;
      if (showForFocus) {
        _focusedOwner = _owner;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _showForFocus && identical(_focusedOwner, _owner)) {
            RawTooltip.dismissAllToolTips();
            _tooltip.currentState?.ensureTooltipVisible();
          }
        });
      } else if (identical(_focusedOwner, _owner)) {
        _focusedOwner = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_focusedOwner == null) RawTooltip.dismissAllToolTips();
        });
      }
    }
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: (focused) {
        if (!focused && _showForFocus && identical(_focusedOwner, _owner)) {
          _focusedOwner = null;
          RawTooltip.dismissAllToolTips();
        }
        setState(() => _focused = focused);
      },
      child: Semantics(
        container: true,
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
                  end + position.tooltipSize.width <=
                  position.overlaySize.width;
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
          tooltipBuilder: (context, animation) {
            final double minHeight = pointerDensity ? 24 : 32;
            return _TooltipLifetime(
              onHidden: () {
                if (liveMouse) {
                  _lastHidden[overlay] = (owner: _owner, at: clock.now());
                }
              },
              child: ExcludeSemantics(
                child: FadeTransition(
                  opacity: animation,
                  child: Container(
                    constraints: BoxConstraints(
                      minHeight: minHeight,
                      maxWidth: _maxWidth,
                    ),
                    padding: EdgeInsets.symmetric(
                      horizontal: pointerDensity ? 8 : 16,
                      vertical: 4,
                    ),
                    decoration: MuiShape.decoration(
                      color: theme.colors.inverse,
                      borderRadius: BorderRadius.circular(
                        MuiRadius.forHeight(minHeight),
                      ),
                      shadows: pointerDensity ? theme.elevations.high : null,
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
                                  theme.colors.onInverse.withValues(
                                    alpha: 0.72,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        style: theme.typography.bodySmall
                            .withColor(theme.colors.onInverse)
                            .copyWith(
                              fontSize: pointerDensity ? 12 : null,
                              height: pointerDensity ? 16 / 12 : null,
                            ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
          child: MouseRegion(
            onEnter: (_) {
              final hidden = _lastHidden[overlay];
              if (hidden != null &&
                  hidden.owner != _owner &&
                  clock.now().difference(hidden.at) <= _relayWindow) {
                _tooltip.currentState?.ensureTooltipVisible();
              }
            },
            child: widget.child,
          ),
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
