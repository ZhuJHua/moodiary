import 'package:flutter/physics.dart';
import 'package:mui/mui.dart';

enum MBadgeTone { error, neutral }

abstract final class _BadgeMetrics {
  static const dot = 8.0;
  static const count = 16.0;
  static const outline = 2.0;
  static const peakScale = 1.15;
  static const entryVelocity = 33.0;
}

class MBadge extends StatefulWidget {
  const MBadge({
    super.key,
    this.child,
    this.isVisible = true,
    this.count,
    this.label,
    this.tone = .error,
  }) : _inline = false;
  const MBadge.inline({
    super.key,
    this.count,
    this.label,
    this.isVisible = true,
  }) : child = null,
       tone = .neutral,
       _inline = true;

  final Widget? child, label;
  final bool isVisible, _inline;
  final int? count;
  final MBadgeTone tone;

  @override
  State<MBadge> createState() => _MBadgeState();
}

class _MBadgeState extends State<MBadge> with SingleTickerProviderStateMixin {
  late final _scale = AnimationController.unbounded(vsync: this);
  bool? _target;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(MBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final visible = widget.isVisible;
    final end = visible ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled) {
      _scale.value = end;
    } else if (_target != visible) {
      final spring = context.theme.motion.springSnappy;
      final start = _scale.value;
      if (start == end) {
        _scale.stop();
      } else {
        _scale.animateWith(
          SpringSimulation(
            spring,
            start,
            end,
            visible ? _BadgeMetrics.entryVelocity * (end - start) : 0,
            snapToEnd: true,
          ),
        );
      }
    }
    _target = visible;
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final count = widget.count;
    final content =
        widget.label ??
        (count == null ? null : Text(count > 99 ? '99+' : '$count'));
    final size = content == null ? _BadgeMetrics.dot : _BadgeMetrics.count;
    final error = widget.tone == MBadgeTone.error;
    Widget mark = DefaultTextStyle(
      style: theme.typography.labelSmall.emphasized.withColor(
        widget._inline
            ? colors.textMuted
            : error
            ? colors.danger.onSolid
            : colors.onInverse,
      ),
      child: content ?? const SizedBox.shrink(),
    );
    if (!widget._inline) {
      mark = Container(
        constraints: BoxConstraints(minWidth: size, minHeight: size),
        padding: content == null
            ? null
            : EdgeInsets.symmetric(horizontal: theme.spacing.xs),
        decoration: ShapeDecoration(
          color: !error
              ? colors.inverse
              : content == null
              ? colors.danger.text
              : colors.danger.solid,
          shape: StadiumBorder(
            side: BorderSide(
              color: MSurface.backgroundColorOf(context) ?? colors.background,
              width: _BadgeMetrics.outline,
              strokeAlign: BorderSide.strokeAlignOutside,
            ),
          ),
        ),
        child: Center(widthFactor: 1, heightFactor: 1, child: mark),
      );
    }
    mark = AnimatedBuilder(
      animation: _scale,
      child: mark,
      builder: (context, child) => _scale.value <= 0
          ? const SizedBox.shrink()
          : ExcludeSemantics(
              excluding: !widget.isVisible,
              child: Transform.scale(
                scale: _scale.value.clamp(0, _BadgeMetrics.peakScale),
                child: child,
              ),
            ),
    );
    final child = widget.child;
    if (child == null) return mark;
    final anchor = AlignmentDirectional.topEnd.resolve(
      Directionality.of(context),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: OverflowBox(
              alignment: anchor,
              minWidth: 0,
              minHeight: 0,
              maxWidth: double.infinity,
              maxHeight: double.infinity,
              child: FractionalTranslation(
                translation: Offset(anchor.x / 2, anchor.y / 2),
                child: mark,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
