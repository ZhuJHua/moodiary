import 'package:flutter/physics.dart';
import 'package:mui/mui.dart';

enum MFabSize { regular, small }

enum MFabTone { primary, surface }

@visibleForTesting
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
    this.collapseOn,
  });

  final VoidCallback? onPressed;
  final Widget? icon;

  /// Expands the button when present. With an icon, [collapseOn] can hide
  /// the label as its scroll position moves away from the start.
  final Widget? label;
  final MFabSize size;
  final MFabTone tone;
  final Object? heroTag;
  final String? tooltip;
  final ScrollController? collapseOn;

  @override
  State<MFab> createState() => _MFabState();
}

class _MFabState extends State<MFab> with SingleTickerProviderStateMixin {
  late final _scale = AnimationController.unbounded(value: 1, vsync: this);
  bool _pressed = false;
  bool _hovered = false;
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
    if (_pressed == pressed) return;
    setState(() => _pressed = pressed);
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
    final enabled = widget.onPressed != null;
    final foreground = !enabled
        ? theme.disabledForeground
        : primary
        ? colors.onAccent
        : colors.text;
    const elevation = 6.0;
    final radius = BorderRadius.circular(
      small ? MFabMetrics.smallRadius : MFabMetrics.regularRadius,
    );
    final content = extended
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
          );
    final targetElevation = !enabled
        ? 0.0
        : _hovered && !_pressed
        ? elevation + 2
        : elevation;
    Widget button = AnimatedContainer(
      duration: context.motion(theme.motion.themeSwitch),
      curve: Curves.fastOutSlowIn,
      decoration: MuiShape.decoration(
        borderRadius: radius,
        shadows: targetElevation > 0
            ? _fabElevationShadows(colors.shadow, targetElevation)
            : null,
      ),
      child: MInkWell(
        semanticButton: false,
        enabled: enabled,
        backgroundColor: !enabled
            ? theme.disabledFill
            : primary
            ? colors.accent
            : Color.alphaBlend(colors.fill, colors.raised),
        hoverColor: primary
            ? colors.accentHover
            : Color.alphaBlend(colors.fillHover, colors.raised),
        pressedColor: primary
            ? colors.accentPressed
            : Color.alphaBlend(colors.fillPressed, colors.raised),
        onTap: widget.onPressed,
        borderRadius: radius,
        child: Container(
          constraints: extended
              ? BoxConstraints(minWidth: size, minHeight: size)
              : BoxConstraints.tightFor(width: size, height: size),
          padding: extended
              ? EdgeInsets.symmetric(horizontal: theme.spacing.lg)
              : EdgeInsets.zero,
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            child: IconTheme.merge(
              data: IconThemeData(color: foreground),
              child: DefaultTextStyle(
                style: theme.typography.labelLarge.withColor(foreground),
                child: content ?? const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    );
    button = Semantics(
      button: true,
      enabled: enabled,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => _highlight(true) : null,
          onTapUp: enabled ? (_) => _highlight(false) : null,
          onTapCancel: enabled ? () => _highlight(false) : null,
          onTap: widget.onPressed,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: theme.density.hitTarget,
              minHeight: theme.density.hitTarget,
            ),
            child: Align(widthFactor: 1, heightFactor: 1, child: button),
          ),
        ),
      ),
    );
    button = ScaleTransition(scale: _scale, child: button);
    if (widget.tooltip case final tooltip?) {
      final label = widget.label;
      button = MTooltip(
        message: tooltip,
        excludeFromSemantics:
            label is Text && (label.semanticsLabel ?? label.data) == tooltip,
        child: button,
      );
    }
    if (widget.heroTag case final tag?) button = Hero(tag: tag, child: button);
    return button;
  }
}

List<BoxShadow> _fabElevationShadows(Color shadowColor, double elevation) => [
  BoxShadow(
    color: shadowColor.withValues(alpha: shadowColor.a * 0.24),
    blurRadius: elevation * 2,
    offset: Offset(0, elevation * 0.5),
  ),
  BoxShadow(
    color: shadowColor.withValues(alpha: shadowColor.a * 0.14),
    blurRadius: elevation * 0.75,
    offset: Offset(0, elevation * 0.25),
  ),
];
