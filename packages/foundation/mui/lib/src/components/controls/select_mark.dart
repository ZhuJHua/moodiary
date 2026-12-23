import 'package:mui/mui.dart';

/// Round select mark: an inset ring when off, accent fill with a check when
/// on.
/// Decorative: the row that owns it carries the checked state.
class MSelectMark extends StatelessWidget {
  final bool selected;

  final bool enabled;

  final double? size;

  /// Adds a scrim and a contrasting ring to an unselected mark over media.
  final bool onMedia;

  const MSelectMark({
    super.key,
    required this.selected,
    this.enabled = true,
    this.size,
    this.onMedia = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final dimension =
        size ?? (context.theme.density.mode == .pointer ? 18.0 : 22.0);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: dimension,
        child: Opacity(
          opacity: enabled ? 1 : context.theme.states.disabledOpacity,
          child: AnimatedContainer(
            duration: context.motion(context.theme.motion.fast),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              shape: .circle,
              color: selected
                  ? colors.accent
                  : onMedia
                  ? colors.scrim.withValues(alpha: .54)
                  : null,
              border: selected
                  ? null
                  : Border.all(
                      color: onMedia ? colors.onMedia : colors.border,
                      width: context.theme.borders.thin,
                    ),
            ),
            child: selected
                ? Icon(
                    LucideIcons.check,
                    size: dimension * 2 / 3,
                    color: colors.onAccent,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
