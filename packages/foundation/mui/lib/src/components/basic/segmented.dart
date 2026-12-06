import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

// 色调分段：surfaceContainerHigh 的轨道里嵌 secondaryContainer 的选中块。
// 与 material 的 SegmentedButton（描边 + 勾选图标）是两种视觉，按场景选用。
class MSegmentGroup extends StatefulWidget {
  final double? height;
  final List<Widget> children;

  final bool _selectOnMove;

  const MSegmentGroup({super.key, this.height, required this.children})
    : _selectOnMove = false;
  const MSegmentGroup._single({this.height, required this.children})
    : _selectOnMove = true;

  static Color trackColor(BuildContext context) =>
      context.theme.colors.surfaceContainerHigh;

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
    while (_nodes.length > widget.children.length) {
      _nodes.removeLast().dispose();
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
    if (event is KeyUpEvent) return KeyEventResult.ignored;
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
    if (next == null) return KeyEventResult.ignored;
    if (next != index) {
      final target = available[next];
      target.requestFocus();
      if (widget._selectOnMove) {
        (widget.children[_nodes.indexOf(target)] as MSegment).onTap?.call();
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
    final padding = density.mode == MuiInputMode.pointer ? 2.0 : 4.0;
    final radius = BorderRadius.circular(
      MuiRadius.forHeight(height ?? density.controlMd),
    );
    final enabled = [
      for (final (index, child) in widget.children.indexed)
        if (child is! MSegment || child.onTap != null) index,
    ];
    final selected = enabled.where((index) {
      final child = widget.children[index];
      return child is MSegment && child.selected;
    }).firstOrNull;
    final tabIndex = widget._selectOnMove
        ? selected ?? enabled.firstOrNull
        : (enabled.contains(_current)
              ? _current
              : selected ?? enabled.firstOrNull);
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onKeyEvent: _navigate,
      child: Container(
        height: height,
        padding: EdgeInsets.all(padding),
        decoration: BoxDecoration(
          color: MSegmentGroup.trackColor(context),
          borderRadius: radius,
        ),
        child: Row(
          crossAxisAlignment: .stretch,
          spacing: 2,
          children: [
            for (final (index, child) in widget.children.indexed)
              Expanded(
                key: ValueKey(child.key ?? index),
                child: ExcludeFocusTraversal(
                  excluding: index != tabIndex,
                  child: _SegmentSlot(
                    node: _nodes[index],
                    radius: MuiRadius.inside(radius, padding),
                    child: child,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SegmentSlot extends InheritedWidget {
  const _SegmentSlot({
    required this.node,
    required this.radius,
    required super.child,
  });
  final FocusNode node;
  final BorderRadius radius;
  @override
  bool updateShouldNotify(_SegmentSlot oldWidget) =>
      node != oldWidget.node || radius != oldWidget.radius;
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
      context.theme.colors.secondaryContainer;

  static Color selectedForeground(BuildContext context) =>
      context.theme.colors.onSecondaryContainer;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final slot = context.dependOnInheritedWidgetOfExactType<_SegmentSlot>();
    final radius = slot?.radius ?? BorderRadius.circular(theme.radii.sm);
    final colors = theme.colors;
    final foreground = onTap == null
        ? colors.onSurface.withValues(alpha: theme.states.disabledOpacity)
        : selected
        ? selectedForeground(context)
        : colors.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      label: semanticLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: MInkWell(
        semanticButton: false,
        onTap: onTap,
        enabled: onTap != null,
        focusNode: slot?.node,
        borderRadius: radius,
        child: Container(
          alignment: .center,
          decoration: BoxDecoration(
            color: selected ? selectedColor(context) : null,
            borderRadius: radius,
          ),
          child: IconTheme.merge(
            data: IconThemeData(color: foreground),
            child: child,
          ),
        ),
      ),
    );
  }
}

// 跟随所在 MSegment 的前景色（选中 / 禁用）
class MSegmentText extends StatelessWidget {
  final String text;
  final TextStyle style;

  const MSegmentText(this.text, {super.key, required this.style});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: .ellipsis,
      style: style.copyWith(color: IconTheme.of(context).color),
    );
  }
}

class MSegmentOption<T> {
  final T value;
  final String label;
  final IconData? icon;

  const MSegmentOption({required this.value, required this.label, this.icon});
}

// 单选的常用形态；多选、混排图标与自定义内容直接组合 MSegmentGroup + MSegment
class MSegmentedControl<T> extends StatelessWidget {
  final List<MSegmentOption<T>> options;
  final T selected;

  // 为 null 时整组禁用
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
    final style = context.theme.typography.labelLarge.onSurface;
    final changed = onChanged;
    final density = context.theme.density;
    final minHeight = density.mode == MuiInputMode.touch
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
