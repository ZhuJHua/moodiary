import 'package:mui/mui.dart';

export 'package:moodiary_components/desktop.dart';

class SettingsLink extends StatelessWidget {
  const SettingsLink({
    super.key,
    required this.title,
    required this.onTap,
    this.value,
    this.color,
    this.external = false,
  });
  final String title;
  final VoidCallback onTap;
  final String? value;
  final Color? color;
  final bool external;

  @override
  Widget build(BuildContext context) => MListTile(
    title: title,
    onTap: onTap,
    trailing: Row(
      mainAxisSize: .min,
      spacing: 8,
      children: [
        if (color != null)
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(color: color, shape: .circle),
          ),
        if (value != null)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 220),
            child: Text(
              value!,
              maxLines: 1,
              overflow: .ellipsis,
              style: context.theme.typography.bodyMedium.textMuted,
            ),
          ),
        Icon(
          external ? LucideIcons.externalLink : LucideIcons.chevronRight,
          size: 16,
          color: context.theme.colors.textMuted,
        ),
      ],
    ),
  );
}
