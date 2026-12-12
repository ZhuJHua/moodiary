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

class _MSegmentGroupState extends State<MSegmentGroup> {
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
    final slotRadius = MuiRadius.inside(radius, padding);
    final row = Row(
      crossAxisAlignment: .stretch,
      spacing: single ? 0 : 2,
      children: [
        for (final (index, child) in widget.children.indexed)
          Expanded(
            key: ValueKey(child.key ?? index),
            child: ExcludeFocusTraversal(
              excluding: index != tabIndex,
              child: _SegmentSlot(
                node: _nodes[index],
                radius: slotRadius,
                single: single,
                child: child,
              ),
            ),
          ),
      ],
    );
    Widget content = !single || chosen < 0
        ? row
        : Stack(
            fit: .expand,
            children: [
              _Thumb(
                index: chosen,
                count: widget.children.length,
                enabled: enabled.isNotEmpty,
                radius: slotRadius,
              ),
              row,
            ],
          );
    if (height == null) {
      content = IntrinsicHeight(child: content);
    }
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onKeyEvent: _navigate,
      child: Container(
        height: height,
        padding: EdgeInsets.all(padding),
        decoration: MuiShape.decoration(
          color: MSegmentGroup.trackColor(context),
          borderRadius: radius,
        ),
        child: content,
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({
    required this.index,
    required this.count,
    required this.enabled,
    required this.radius,
  });

  final int index, count;
  final bool enabled;
  final BorderRadius radius;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return AnimatedAlign(
      alignment: AlignmentDirectional(
        count == 1 ? 0 : 2 * index / (count - 1) - 1,
        0,
      ),
      duration: context.motion(theme.motion.fast),
      curve: Curves.easeOutCubic,
      child: FractionallySizedBox(
        widthFactor: 1 / count,
        heightFactor: 1,
        child: DecoratedBox(
          decoration: MuiShape.decoration(
            color: enabled ? theme.colors.thumb : theme.colors.fill,
            borderRadius: radius,
            shadows: enabled ? theme.elevations.low : null,
          ),
        ),
      ),
    );
  }
}

class _SegmentSlot extends InheritedWidget {
  const _SegmentSlot({
    required this.node,
    required this.radius,
    required this.single,
    required super.child,
  });
  final FocusNode node;
  final BorderRadius radius;
  final bool single;
  @override
  bool updateShouldNotify(_SegmentSlot oldWidget) =>
      node != oldWidget.node ||
      radius != oldWidget.radius ||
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
      excludeSemantics: true,
      onTap: handleTap,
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
          child: DefaultTextStyle.merge(
            style: DefaultTextStyle.of(context).style
                .copyWith(color: foreground),
            child: IconTheme.merge(
              data: IconThemeData(color: foreground),
              child: child,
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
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
