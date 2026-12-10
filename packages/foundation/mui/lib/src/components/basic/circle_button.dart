import 'package:mui/mui.dart';
import 'package:mui/src/components/basic/ink_well.dart' show ButtonSurface;

enum MCircleButtonTone { filled, tonal, plain, overlay }

class MCircleButton extends StatelessWidget {
  final Widget icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final MCircleButtonTone tone;

  final double size;

  final double? iconSize;

  final bool elevated;

  const MCircleButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.tone = MCircleButtonTone.filled,
    this.size = 40,
    this.iconSize,
    this.elevated = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final scheme = theme.colors;
    final states = theme.states;
    final enabled = onPressed != null;

    final (background, hover, pressed, foreground) = switch (tone) {
      .filled => (
        scheme.primary,
        scheme.primaryHover,
        scheme.primaryHover,
        scheme.onPrimary,
      ),
      .tonal => (
        scheme.fill,
        scheme.fillHover,
        scheme.fillPressed,
        scheme.textMuted,
      ),
      .plain => (
        MColors.transparent,
        scheme.fill,
        scheme.fillHover,
        scheme.textMuted,
      ),
      .overlay => (scheme.overlay, null, null, scheme.text),
    };

    final ink = enabled ? foreground : theme.disabledForeground;

    Widget button = ButtonSurface(
      shape: const CircleBorder(),
      onTap: onPressed,
      fill: background,
      hoverFill: hover,
      pressedFill: pressed,
      fillWhenDisabled: tone != .plain,
      overlayColor: tone == .overlay
          ? ink.withValues(alpha: states.pressedOpacity)
          : null,
      child: SizedBox.square(
        dimension: size,
        child: IconTheme.merge(
          data: IconThemeData(
            size:
                iconSize ??
                (theme.density.mode == MuiDensityMode.pointer
                    ? theme.density.icon
                    : size * 0.45),
            color: ink,
          ),
          child: Center(child: icon),
        ),
      ),
    );
    if (elevated && enabled) {
      button = DecoratedBox(
        decoration: ShapeDecoration(
          shape: const CircleBorder(),
          shadows: theme.elevations.high,
        ),
        child: button,
      );
    }

    final message = tooltip;
    if (message != null) {
      button = MTooltip(
        message: message,
        excludeFromSemantics: true,
        child: button,
      );
    }
    return Semantics(
      button: true,
      enabled: enabled,
      label: tooltip,
      child: button,
    );
  }
}
