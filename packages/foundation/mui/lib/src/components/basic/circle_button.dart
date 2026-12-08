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

    final (Color background, Color foreground) = switch (tone) {
      MCircleButtonTone.filled => (scheme.accent, scheme.onAccent),
      MCircleButtonTone.tonal => (scheme.selected, scheme.onSelected),
      MCircleButtonTone.plain => (scheme.fillStrong, scheme.textMuted),
      MCircleButtonTone.overlay => (scheme.overlay, scheme.text),
    };

    final ink = enabled ? foreground : theme.disabledForeground;

    Widget button = ButtonSurface(
      shape: const CircleBorder(),
      onTap: onPressed,
      fill: background,
      activeFill: tone == MCircleButtonTone.filled ? scheme.accentHover : null,
      overlayColor: ink.withValues(alpha: states.pressedOpacity),
      duration: context.motion(theme.motion.fast),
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
