import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

// Single select is a thumb that slides over the track; multi-select and
// independent segments fill with selected.
class MSegmentGroup extends StatefulWidget {
  final double? height;
  final List<Widget> children;

  final bool _selectOnMove;

  const MSegmentGroup({super.key, this.height, required this.children})
    : _selectOnMove = false;
  const MSegmentGroup._single({this.height, required this.children})
    : _selectOnMove = true;

  static Color trackColor(BuildContext context) => context.theme.colors.fill;

  @override
  State<MSegmentGroup> createState() => _MSegmentGroupState();
}

class _MSegmentGroupState extends State<MSegmentGroup>
    with SingleTickerProviderStateMixin {
  AnimationController? _thumbController;
  AnimationController get _position =>
      _thumbController ??= AnimationController(vsync: this);
  double? _target;

  void _moveThumb(int index) {
    if (index < 0) {
      _target = null;
      _position.stop();
      return;
    }
    final target = index / math.max(1, widget.children.length - 1);
    final duration = context.motion(context.theme.motion.fast);
    if (_target == null || duration == Duration.zero) {
      if (_position.isAnimating || _position.value != target) {
        _position.value = target;
      }
    } else if (_target != target) {
      _position.animateTo(
        target,
        duration: duration,
        curve: Curves.easeOutCubic,
      );
    }
    _target = target;
  }

  final _nodes = <FocusNode>[];
  int? _current;

  @override
  void initState() {
    super.initState();
    _resize();
  }

  @override
  void didUpdateWidget(MSegmentGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    _resize();
  }

  void _resize() {
    while (_nodes.length < widget.children.length) {
      _nodes.add(FocusNode()..addListener(_rememberFocus));
    }
    if (_nodes.length > widget.children.length) {
      final obsolete = _nodes.sublist(widget.children.length);
      _nodes.length = widget.children.length;
      for (final node in obsolete) {
        node.removeListener(_rememberFocus);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final node in obsolete) {
          node.dispose();
        }
      });
    }
  }

  void _rememberFocus() {
    final index = _nodes.indexWhere((node) => node.hasPrimaryFocus);
    if (index >= 0 && index != _current) setState(() => _current = index);
  }

  @override
  void dispose() {
    _thumbController?.dispose();
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  KeyEventResult _navigate(FocusNode _, KeyEvent event) {
    final available = [
      for (final node in _nodes)
        if (node.hasPrimaryFocus ||
            (node.context != null && node.canRequestFocus))
          node,
    ];
    final index = available.indexWhere((node) => node.hasPrimaryFocus);
    if (index < 0) return KeyEventResult.ignored;
    final forward = Directionality.of(context) == TextDirection.ltr ? 1 : -1;
    final key = event.logicalKey;
    final next = switch (key) {
      LogicalKeyboardKey.home => 0,
      LogicalKeyboardKey.end => available.length - 1,
      LogicalKeyboardKey.arrowLeft => (index - forward) % available.length,
      LogicalKeyboardKey.arrowRight => (index + forward) % available.length,
      _ => null,
    };
    if (next == null ||
        !SingleActivator(key).accepts(event, HardwareKeyboard.instance)) {
      return KeyEventResult.ignored;
    }
    if (next != index) {
      final target = available[next];
      target.requestFocus();
      if (widget._selectOnMove) {
        final segment = widget.children[_nodes.indexOf(target)] as MSegment;
        if (segment.onTap != null) {
          if (!segment.selected) MHaptics.selection(context);
          segment.onTap!();
        }
      }
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final density = context.theme.density;
    // A null height keeps the group content-sized (e.g. icon-over-label
    // segments); the radius then follows the default control tier.
    final height = widget.height;
    final padding = density.mode == MuiDensityMode.pointer ? 2.0 : 4.0;
    final radius = BorderRadius.circular(
      MuiRadius.forHeight(height ?? density.controlMd),
    );
    final enabled = [
      for (final (index, child) in widget.children.indexed)
        if (child is! MSegment || child.onTap != null) index,
    ];
    final chosen = widget.children.indexWhere(
      (child) => child is MSegment && child.selected,
    );
    final selected = enabled.where((index) {
      final child = widget.children[index];
      return child is MSegment && child.selected;
    }).firstOrNull;
    final tabIndex = widget._selectOnMove
        ? selected ?? enabled.firstOrNull
        : (enabled.contains(_current)
              ? _current
              : selected ?? enabled.firstOrNull);
    final single = widget._selectOnMove;
    // Touch headers and repeat pickers can be narrower than the preferred
    // inset. Center supplies the extra space before we scale down their text.
    final inset = single ? density.controlSm / 2 : 0.0;
    final minimum = density.mode == .touch ? math.min(inset, 4.0) : inset;
    final slotRadius = MuiRadius.inside(radius, padding);
    final theme = context.theme;
    if (single) _moveThumb(chosen);
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onKeyEvent: _navigate,
      child: _SegmentedTrack(
        height: height,
        padding: padding,
        spacing: single ? 0 : 2,
        preferredExtra: inset - minimum,
        direction: Directionality.of(context),
        position: single ? _position : null,
        track: MuiShape.decoration(
          color: MSegmentGroup.trackColor(context),
          borderRadius: radius,
        ),
        thumb: single && chosen >= 0
            ? MuiShape.decoration(
                color: enabled.isNotEmpty
                    ? theme.colors.thumb
                    : theme.colors.fill,
                borderRadius: slotRadius,
                side:
                    theme.density.mode == .pointer &&
                        theme.brightness == .dark &&
                        enabled.isNotEmpty
                    ? BorderSide(
                        color: theme.colors.divider,
                        strokeAlign: BorderSide.strokeAlignOutside,
                      )
                    : BorderSide.none,
                shadows: enabled.isNotEmpty ? theme.elevations.low : null,
              )
            : null,
        children: [
          for (final (index, child) in widget.children.indexed)
            ExcludeFocusTraversal(
              key: ValueKey(child.key ?? index),
              excluding: index != tabIndex,
              child: _SegmentSlot(
                node: _nodes[index],
                radius: slotRadius,
                single: single,
                inset: minimum,
                child: child,
              ),
            ),
        ],
      ),
    );
  }
}

class _SegmentedTrack extends MultiChildRenderObjectWidget {
  const _SegmentedTrack({
    required this.height,
    required this.padding,
    required this.spacing,
    required this.preferredExtra,
    required this.direction,
    required this.position,
    required this.track,
    required this.thumb,
    required super.children,
  });

  final double? height;
  final double padding, spacing, preferredExtra;
  final TextDirection direction;
  final Animation<double>? position;
  final ShapeDecoration track;
  final ShapeDecoration? thumb;

  @override
  _RenderSegmentedTrack createRenderObject(BuildContext context) =>
      _RenderSegmentedTrack(this);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSegmentedTrack renderObject,
  ) => renderObject.update(this);
}

class _SegmentParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderSegmentedTrack extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SegmentParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SegmentParentData> {
  _RenderSegmentedTrack(this._config);

  _SegmentedTrack _config;
  BoxPainter? _track, _thumb;
  double _slotWidth = 0;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SegmentParentData) {
      child.parentData = _SegmentParentData();
    }
  }

  void update(_SegmentedTrack next) {
    final old = _config;
    _config = next;
    if (old.height != next.height ||
        old.padding != next.padding ||
        old.spacing != next.spacing ||
        old.preferredExtra != next.preferredExtra ||
        old.direction != next.direction) {
      markNeedsLayout();
    }
    if (old.position != next.position && attached) {
      old.position?.removeListener(markNeedsPaint);
      next.position?.addListener(markNeedsPaint);
      markNeedsPaint();
    }
    if (old.track != next.track) {
      _track?.dispose();
      _track = null;
      markNeedsPaint();
    }
    if (old.thumb != next.thumb) {
      _thumb?.dispose();
      _thumb = null;
      markNeedsPaint();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _config.position?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _config.position?.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void dispose() {
    _track?.dispose();
    _thumb?.dispose();
    super.dispose();
  }

  double get _vertical => 2 * _config.padding;
  double get _horizontal =>
      _vertical + math.max(0, childCount - 1) * _config.spacing;
  double _slot(double width) =>
      childCount == 0 ? 0 : math.max(0, width - _horizontal) / childCount;

  double _largest(double Function(RenderBox) measure) {
    var largest = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      largest = math.max(largest, measure(child));
    }
    return largest;
  }

  double _intrinsicWidth(double height, {required bool min}) {
    final inner = math.max(0.0, (_config.height ?? height) - _vertical);
    final content = _largest(
      (child) => min
          ? child.getMinIntrinsicWidth(inner)
          : child.getMaxIntrinsicWidth(inner),
    );
    final extra = min ? 0.0 : 2 * _config.preferredExtra;
    return _horizontal + childCount * (content + extra);
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _intrinsicWidth(height, min: true);
  @override
  double computeMaxIntrinsicWidth(double height) =>
      _intrinsicWidth(height, min: false);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _config.height ??
      _vertical +
          _largest((child) => child.getMinIntrinsicHeight(_slot(width)));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _config.height ??
      _vertical +
          _largest((child) => child.getMaxIntrinsicHeight(_slot(width)));

  (Size, double) _measure(BoxConstraints constraints) {
    final width = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : constraints.constrainWidth(
            computeMaxIntrinsicWidth(constraints.maxHeight),
          );
    final slot = _slot(width);
    // Center expands under a finite maxHeight. Probe with just the slot width
    // before stretching every segment to the tallest natural height.
    final probe = BoxConstraints.tightFor(width: slot);
    final height =
        _config.height ??
        (constraints.hasTightHeight
            ? constraints.maxHeight
            : _vertical +
                  _largest((child) => child.getDryLayout(probe).height));
    return (Size(width, constraints.constrainHeight(height)), slot);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _measure(constraints).$1;

  @override
  void performLayout() {
    final (measured, slot) = _measure(constraints);
    size = measured;
    _slotWidth = slot;
    final tight = BoxConstraints.tightFor(
      width: slot,
      height: math.max(0, size.height - _vertical),
    );
    final rtl = _config.direction == TextDirection.rtl;
    var index = 0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      child.layout(tight);
      final start = _config.padding + index++ * (slot + _config.spacing);
      (child.parentData! as _SegmentParentData).offset = Offset(
        rtl ? size.width - start - slot : start,
        _config.padding,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) {
    final image = ImageConfiguration(
      size: size,
      textDirection: _config.direction,
    );
    (_track ??= _config.track.createBoxPainter(
      markNeedsPaint,
    )).paint(context.canvas, offset, image);
    if (_config.thumb case final thumb?
        when _slotWidth > 0 && size.height > _vertical) {
      final t = _config.position!.value;
      final dx =
          (_config.direction == TextDirection.rtl ? 1 - t : t) *
          _slotWidth *
          (childCount - 1);
      (_thumb ??= thumb.createBoxPainter(markNeedsPaint)).paint(
        context.canvas,
        offset + Offset(_config.padding + dx, _config.padding),
        image.copyWith(size: Size(_slotWidth, size.height - _vertical)),
      );
    }
    defaultPaint(context, offset);
  }
}

class _SegmentSlot extends InheritedWidget {
  const _SegmentSlot({
    required this.node,
    required this.radius,
    required this.single,
    required this.inset,
    required super.child,
  });
  final FocusNode node;
  final BorderRadius radius;
  final bool single;
  final double inset;
  @override
  bool updateShouldNotify(_SegmentSlot oldWidget) =>
      node != oldWidget.node ||
      radius != oldWidget.radius ||
      inset != oldWidget.inset ||
      single != oldWidget.single;
}

class MSegment extends StatelessWidget {
  final bool selected;
  final VoidCallback? onTap;
  final String semanticLabel;
  final Widget child;

  const MSegment({
    super.key,
    this.selected = false,
    required this.onTap,
    required this.semanticLabel,
    required this.child,
  });

  static Color selectedColor(BuildContext context) =>
      context.theme.colors.selected;

  static Color selectedForeground(BuildContext context) =>
      context.theme.colors.onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final slot = context.dependOnInheritedWidgetOfExactType<_SegmentSlot>();
    final radius = slot?.radius ?? BorderRadius.circular(theme.radii.sm);
    final single = slot?.single ?? false;
    final colors = theme.colors;
    final foreground = onTap == null
        ? theme.disabledForeground
        : selected
        ? colors.text
        : colors.textMuted;
    final defaults = DefaultTextStyle.of(context);
    final selectedFill = single ? MColors.transparent : selectedColor(context);
    final handleTap = onTap == null
        ? null
        : () {
            if (!selected) MHaptics.selection(context);
            onTap!();
          };
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      label: semanticLabel,
      child: MInkWell(
        semanticButton: false,
        onTap: handleTap,
        enabled: onTap != null,
        focusNode: slot?.node,
        borderRadius: radius,
        backgroundColor: selected ? selectedFill : null,
        hoverColor: selected ? selectedFill : colors.fillTint,
        pressedColor: selected ? selectedFill : null,
        child: Center(
          child: DefaultTextStyle(
            style: defaults.style.copyWith(color: foreground),
            textAlign: defaults.textAlign,
            softWrap: defaults.softWrap,
            overflow: defaults.overflow,
            maxLines: defaults.maxLines,
            textWidthBasis: defaults.textWidthBasis,
            textHeightBehavior: defaults.textHeightBehavior,
            child: IconTheme.merge(
              data: IconThemeData(color: foreground),
              child: ExcludeSemantics(
                child: single
                    ? Padding(
                        padding: EdgeInsets.symmetric(horizontal: slot!.inset),
                        child: child,
                      )
                    : child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Follows the foreground color of its enclosing [MSegment] (selected or
/// disabled).
class MSegmentText extends StatelessWidget {
  final String text;
  final TextStyle style;

  const MSegmentText(this.text, {super.key, required this.style});

  @override
  Widget build(BuildContext context) {
    final slot = context.dependOnInheritedWidgetOfExactType<_SegmentSlot>();
    return Padding(
      padding: slot?.single == true
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 4),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          maxLines: 1,
          style: style.copyWith(color: IconTheme.of(context).color),
        ),
      ),
    );
  }
}

class MSegmentOption<T> {
  final T value;
  final String label;
  final IconData? icon;

  const MSegmentOption({required this.value, required this.label, this.icon});
}

/// Single-select segmented control; compose [MSegmentGroup] and [MSegment]
/// directly for multi-select, mixed icons, or custom content.
class MSegmentedControl<T> extends StatelessWidget {
  final List<MSegmentOption<T>> options;
  final T selected;

  /// When null, the entire control is disabled.
  final ValueChanged<T>? onChanged;

  final double? height;

  const MSegmentedControl({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final style = context.theme.typography.labelLarge.text;
    final changed = onChanged;
    final density = context.theme.density;
    final minHeight = density.mode == MuiDensityMode.touch
        ? density.hitTarget
        : density.controlMd;
    final scaledHeight =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) *
            (style.height ?? 1.0) +
        8;
    return MSegmentGroup._single(
      height: height ?? (scaledHeight > minHeight ? scaledHeight : minHeight),
      children: [
        for (final option in options)
          MSegment(
            selected: option.value == selected,
            onTap: changed == null ? null : () => changed(option.value),
            semanticLabel: option.label,
            child: option.icon == null
                ? MSegmentText(option.label, style: style)
                : Row(
                    mainAxisSize: .min,
                    spacing: 6,
                    children: [
                      Icon(option.icon, size: 18),
                      Flexible(child: MSegmentText(option.label, style: style)),
                    ],
                  ),
          ),
      ],
    );
  }
}
