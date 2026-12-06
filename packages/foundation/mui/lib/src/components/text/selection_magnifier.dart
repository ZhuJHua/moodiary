import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:mui/mui.dart';

const mTextMagnifierConfiguration = TextMagnifierConfiguration(
  magnifierBuilder: _buildMagnifier,
  shouldDisplayHandlesInMagnifier: false,
);

Widget? _buildMagnifier(
  BuildContext context,
  MagnifierController controller,
  ValueNotifier<MagnifierInfo> info,
) => switch (defaultTargetPlatform) {
  TargetPlatform.android || TargetPlatform.iOS => _Magnifier(controller, info),
  _ => null,
};

class _Magnifier extends StatefulWidget {
  const _Magnifier(this.controller, this.info);
  final MagnifierController controller;
  final ValueNotifier<MagnifierInfo> info;
  @override
  State<_Magnifier> createState() => _MagnifierState();
}

class _MagnifierState extends State<_Magnifier>
    with SingleTickerProviderStateMixin {
  late final animation = AnimationController(vsync: this);

  @override
  void initState() {
    super.initState();
    widget.info.addListener(_updatePosition);
  }

  void _updatePosition() {
    if (animation.status == AnimationStatus.reverse) animation.forward();
    setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    animation.duration = reduce
        ? Duration.zero
        : const Duration(milliseconds: 180);
    animation.reverseDuration = reduce
        ? Duration.zero
        : const Duration(milliseconds: 110);
    if (widget.controller.animationController != animation) {
      widget.controller.animationController = animation;
      animation.forward();
    }
  }

  @override
  void dispose() {
    widget.info.removeListener(_updatePosition);
    if (widget.controller.animationController == animation) {
      widget.controller.animationController = null;
    }
    animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: animation,
    builder: (context, _) {
      final info = widget.info.value;
      final line = info.currentLineBoundaries;
      final field = info.fieldBounds;
      final point = Offset(
        info.globalGesturePosition.dx
            .clamp(line.left, line.right)
            .clamp(field.left, field.right),
        info.caretRect.center.dy.clamp(field.top, field.bottom),
      );
      final screen = MediaQuery.sizeOf(context);
      final progress = Curves.easeOutCubic.transform(animation.value);
      final size =
          Size(math.min(108, screen.width), math.min(54, screen.height)) *
          (.6 + .4 * progress);
      final origin = MagnifierController.shiftWithinBounds(
        bounds: Offset.zero & screen,
        rect:
            Offset(
              point.dx - size.width / 2,
              info.globalGesturePosition.dy -
                  90 +
                  (54 - size.height) / 2 +
                  (1 - progress) * 16,
            ) &
            size,
      ).topLeft;
      final theme = context.theme;
      return Positioned(
        left: origin.dx,
        top: origin.dy,
        child: IgnorePointer(
          child: RawMagnifier(
            size: size,
            magnificationScale: 1.35,
            clipBehavior: Clip.antiAlias,
            focalPointOffset: point - origin - size.center(Offset.zero),
            decoration: MagnifierDecoration(
              opacity: progress,
              shape: StadiumBorder(
                side: BorderSide(color: theme.colors.surfaceBright, width: 2),
              ),
              shadows: [
                BoxShadow(
                  color: theme.colors.shadow.withValues(
                    alpha: theme.brightness == Brightness.dark ? .42 : .12,
                  ),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
