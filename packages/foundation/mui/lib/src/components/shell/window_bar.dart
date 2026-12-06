import 'package:mui/mui.dart';

class MWindowBar extends StatelessWidget {
  const MWindowBar({
    super.key,
    this.leading,
    this.title,
    this.actions = const [],
    this.leftInset,
    this.rightInset,
    this.onDragStart,
    this.onDoubleTap,
  });

  static const height = 40.0;
  final Widget? leading;
  final Widget? title;
  final List<Widget> actions;
  final double? leftInset;
  final double? rightInset;
  final GestureDragStartCallback? onDragStart;
  final VoidCallback? onDoubleTap;

  @override
  Widget build(BuildContext context) {
    final platform = context.theme.raw.platform;
    return SizedBox(
      height: height,
      child: Material(
        child: Padding(
          padding: EdgeInsets.only(
            left: leftInset ?? (platform == TargetPlatform.macOS ? 72 : 0),
            right: rightInset ?? (platform == TargetPlatform.windows ? 138 : 0),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: onDragStart,
                onDoubleTap: onDoubleTap,
              ),
              Row(
                children: [
                  if (leading != null)
                    Listener(behavior: HitTestBehavior.opaque, child: leading),
                  if (title != null)
                    Flexible(
                      child: Listener(
                        behavior: HitTestBehavior.opaque,
                        child: title,
                      ),
                    ),
                  const Spacer(),
                  for (final action in actions)
                    Listener(behavior: HitTestBehavior.opaque, child: action),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
