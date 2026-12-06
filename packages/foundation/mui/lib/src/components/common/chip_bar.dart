import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

class MChipData<T> {
  final T value;
  final String label;
  final IconData? icon;
  final Color? accentColor;

  const MChipData({
    required this.value,
    required this.label,
    this.icon,
    this.accentColor,
  });
}

class MChipBar<T> extends StatefulWidget {
  final List<MChipData<T>> items;
  final T selected;
  final ValueChanged<T> onSelected;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;
  final double height;

  final Color? fadeColor;

  const MChipBar({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
    this.trailing,
    this.padding = const .symmetric(horizontal: 12),
    this.height = 32,
    this.fadeColor,
  });

  @override
  State<MChipBar<T>> createState() => _MChipBarState<T>();
}

class _MChipBarState<T> extends State<MChipBar<T>> {
  final Map<T, GlobalKey> _chipKeys = {};
  final _scroll = ScrollController();
  bool _before = false;
  bool _after = false;

  void _updateEdges(ScrollMetrics metrics) {
    final before = metrics.extentBefore > 0;
    final after = metrics.extentAfter > 0;
    if (before == _before && after == _after) return;
    setState(() {
      _before = before;
      _after = after;
    });
  }

  void _wheel(PointerSignalEvent event) {
    if (event is! PointerScrollEvent ||
        event.kind != PointerDeviceKind.mouse ||
        event.scrollDelta.dx != 0 ||
        event.scrollDelta.dy == 0) {
      return;
    }
    final position = _scroll.position;
    final delta = event.scrollDelta.dy;
    if ((delta > 0 && position.extentAfter == 0) ||
        (delta < 0 && position.extentBefore == 0)) {
      return;
    }
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      position.pointerScroll(delta);
    });
  }

  Widget _arrow(bool forward, Color color) {
    final right = forward == (Directionality.of(context) == TextDirection.ltr);
    final strings = MuiLocalizations.of(context, allowFallback: true);
    final density = context.theme.density;
    return PositionedDirectional(
      start: forward ? null : 0,
      end: forward ? 0 : null,
      top: 0,
      bottom: 0,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: right ? Alignment.centerLeft : Alignment.centerRight,
            end: right ? Alignment.centerRight : Alignment.centerLeft,
            stops: const [0, .35],
            colors: [color.withValues(alpha: 0), color],
          ),
        ),
        child: MInkWell(
          onTap: () {
            final position = _scroll.position;
            final step = position.viewportDimension * (forward ? .8 : -.8);
            _scroll.animateTo(
              (position.pixels + step).clamp(
                position.minScrollExtent,
                position.maxScrollExtent,
              ),
              duration: context.theme.motion.medium,
              curve: Curves.easeOut,
            );
          },
          child: SizedBox(
            width: density.hitTarget,
            child: Icon(
              right ? LucideIcons.chevronRight : LucideIcons.chevronLeft,
              size: density.icon,
              semanticLabel: forward ? strings.nextPage : strings.previousPage,
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MChipBar<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealSelected());
    }
  }

  void _revealSelected() {
    if (!mounted) return;
    final chipContext = _chipKeys[widget.selected]?.currentContext;
    if (chipContext == null) return;
    Scrollable.ensureVisible(
      chipContext,
      alignment: 0.5,
      duration: context.theme.motion.medium,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final fade = widget.fadeColor ?? context.theme.colors.surface;
    final values = {for (final it in widget.items) it.value};
    _chipKeys.removeWhere((k, _) => !values.contains(k));

    final pointer = context.theme.density.mode == MuiInputMode.pointer;
    final height = pointer ? context.theme.density.controlSm : widget.height;
    Widget list = ListView(
      controller: _scroll,
      scrollDirection: .horizontal,
      padding: widget.padding,
      children: [
        for (var i = 0; i < widget.items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Center(child: _chip(context, widget.items[i], height)),
        ],
        const SizedBox(width: 4),
      ],
    );
    if (pointer) {
      list = NotificationListener<ScrollMetricsNotification>(
        onNotification: (notification) {
          _updateEdges(notification.metrics);
          return false;
        },
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (notification) {
            _updateEdges(notification.metrics);
            return false;
          },
          child: list,
        ),
      );
    }
    final stack = Stack(
      children: [
        list,
        if (!pointer)
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            child: IgnorePointer(
              child: Container(
                width: 20,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [fade.withValues(alpha: 0), fade],
                  ),
                ),
              ),
            ),
          ),
        if (pointer && _before) _arrow(false, fade),
        if (pointer && _after) _arrow(true, fade),
      ],
    );
    final scroller = pointer
        ? Listener(onPointerSignal: _wheel, child: stack)
        : stack;

    return SizedBox(
      height: height,
      child: widget.trailing == null
          ? scroller
          : Row(
              children: [
                Expanded(child: scroller),
                widget.trailing!,
              ],
            ),
    );
  }

  Widget _chip(BuildContext context, MChipData<T> item, double height) {
    final key = _chipKeys.putIfAbsent(item.value, GlobalKey.new);
    final scheme = context.theme.colors;
    final dark = context.theme.isDark;
    final selected = widget.selected == item.value;
    final color = item.accentColor;

    final Color bg;
    final Color fg;
    if (!selected) {
      bg = scheme.surfaceContainerHigh;
      fg = scheme.onSurfaceVariant;
    } else if (color == null) {
      bg = scheme.secondaryContainer;
      fg = scheme.onSecondaryContainer;
    } else {
      bg = .alphaBlend(
        color.withValues(alpha: dark ? 0.30 : 0.16),
        scheme.surfaceContainerHigh,
      );
      fg = categoryTextColor(color, dark: dark);
    }

    return KeyedSubtree(
      key: key,
      child: AnimatedContainer(
        duration: context.theme.motion.enter,
        curve: Curves.easeOut,
        height: height,
        decoration: ShapeDecoration(color: bg, shape: const StadiumBorder()),
        child: MInkWell(
          shape: const StadiumBorder(),
          onTap: () {
            HapticFeedback.selectionClick();
            widget.onSelected(item.value);
          },
          child: Padding(
            padding: const .symmetric(horizontal: 13),
            child: Row(
              mainAxisSize: .min,
              children: [
                if (item.icon != null) ...[
                  Icon(
                    item.icon,
                    size: context.theme.density.mode == MuiInputMode.pointer
                        ? 14
                        : 16,
                    color: fg,
                  ),
                  const SizedBox(width: 6),
                ] else if (color != null) ...[
                  AnimatedContainer(
                    duration: context.theme.motion.enter,
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(color: color, shape: .circle),
                  ),
                  const SizedBox(width: 6),
                ],
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: AnimatedDefaultTextStyle(
                    duration: context.theme.motion.enter,
                    style: selected
                        ? (color == null
                              ? context
                                    .theme
                                    .typography
                                    .labelMedium
                                    .emphasized
                                    .onSecondaryContainer
                              : context
                                    .theme
                                    .typography
                                    .labelMedium
                                    .emphasized
                                    .onSecondaryContainer
                                    .copyWith(color: fg))
                        : context.theme.typography.labelMedium.onSurfaceVariant,
                    child: Text(item.label, maxLines: 1, overflow: .ellipsis),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
