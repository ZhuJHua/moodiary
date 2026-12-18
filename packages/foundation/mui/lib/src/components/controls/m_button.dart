import 'dart:math' as math;

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/rendering.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/components/primitives/button_surface.dart';

enum MButtonVariant {
  filled,
  tonal,
  neutral,
  outlined,
  plain,
  danger,
  dangerSubtle,
  dangerFilled,
}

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
    final danger = colors.danger;
    final (fill, hover, pressed, ink) = switch (variant) {
      .filled => (
        colors.accent,
        colors.accentHover,
        colors.accentPressed,
        colors.onAccent,
      ),
      .tonal => (
        colors.accentSoft,
        colors.accentSoftHover,
        colors.accentSoftPressed,
        colors.onAccentSoft,
      ),
      .neutral => (
        colors.fill,
        colors.fillHover,
        colors.fillPressed,
        colors.text,
      ),
      .outlined => (
        MColors.transparent,
        colors.accentSoftSubtle,
        colors.accentSoft,
        colors.accentText,
      ),
      .plain => (
        MColors.transparent,
        colors.accentSoft,
        colors.accentSoftHover,
        colors.accentText,
      ),
      .danger => (
        MColors.transparent,
        danger.subtle,
        danger.subtleHover,
        danger.text,
      ),
      .dangerSubtle => (
        danger.subtle,
        danger.subtleHover,
        danger.subtlePressed,
        danger.text,
      ),
      .dangerFilled => (
        danger.solid,
        danger.solidHover,
        danger.solidPressed,
        danger.onSolid,
      ),
    };
    final enabled = onPressed != null && !busy;
    final outlineInk = foregroundColor;
    return _ButtonTarget(
      onPressed: enabled ? onPressed : null,
      fill: fill,
      hoverFill: hover,
      pressedFill: pressed,
      fillWhenDisabled:
          variant != .plain && variant != .danger && variant != .outlined,
      ink: foregroundColor ?? ink,
      shape: MuiShape.rounded(
        BorderRadius.circular(MuiRadius.forHeight(height)),
        side: variant == .outlined
            ? BorderSide(
                color: !enabled
                    ? colors.border
                    : outlineInk == null
                    ? colors.accentBorderHover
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

enum MIconButtonTone { plain, filled, tonal, overlay, selected }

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
    final (fill, hover, pressed, ink) = switch (tone) {
      .selected => (
        colors.selected,
        colors.selected,
        colors.fillPressed,
        colors.text,
      ),
      .filled => (
        colors.accent,
        colors.accentHover,
        colors.accentPressed,
        colors.onAccent,
      ),
      .tonal => (
        colors.fill,
        colors.fillHover,
        colors.fillPressed,
        colors.textMuted,
      ),
      .plain => (
        MColors.transparent,
        colors.fill,
        colors.fillHover,
        scope?.color ?? colors.textMuted,
      ),
      .overlay => (
        colors.scrim.withValues(alpha: 0.54),
        null,
        null,
        colors.onMedia,
      ),
    };
    final foreground = foregroundColor ?? ink;
    final button = _ButtonTarget(
      onPressed: onPressed,
      onLongPress: onLongPress,
      fill: fill,
      hoverFill: hover,
      pressedFill: pressed,
      overlayColor: tone == .overlay
          ? foreground.withValues(
              alpha: foreground.a * theme.states.pressedOpacity,
            )
          : null,
      fillWhenDisabled: tone != .plain,
      ink: foreground,
      iconSize: scope?.iconSize,
      shape: outline == .circle
          ? const CircleBorder()
          : MuiShape.rounded(
              BorderRadius.circular(MuiRadius.forHeight(height)),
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
    required this.fill,
    required this.hoverFill,
    required this.pressedFill,
    this.overlayColor,
    required this.fillWhenDisabled,
    required this.ink,
    this.iconSize,
    required this.shape,
    required this.child,
  });
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final Color fill, ink;
  final double? iconSize;

  final Color? hoverFill, pressedFill, overlayColor;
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
      overlayColor: overlayColor,
      fill: fill,
      fillWhenDisabled: fillWhenDisabled,
      hoverFill: hoverFill,
      pressedFill: pressedFill,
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
    return Semantics(
      button: true,
      enabled: enabled,
      child: _ButtonHitBox(minSize: theme.density.hitTarget, child: button),
    );
  }
}

/// Centers [child] inside a hit target of at least [minSize] (clamped to parent
/// constraints) and forwards pointer hits in the expanded margin directly into
/// [child] so [MInkWell] owns both gestures and press visual feedback.
class _ButtonHitBox extends SingleChildRenderObjectWidget {
  const _ButtonHitBox({required this.minSize, required super.child});

  final double minSize;

  @override
  _RenderButtonHitBox createRenderObject(BuildContext context) =>
      _RenderButtonHitBox(minSize);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderButtonHitBox renderObject,
  ) {
    renderObject.minSize = minSize;
  }
}

class _RenderButtonHitBox extends RenderShiftedBox {
  _RenderButtonHitBox(this._minSize) : super(null);

  double _minSize;
  double get minSize => _minSize;
  set minSize(double value) {
    if (_minSize == value) return;
    _minSize = value;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      math.max(super.computeMinIntrinsicWidth(height), _minSize);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      math.max(super.computeMaxIntrinsicWidth(height), _minSize);

  @override
  double computeMinIntrinsicHeight(double width) =>
      math.max(super.computeMinIntrinsicHeight(width), _minSize);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      math.max(super.computeMaxIntrinsicHeight(width), _minSize);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final childSize = child?.getDryLayout(constraints) ?? Size.zero;
    return constraints.constrain(
      Size(
        math.max(childSize.width, _minSize),
        math.max(childSize.height, _minSize),
      ),
    );
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.constrain(Size.square(_minSize));
      return;
    }
    child.layout(constraints, parentUsesSize: true);
    size = constraints.constrain(
      Size(
        math.max(child.size.width, _minSize),
        math.max(child.size.height, _minSize),
      ),
    );
    (child.parentData! as BoxParentData).offset = Offset(
      (size.width - child.size.width) / 2,
      (size.height - child.size.height) / 2,
    );
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    final child = this.child;
    if (child == null || child.size.isEmpty) return false;
    final offset = (child.parentData! as BoxParentData).offset;
    final childPosition = position - offset;
    if ((Offset.zero & child.size).contains(childPosition) &&
        result.addWithPaintOffset(
          offset: offset,
          position: position,
          hitTest: (result, transformed) =>
              child.hitTest(result, position: transformed),
        )) {
      return true;
    }
    // Forward hits in the expanded margin (or outside clipped corners such as
    // CircleBorder) to child's center so MInkWell owns gestures and feedback.
    final center = child.size.center(Offset.zero);
    return result.addWithPaintOffset(
      offset: position - center,
      position: position,
      hitTest: (result, transformed) =>
          child.hitTest(result, position: transformed),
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
