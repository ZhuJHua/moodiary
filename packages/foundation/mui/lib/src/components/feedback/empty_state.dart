import 'package:mui/mui.dart';

class MEmptyState extends StatelessWidget {
  const MEmptyState({
    super.key,
    this.icon,
    required this.title,
    this.description,
    this.action,
  });

  final IconData? icon;
  final String title;
  final String? description;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final pointer = theme.density.mode == .pointer;
    return Center(
      child: Column(
        mainAxisSize: .min,
        children: [
          if (icon case final glyph?) ...[
            Icon(glyph, size: pointer ? 32 : 48, color: theme.colors.textMuted),
            SizedBox(height: theme.spacing.md),
          ],
          Text(
            title,
            textAlign: .center,
            style: pointer
                ? theme.typography.titleMedium.emphasized.text
                : theme.typography.titleMedium.text,
          ),
          if (description case final detail?) ...[
            SizedBox(height: theme.spacing.xs),
            Text(
              detail,
              textAlign: .center,
              style: theme.typography.bodySmall.textMuted,
            ),
          ],
          if (action case final button?) ...[
            SizedBox(height: theme.spacing.lg),
            button,
          ],
        ],
      ),
    );
  }
}
