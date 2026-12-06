import 'package:mui/mui.dart';

const double _kMenuScreenPadding = 12;
const double _kMenuAnchorGap = 6;

class MPopover extends StatelessWidget {
  const MPopover({super.key, required this.child});
  final Widget child;

  static Future<T?> show<T>(
    BuildContext context, {
    required Object anchor,
    required WidgetBuilder builder,
    bool barrierDismissible = true,
    VoidCallback? onBarrierTap,
    bool rootNavigator = false,
    bool side = false,
    bool touchMenuAnchor = false,
    bool wrapSurface = true,
    AnimationStyle? animationStyle,
  }) {
    final navigator = Navigator.of(context, rootNavigator: rootNavigator);
    final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
    final Rect rect;
    if (anchor is BuildContext) {
      final box = anchor.findRenderObject()! as RenderBox;
      rect = Rect.fromPoints(
        box.localToGlobal(Offset.zero, ancestor: overlay),
        box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
      );
    } else if (anchor is Rect) {
      rect = Rect.fromPoints(
        overlay.globalToLocal(anchor.topLeft),
        overlay.globalToLocal(anchor.bottomRight),
      );
    } else {
      throw ArgumentError.value(
        anchor,
        'anchor',
        'Expected Rect or BuildContext',
      );
    }
    final above = rect.top > overlay.size.height - rect.bottom;
    final themes = InheritedTheme.capture(from: context, to: navigator.context);
    final style = MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : animationStyle;
    return navigator.push(
      _PopoverRoute<T>(
        style: style,
        barrierDismissible: barrierDismissible,
        onBarrierTap: onBarrierTap,
        barrierLabel: MuiLocalizations.of(
          context,
          allowFallback: true,
        ).modalBarrierDismissLabel,
        pageBuilder: (context, animation, _) => CustomSingleChildLayout(
          delegate: _AnchorLayout(
            anchor: rect,
            preferAbove: above,
            side: side,
            flipHorizontally: !touchMenuAnchor,
            screenPadding: touchMenuAnchor
                ? MediaQuery.viewPaddingOf(context)
                : MediaQuery.paddingOf(context) +
                      MediaQuery.viewInsetsOf(context),
            textDirection: Directionality.of(context),
          ),
          child: AnimatedBuilder(
            animation: animation,
            builder: (context, child) {
              final curve = animation.status == AnimationStatus.reverse
                  ? style?.reverseCurve ?? Curves.easeInCubic
                  : style?.curve ?? Curves.easeOutCubic;
              final progress = curve.transform(animation.value);
              return Opacity(
                opacity: progress,
                child: Transform.scale(
                  scale: 0.9 + 0.1 * progress,
                  alignment: above
                      ? Alignment.bottomCenter
                      : Alignment.topCenter,
                  child: child,
                ),
              );
            },
            child: themes.wrap(
              wrapSurface
                  ? MPopover(child: Builder(builder: builder))
                  : Builder(builder: builder),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MSurface.floating(
      level: .raised,
      radius: context.theme.containerRadius(.modal),
      child: child,
    );
  }
}

class _PopoverRoute<T> extends RawDialogRoute<T> {
  _PopoverRoute({
    required this.style,
    required this.onBarrierTap,
    required super.barrierDismissible,
    required super.barrierLabel,
    required super.pageBuilder,
  }) : super(
         transitionDuration:
             style?.duration ?? const Duration(milliseconds: 200),
         barrierColor: MColors.transparent,
         requestFocus: true,
         traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
         transitionBuilder: (_, _, _, child) => child,
       );

  final AnimationStyle? style;
  final VoidCallback? onBarrierTap;

  @override
  Widget buildModalBarrier() => onBarrierTap == null
      ? super.buildModalBarrier()
      : ModalBarrier(
          dismissible: barrierDismissible,
          onDismiss: onBarrierTap,
          semanticsLabel: barrierLabel,
          barrierSemanticsDismissible: semanticsDismissible,
        );

  @override
  Duration get reverseTransitionDuration =>
      style?.reverseDuration ?? transitionDuration;
}

class _AnchorLayout extends SingleChildLayoutDelegate {
  final Rect anchor;
  final bool preferAbove;
  final bool side;
  final bool flipHorizontally;
  final EdgeInsets screenPadding;
  final TextDirection textDirection;

  _AnchorLayout({
    required this.anchor,
    required this.preferAbove,
    required this.side,
    required this.flipHorizontally,
    required this.screenPadding,
    required this.textDirection,
  });

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    return BoxConstraints.loose(constraints.biggest)
        .deflate(const EdgeInsets.all(_kMenuScreenPadding) + screenPadding);
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final topLimit = _kMenuScreenPadding + screenPadding.top;
    final bottomLimit =
        size.height - _kMenuScreenPadding - screenPadding.bottom;
    final belowSpace = bottomLimit - anchor.bottom;
    final aboveSpace = anchor.top - topLimit;

    double y;
    if (!preferAbove && childSize.height <= belowSpace) {
      y = anchor.bottom + _kMenuAnchorGap;
    } else if (preferAbove && childSize.height <= aboveSpace) {
      y = anchor.top - _kMenuAnchorGap - childSize.height;
    } else if (belowSpace >= aboveSpace) {
      y = anchor.bottom + _kMenuAnchorGap;
    } else {
      y = anchor.top - _kMenuAnchorGap - childSize.height;
    }
    if (side) y = anchor.top;
    y = y.clamp(
      topLimit,
      (bottomLimit - childSize.height).clamp(topLimit, double.infinity),
    );

    final leftLimit = _kMenuScreenPadding + screenPadding.left;
    final rightLimit = size.width - _kMenuScreenPadding - screenPadding.right;
    double x = textDirection == .rtl
        ? anchor.right - childSize.width
        : anchor.left;
    if (side) {
      final fitsRight = anchor.right + childSize.width <= rightLimit;
      final fitsLeft = anchor.left - childSize.width >= leftLimit;
      final useRight = textDirection == TextDirection.ltr
          ? fitsRight || !fitsLeft
          : !fitsLeft && fitsRight;
      x = useRight ? anchor.right : anchor.left - childSize.width;
    }
    if (flipHorizontally &&
        !side &&
        (x < leftLimit || x + childSize.width > rightLimit)) {
      final flipped = textDirection == TextDirection.rtl
          ? anchor.left
          : anchor.right - childSize.width;
      if (flipped >= leftLimit && flipped + childSize.width <= rightLimit) {
        x = flipped;
      }
    }
    x = x.clamp(
      leftLimit,
      (rightLimit - childSize.width).clamp(leftLimit, double.infinity),
    );

    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_AnchorLayout oldDelegate) {
    return anchor != oldDelegate.anchor ||
        side != oldDelegate.side ||
        flipHorizontally != oldDelegate.flipHorizontally ||
        preferAbove != oldDelegate.preferAbove ||
        screenPadding != oldDelegate.screenPadding ||
        textDirection != oldDelegate.textDirection;
  }
}
