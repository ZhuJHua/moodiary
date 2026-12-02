import 'package:flutter/physics.dart';
import 'package:mui/mui.dart';

enum MFabSize { regular, small, extended }

enum MFabTone { primary, surface }

abstract final class MFabMetrics {
  static const regular = 56.0;
  static const small = 40.0;
  static const regularRadius = 16.0;
  static const smallRadius = 12.0;
  static const pressedScale = 0.94;
}

class _DefaultHeroTag {
  const _DefaultHeroTag();
}

class MFab extends StatefulWidget {
  const MFab({
    super.key,
    required this.onPressed,
    this.icon,
    this.label,
    this.size = .regular,
    this.tone = .primary,
    this.heroTag = const _DefaultHeroTag(),
    this.tooltip,
    this.elevation,
    this.foregroundColor,
    this.collapseOn,
  });

  final VoidCallback? onPressed;
  final Widget? icon, label;
  final MFabSize size;
  final MFabTone tone;
  final Object? heroTag;
  final String? tooltip;
  final double? elevation;
  final Color? foregroundColor;
  final ScrollController? collapseOn;

  @override
  State<MFab> createState() => _MFabState();
}

class _MFabState extends State<MFab> with SingleTickerProviderStateMixin {
  late final _scale = AnimationController.unbounded(value: 1, vsync: this);
  bool _pressed = false;
  bool _collapsed = false;

  @override
  void initState() {
    super.initState();
    _attach();
  }

  void _attach() {
    widget.collapseOn?.addListener(_scroll);
    _collapsed = _awayFromStart;
  }

  bool get _awayFromStart {
    final controller = widget.collapseOn;
    if (controller == null) return false;
    if (!controller.hasClients) return controller.initialScrollOffset > 0;
    return controller.positions.any(
      (position) =>
          position.hasPixels &&
          position.pixels >
              (position.hasContentDimensions ? position.minScrollExtent : 0),
    );
  }

  void _scroll() {
    final collapsed = _awayFromStart;
    if (_collapsed != collapsed) setState(() => _collapsed = collapsed);
  }

  @override
  void didUpdateWidget(MFab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.collapseOn != widget.collapseOn) {
      oldWidget.collapseOn?.removeListener(_scroll);
      _attach();
    }
    if (widget.onPressed == null && _pressed) _highlight(false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled) {
      _scale.value = 1;
    }
  }

  void _highlight(bool pressed) {
    _pressed = pressed;
    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled) {
      return;
    }
    _scale.animateWith(
      SpringSimulation(
        context.theme.motion.springSnappy,
        _scale.value,
        pressed ? MFabMetrics.pressedScale : 1,
        _scale.velocity,
        snapToEnd: true,
      ),
    );
  }

  @override
  void dispose() {
    widget.collapseOn?.removeListener(_scroll);
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final extended =
        widget.label != null && (!_collapsed || widget.icon == null);
    final small = widget.size == MFabSize.small && !extended;
    final size = small ? MFabMetrics.small : MFabMetrics.regular;
    final primary = widget.tone == MFabTone.primary;
    final foreground =
        widget.foregroundColor ??
        (primary ? colors.onPrimaryContainer : colors.primary);
    final elevation = widget.elevation ?? 6.0;
    Widget button = RawMaterialButton(
      onPressed: widget.onPressed,
      onHighlightChanged: _highlight,
      textStyle: theme.typography.labelLarge.withColor(foreground),
      fillColor: primary
          ? colors.primaryContainer
          : colors.surfaceContainerHigh,
      elevation: elevation,
      focusElevation: elevation,
      hoverElevation: elevation + 2.0,
      highlightElevation: elevation,
      constraints: extended
          ? BoxConstraints(minWidth: size, minHeight: size)
          : BoxConstraints.tightFor(width: size, height: size),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(
          small ? MFabMetrics.smallRadius : MFabMetrics.regularRadius,
        ),
      ),
      materialTapTargetSize: theme.density.hitTarget > size
          ? .padded
          : .shrinkWrap,
      padding: extended
          ? EdgeInsets.symmetric(horizontal: theme.spacing.lg)
          : EdgeInsets.zero,
      child: extended
          ? Row(
              mainAxisSize: MainAxisSize.min,
              spacing: theme.spacing.sm,
              children: [
                ?widget.icon,
                Flexible(child: widget.label!),
              ],
            )
          : widget.label == null
          ? widget.icon
          : Stack(
              alignment: Alignment.center,
              children: [
                widget.icon!,
                Positioned.fill(
                  child: ExcludeFocus(
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: 0,
                        alwaysIncludeSemantics: true,
                        child: FittedBox(child: widget.label),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
    button = ScaleTransition(scale: _scale, child: button);
    if (widget.tooltip case final tooltip?) {
      button = Tooltip(message: tooltip, child: button);
    }
    if (widget.heroTag case final tag?) button = Hero(tag: tag, child: button);
    return button;
  }
}
