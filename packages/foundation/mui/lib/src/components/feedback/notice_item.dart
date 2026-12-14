import 'package:mui/mui.dart';

class MNoticeItem extends StatelessWidget {
  const MNoticeItem({
    super.key,
    required this.icon,
    required this.title,
    this.body,
  });

  final IconData icon;
  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final radius = theme.containerBorderRadius(.group);
    return DecoratedBox(
      decoration: MuiShape.decoration(
        color: colors.accentSoft,
        borderRadius: radius,
      ),
      child: MuiRadiusScope(
        radius: radius,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: .start,
            spacing: 12,
            children: [
              Icon(icon, size: 20, color: colors.onAccentSoft),
              Expanded(
                child: Column(
                  crossAxisAlignment: .start,
                  mainAxisSize: .min,
                  children: [
                    Text(
                      title,
                      style: theme.typography.titleSmall.withColor(
                        colors.onAccentSoft,
                      ),
                    ),
                    if (body != null)
                      Text(
                        body!,
                        style: theme.typography.bodyMedium.withColor(
                          colors.onAccentSoft,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
