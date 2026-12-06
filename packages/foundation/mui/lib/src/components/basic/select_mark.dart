import 'package:mui/mui.dart';

/// Round select mark: a hairline ring when off, accent fill with a check when
/// on.
/// Decorative: the row that owns it carries the checked state.
class MSelectMark extends StatelessWidget {
  final bool selected;

  final bool enabled;

  final double size;

  const MSelectMark({
    super.key,
    required this.selected,
    this.enabled = true,
    this.size = 22,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    // The hairline keeps the mark quiet in a group; high contrast asks for an
    // edge that reaches 3:1 against the row.
    final ring = MediaQuery.highContrastOf(context)
        ? colors.border
        : colors.divider;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Opacity(
          opacity: enabled ? 1 : context.theme.states.disabledOpacity,
          child: AnimatedContainer(
            duration: context.motion(context.theme.motion.fast),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              shape: .circle,
              color: selected ? colors.accent : null,
              border: .all(color: selected ? colors.accent : ring, width: 1.25),
            ),
            child: selected
                ? Icon(
                    LucideIcons.check,
                    size: size * 2 / 3,
                    color: colors.onAccent,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
