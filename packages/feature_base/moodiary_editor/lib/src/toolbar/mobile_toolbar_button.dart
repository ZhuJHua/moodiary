import 'dart:async';

import 'package:flutter/physics.dart';
import 'package:mui/mui.dart';

enum MobileButtonSurface { block, tool, group, tile }

class MobileToolbarButton extends StatefulWidget {
  const MobileToolbarButton({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
    this.surface = .block,
    this.selected = false,
    this.primary = false,
    this.tooltip,
    this.textRole,
  });

  final String label;
  final String? tooltip;
  final MuiTextRole? textRole;
  final VoidCallback? onTap;
  final Widget child;
  final MobileButtonSurface surface;
  final bool selected;
  final bool primary;

  /// Outlines the panel's surfaces in high contrast.
  static BorderSide outline(BuildContext context) =>
      MediaQuery.highContrastOf(context)
      ? BorderSide(color: context.theme.colors.border)
      : .none;

  @override
  State<MobileToolbarButton> createState() => _MobileToolbarButtonState();
}

class _MobileToolbarButtonState extends State<MobileToolbarButton>
    with SingleTickerProviderStateMixin {
  AnimationController? _scale;
  void _press(bool down) {
    final scale = _scale;
    if (scale == null || MediaQuery.disableAnimationsOf(context)) return;
    final motion = context.theme.motion;
    if (down) {
      unawaited(
        scale.animateTo(.97, duration: motion.fast, curve: motion.standard),
      );
    } else {
      unawaited(
        scale.animateWith(
          SpringSimulation(
            motion.springSnappy,
            scale.value,
            1,
            scale.velocity,
            snapToEnd: true,
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _scale?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final block = widget.surface == .block;
    final enabled = widget.onTap != null;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final shape = block
        ? MuiShape.circular(theme.radii.md)
        : const StadiumBorder();
    final (fill, hover, press, foreground) = widget.primary
        ? (
            colors.accent,
            colors.accentHover,
            colors.accentPressed,
            colors.onAccent,
          )
        : widget.selected
        ? (
            colors.sunkenSelected,
            colors.sunkenSelectedPressed,
            colors.sunkenSelectedPressed,
            colors.onSunkenSelected,
          )
        : switch (widget.surface) {
            .block || .tile => (
              colors.thumb,
              colors.thumbHover,
              colors.thumbPressed,
              colors.text,
            ),
            .group => (
              colors.fill,
              colors.fillHover,
              colors.fillPressed,
              colors.text,
            ),
            .tool => (
              colors.fill.withValues(alpha: 0),
              colors.fill,
              colors.fillHover,
              colors.text,
            ),
          };
    final duration = context.motion(theme.motion.fast);

    void tap() {
      MHaptics.selection(context);
      widget.onTap!();
    }

    Widget button = TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: fill),
      duration: duration,
      builder: (context, background, child) => MInkWell(
        shape: shape,
        semanticButton: false,
        enabled: enabled,
        onTap: enabled ? tap : null,
        backgroundColor: background,
        hoverColor: hover,
        pressedColor: press,
        onPressedChanged: block ? _press : null,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: ShapeDecoration(
            shape: shape.copyWith(side: MobileToolbarButton.outline(context)),
          ),
          child: child,
        ),
      ),
      // Not tweened: the press fill changes at once and would hide a fading icon.
      child: IconTheme.merge(
        data: IconThemeData(color: foreground, size: 20),
        child: DefaultTextStyle(
          style: (widget.textRole ?? theme.typography.labelMedium).withColor(
            foreground,
          ),
          // Fading the fill too would leave a hole in the panel.
          child: Opacity(
            opacity: enabled ? 1 : theme.states.disabledOpacity,
            child: widget.child,
          ),
        ),
      ),
    );
    if (block && !reduce) {
      button = ScaleTransition(
        scale: _scale ??= AnimationController.unbounded(vsync: this, value: 1),
        child: button,
      );
    }
    if (widget.tooltip case final tooltip?) {
      button = MTooltip(
        message: tooltip,
        excludeFromSemantics: true,
        child: button,
      );
    }
    return Semantics(
      button: true,
      selected: widget.selected,
      enabled: enabled,
      label: widget.label,
      hint: widget.tooltip == widget.label ? null : widget.tooltip,
      onTap: enabled ? tap : null,
      excludeSemantics: true,
      child: button,
    );
  }
}

class MobileToolIcon extends StatelessWidget {
  const MobileToolIcon({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.primary = false,
    this.tile = false,
    this.minWidth = 40,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool selected;
  final bool primary;
  final bool tile;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    return MobileToolbarButton(
      label: label,
      tooltip: label,
      onTap: onTap,
      selected: selected,
      primary: primary,
      surface: tile ? .tile : .tool,
      child: tile
          ? SizedBox.square(dimension: 48, child: Center(child: Icon(icon)))
          : Container(
              constraints: BoxConstraints(minWidth: minWidth),
              height: 40,
              alignment: .center,
              child: Icon(icon),
            ),
    );
  }
}
