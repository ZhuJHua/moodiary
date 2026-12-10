import 'package:flutter/foundation.dart' show internal;
import 'package:mui/mui.dart';
import 'package:mui/src/components/basic/ink_well.dart' show ButtonSurface;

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
    final outlineInk = foregroundColor;
    return _ButtonTarget(
      onPressed: busy ? null : onPressed,
      fill: fill,
      activeFill: variant == .filled ? theme.colors.accentHover : null,
      fillWhenDisabled: variant != .plain && variant != .danger,
      ink: foregroundColor ?? ink,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MuiRadius.forHeight(height)),
        side: variant == .outlined && onPressed != null && !busy
            ? BorderSide(
                color: outlineInk == null
                    ? colors.divider
                    : outlineInk.withValues(alpha: outlineInk.a * 0.5),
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

enum MIconButtonTone { plain, filled, tonal, overlay }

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
  final MIconButtonTone tone;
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
    final button = _ButtonTarget(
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
    final iconWidget = icon;
    if (message == null) return button;
    return MTooltip(
      message: message,
      shortcut: shortcut,
      excludeFromSemantics:
          iconWidget is Icon && iconWidget.semanticLabel == message,
      child: button,
    );
  }
}

class _ButtonTarget extends StatelessWidget {
  const _ButtonTarget({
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

  final Color? activeFill;
  final bool fillWhenDisabled;
  final ShapeBorder shape;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final enabled = onPressed != null;
    final foreground = enabled ? ink : theme.disabledForeground;
    final button = ButtonSurface(
      shape: shape,
      onTap: onPressed,
      onLongPress: onLongPress,
      overlayColor: foreground.withValues(
        alpha: foreground.a * theme.states.pressedOpacity,
      ),
      fill: fill,
      fillWhenDisabled: fillWhenDisabled,
      activeFill: activeFill,
      duration: context.motion(theme.motion.fast),
      child: IconTheme.merge(
        data: IconThemeData(
          color: foreground,
          size: iconSize ?? theme.density.icon,
        ),
        child: DefaultTextStyle(
          style: theme.typography.labelLarge.withColor(foreground),
          child: child,
        ),
      ),
    );
    final target = theme.density.mode == .pointer
        ? minimumHitSize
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
              onLongPress: enabled ? onLongPress : null,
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
