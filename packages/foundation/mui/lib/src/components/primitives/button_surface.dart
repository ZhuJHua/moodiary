import 'package:flutter/foundation.dart' show internal;
import 'package:mui/mui.dart';

@internal
class ButtonSurface extends StatelessWidget {
  const ButtonSurface({
    super.key,
    required this.onTap,
    this.onLongPress,
    this.focusNode,
    required this.fill,
    this.hoverFill,
    this.pressedFill,
    this.overlayColor,
    this.fillWhenDisabled = true,
    this.shape,
    this.borderRadius,
    required this.child,
  });

  final VoidCallback? onTap, onLongPress;
  final FocusNode? focusNode;
  final Color fill;
  final Color? hoverFill, pressedFill, overlayColor;
  final bool fillWhenDisabled;
  final ShapeBorder? shape;
  final BorderRadius? borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final background = onTap == null && fillWhenDisabled
        ? context.theme.disabledFill
        : fill;
    final overlay = overlayColor != null;
    return MInkWell(
      semanticButton: false,
      enabled: onTap != null,
      onTap: onTap,
      onLongPress: onTap != null ? onLongPress : null,
      focusNode: focusNode,
      shape: shape,
      borderRadius: borderRadius,
      backgroundColor: overlay ? null : background,
      hoverColor: hoverFill,
      pressedColor: pressedFill,
      overlayColor: overlayColor,
      child: DecoratedBox(
        decoration: shape != null
            ? ShapeDecoration(shape: shape!, color: overlay ? background : null)
            : MuiShape.decoration(
                borderRadius: borderRadius ?? BorderRadius.zero,
                color: overlay ? background : null,
              ),
        child: child,
      ),
    );
  }
}
