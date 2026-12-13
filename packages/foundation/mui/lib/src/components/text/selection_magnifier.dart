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
  late final _progress = animation.drive(
    CurveTween(curve: Curves.easeOutCubic),
  );

  @override
  void initState() {
    super.initState();
    widget.info.addListener(_updatePosition);
  }

  void _updatePosition() {
    if (animation.status == AnimationStatus.reverse) animation.forward();
  }

  @override
  void didUpdateWidget(_Magnifier oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.info != widget.info) {
      oldWidget.info.removeListener(_updatePosition);
      widget.info.addListener(_updatePosition);
      _updatePosition();
    }
    if (oldWidget.controller != widget.controller) {
      if (oldWidget.controller.animationController == animation) {
        oldWidget.controller.animationController = null;
      }
      widget.controller.animationController = animation;
      animation.forward();
    }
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
  Widget build(BuildContext context) {
    final theme = context.theme;
    final screen = MediaQuery.sizeOf(context);
    final lens = Size(math.min(108, screen.width), math.min(54, screen.height));
    final decoration = MagnifierDecoration(
      shape: StadiumBorder(
        side: BorderSide(color: theme.colors.border, width: 2),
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
    );
    return Positioned(
      left: 0,
      top: 0,
      width: lens.width,
      height: lens.height,
      child: IgnorePointer(
        child: FadeTransition(
          opacity: _progress,
          child: ListenableBuilder(
            listenable: Listenable.merge([animation, widget.info]),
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
              final progress = _progress.value;
              final size = lens * (.6 + .4 * progress);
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
              return Transform.translate(
                offset: origin,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: RawMagnifier(
                    size: size,
                    magnificationScale: 1.35,
                    clipBehavior: Clip.antiAlias,
                    focalPointOffset: point - origin - size.center(Offset.zero),
                    decoration: decoration,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
