import 'package:mui/mui.dart';

enum MButtonVariant { filled, tonal, outlined, plain, danger }

class MButton extends StatelessWidget {
  const MButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = .filled,
    this.size = .md,
    this.icon,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final MButtonVariant variant;
  final MButtonSize size;
  final Widget? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final density = theme.density;
    final height = size.heightFor(density);
    final (fill, ink) = switch (variant) {
      .filled => (colors.primary, colors.onPrimary),
      .tonal => (colors.secondaryContainer, colors.onSecondaryContainer),
      .danger => (Colors.transparent, colors.error),
      .outlined || .plain => (Colors.transparent, colors.onSurface),
    };
    return _ButtonSurface(
      onPressed: busy ? null : onPressed,
      fill: fill,
      activeFill: variant == .filled ? theme.dim.primary : null,
      ink: ink,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MuiRadius.forHeight(height)),
        side: variant == .outlined && onPressed != null && !busy
            ? BorderSide(
                color: colors.outlineVariant,
                width: theme.borders.thin,
              )
            : BorderSide.none,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: size.paddingFor(density)),
          child: Row(
            mainAxisSize: .min,
            mainAxisAlignment: .center,
            spacing: 6,
            children: [
              if (busy)
                SizedBox.square(
                  dimension: density.icon,
                  child: Builder(
                    builder: (context) => CircularProgressIndicator(
                      strokeWidth: 2,
                      color: IconTheme.of(context).color,
                    ),
                  ),
                )
              else
                ?icon,
              Flexible(child: Text(label)),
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
  });

  final Widget icon;
  final VoidCallback? onPressed;
  final MIconButtonSize size;
  final MIconButtonShape? shape;
  final MCircleButtonTone tone;
  final String? tooltip;
  final ShortcutActivator? shortcut;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final density = theme.density;
    final colors = theme.colors;
    final height = size == .sm ? density.controlSm : density.controlMd;
    final outline =
        shape ??
        (density.mode == .pointer
            ? MIconButtonShape.square
            : MIconButtonShape.circle);
    final (fill, ink) = switch (tone) {
      .filled => (colors.primary, colors.onPrimary),
      .tonal => (colors.secondaryContainer, colors.onSecondaryContainer),
      .plain => (Colors.transparent, colors.onSurfaceVariant),
      .overlay => (colors.scrim.withValues(alpha: 0.54), theme.onMedia),
    };
    final button = _ButtonSurface(
      onPressed: onPressed,
      fill: fill,
      activeFill: tone == .filled ? theme.dim.primary : null,
      ink: ink,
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
    required this.fill,
    this.activeFill,
    required this.ink,
    required this.shape,
    required this.child,
  });
  final VoidCallback? onPressed;
  final Color fill, ink;

  /// A solid fill for hover and press (a *Dim role) in place of the overlay.
  final Color? activeFill;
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
    final foreground = enabled
        ? widget.ink
        : theme.colors.onSurface.withValues(
            alpha: theme.states.disabledOpacity,
          );
    final fill = !enabled
        ? theme.colors.onSurface.withValues(
            alpha: theme.states.disabledContainerOpacity,
          )
        : activeFill != null && (_pressed || _hovered)
        ? activeFill
        : widget.fill;
    Widget button = AnimatedContainer(
      duration: theme.motion.fast,
      decoration: ShapeDecoration(shape: widget.shape, color: fill),
      child: MInkWell(
        shape: widget.shape,
        enabled: enabled,
        onTap: onPressed,
        overlayColor: activeFill != null
            ? Colors.transparent
            : foreground.withValues(alpha: theme.states.pressedOpacity),
        child: IconTheme.merge(
          data: IconThemeData(color: foreground, size: theme.density.icon),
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
    final target = theme.density.hitTarget;
    return Semantics(
      button: true,
      enabled: enabled,
      child: theme.density.mode == .pointer
          ? button
          : GestureDetector(
              excludeFromSemantics: true,
              behavior: HitTestBehavior.opaque,
              onTap: onPressed,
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
