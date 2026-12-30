import 'package:mui/mui.dart';

class MobileEditorCanvas extends StatelessWidget {
  const MobileEditorCanvas({
    super.key,
    required this.editing,
    required this.document,
    required this.controls,
    required this.tapGroup,
  });

  final bool editing;
  final Widget document;
  final Widget controls;
  final Object tapGroup;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final motion = theme.motion;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: editing ? 1 : 0),
      duration: reduce
          ? Duration.zero
          : editing
          ? motion.normal
          : motion.exit,
      curve: editing ? motion.emphasized : motion.exitCurve,
      child: document,
      builder: (context, value, paper) {
        return ColoredBox(
          color: Color.lerp(
            theme.colors.background,
            theme.colors.blocks.canvas,
            value,
          )!,
          child: Column(
            children: [
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    boxShadow: BoxShadow.lerpList(
                      null,
                      theme.elevations.low,
                      value,
                    ),
                  ),
                  child: ClipRect(child: paper),
                ),
              ),
              if (editing || value > 0)
                TextFieldTapRegion(
                  groupId: tapGroup,
                  child: ColoredBox(
                    color: MColors.transparent,
                    child: ExcludeFocus(
                      child: IgnorePointer(
                        ignoring: !editing,
                        child: Transform.translate(
                          offset: Offset(0, 16 * (1 - value)),
                          transformHitTests: false,
                          child: Opacity(
                            opacity: value,
                            alwaysIncludeSemantics: editing,
                            child: ScrollConfiguration(
                              behavior: ScrollConfiguration.of(context)
                                  .copyWith(
                                    physics: const ClampingScrollPhysics(),
                                    overscroll: false,
                                  ),
                              child: controls,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
