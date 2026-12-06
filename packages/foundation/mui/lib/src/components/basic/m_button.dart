import 'package:flutter/foundation.dart' show internal;
import 'package:mui/mui.dart';

enum MButtonVariant { filled, tonal, outlined, plain, danger, dangerFilled }

class MButton extends StatelessWidget {
  const MButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = .filled,
    this.size = .md,
    this.icon,
    this.expand = false,
    this.foregroundColor,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final MButtonVariant variant;
  final MButtonSize size;
  final Widget? icon;
  final bool expand;
  final Color? foregroundColor;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final density = theme.density;
    final height = size.heightFor(density);
    final (fill, ink) = switch (variant) {
      .filled => (colors.accent, colors.onAccent),
      .tonal => (colors.selected, colors.onSelected),
      .danger => (MColors.transparent, colors.danger.text),
      .dangerFilled => (colors.danger.solid, colors.danger.onSolid),
      .outlined || .plain => (MColors.transparent, colors.text),
    };
    return _ButtonSurface(
      onPressed: busy ? null : onPressed,
      fill: fill,
      activeFill: variant == .filled ? theme.colors.accentHover : null,
      fillWhenDisabled: variant != .plain && variant != .danger,
      ink: foregroundColor ?? ink,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MuiRadius.forHeight(height)),
        side: variant == .outlined && onPressed != null && !busy
            ? BorderSide(
                color:
                    foregroundColor?.withValues(alpha: 0.5) ?? colors.divider,
                width: theme.borders.thin,
              )
            : BorderSide.none,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: size.paddingFor(density)),
          child: Row(
            mainAxisSize: expand ? .max : .min,
            mainAxisAlignment: .center,
            spacing: 6,
            children: [
              if (busy) MSpinner(size: density.icon) else ?icon,
              Flexible(child: Text(label, textAlign: .center)),
            ],
          ),
        ),
      ),
    );
  }
}

enum MIconButtonShape { circle, square }

enum MIconButtonSize { sm, md }

class MIconButton extends StatelessWidget {
  const MIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.size = .md,
    this.shape,
    this.tone = .plain,
    this.tooltip,
    this.shortcut,
    this.onLongPress,
    this.foregroundColor,
    this.diameter,
  });

  final Widget icon;
  final VoidCallback? onPressed;
  final MIconButtonSize size;
  final MIconButtonShape? shape;
  final MCircleButtonTone tone;
  final String? tooltip;
  final ShortcutActivator? shortcut;
  final VoidCallback? onLongPress;
  final Color? foregroundColor;
  final double? diameter;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final density = theme.density;
    final colors = theme.colors;
    final scope = MIconButtonScope.maybeOf(context);
    final height =
        diameter ?? (size == .sm ? density.controlSm : density.controlMd);
    final outline =
        shape ??
        (density.mode == .pointer
            ? MIconButtonShape.square
            : MIconButtonShape.circle);
    final (fill, ink) = switch (tone) {
      .filled => (colors.accent, colors.onAccent),
      .tonal => (colors.selected, colors.onSelected),
      .plain => (MColors.transparent, scope?.color ?? colors.textMuted),
      .overlay => (colors.scrim.withValues(alpha: 0.54), theme.colors.onMedia),
    };
    final button = _ButtonSurface(
      onPressed: onPressed,
      onLongPress: onLongPress,
      minimumHitSize: diameter == null ? 0 : 44,
      fill: fill,
      activeFill: tone == .filled ? theme.colors.accentHover : null,
      fillWhenDisabled: tone != .plain,
      ink: foregroundColor ?? ink,
      iconSize: scope?.iconSize,
      shape: outline == .circle
          ? const CircleBorder()
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(MuiRadius.forHeight(height)),
            ),
      child: SizedBox.square(
        dimension: height,
        child: Center(child: icon),
      ),
    );
    final message = tooltip;
    return message == null
        ? button
        : MTooltip(message: message, shortcut: shortcut, child: button);
  }
}

class _ButtonSurface extends StatefulWidget {
  const _ButtonSurface({
    required this.onPressed,
    this.onLongPress,
    this.minimumHitSize = 0,
    required this.fill,
    this.activeFill,
    required this.fillWhenDisabled,
    required this.ink,
    this.iconSize,
    required this.shape,
    required this.child,
  });
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final double minimumHitSize;
  final Color fill, ink;
  final double? iconSize;

  /// A solid fill for hover and press (a *Dim role) in place of the overlay.
  final Color? activeFill;
  final bool fillWhenDisabled;
  final ShapeBorder shape;
  final Widget child;

  @override
  State<_ButtonSurface> createState() => _ButtonSurfaceState();
}

class _ButtonSurfaceState extends State<_ButtonSurface> {
  bool _pressed = false;
  bool _hovered = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final onPressed = widget.onPressed;
    final enabled = onPressed != null;
    final activeFill = widget.activeFill;
    final foreground = enabled ? widget.ink : theme.disabledForeground;
    final fill = !enabled && widget.fillWhenDisabled
        ? theme.disabledFill
        : enabled && activeFill != null && (_pressed || _hovered)
        ? activeFill
        : widget.fill;
    Widget button = AnimatedContainer(
      duration: context.motion(theme.motion.fast),
      decoration: ShapeDecoration(shape: widget.shape, color: fill),
      child: MInkWell(
        semanticButton: false,
        shape: widget.shape,
        enabled: enabled,
        onTap: onPressed,
        onLongPress: enabled ? widget.onLongPress : null,
        overlayColor: activeFill != null
            ? MColors.transparent
            : foreground.withValues(alpha: theme.states.pressedOpacity),
        child: IconTheme.merge(
          data: IconThemeData(
            color: foreground,
            size: widget.iconSize ?? theme.density.icon,
          ),
          child: DefaultTextStyle(
            style: theme.typography.labelLarge.withColor(foreground),
            child: widget.child,
          ),
        ),
      ),
    );
    if (activeFill != null && enabled) {
      button = MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Listener(
          onPointerDown: (_) => _setPressed(true),
          onPointerUp: (_) => _setPressed(false),
          onPointerCancel: (_) => _setPressed(false),
          child: button,
        ),
      );
    }
    final target = theme.density.mode == .pointer
        ? widget.minimumHitSize
        : theme.density.hitTarget;
    return Semantics(
      button: true,
      enabled: enabled,
      child: target == 0
          ? button
          : GestureDetector(
              excludeFromSemantics: true,
              behavior: HitTestBehavior.opaque,
              onTap: onPressed,
              onLongPress: enabled ? widget.onLongPress : null,
              child: Stack(
                alignment: Alignment.center,
                fit: StackFit.passthrough,
                children: [
                  SizedBox.square(dimension: target),
                  button,
                ],
              ),
            ),
    );
  }
}

/// Icon color and size for the [MIconButton]s below it, set by bars whose
/// icons read as primary content (the app bar), not secondary hints.
@internal
class MIconButtonScope extends InheritedWidget {
  const MIconButtonScope({
    super.key,
    required this.color,
    required this.iconSize,
    required super.child,
  });

  /// Ink for the plain tone.
  final Color color;
  final double iconSize;

  static MIconButtonScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MIconButtonScope>();

  @override
  bool updateShouldNotify(MIconButtonScope oldWidget) =>
      color != oldWidget.color || iconSize != oldWidget.iconSize;
}
