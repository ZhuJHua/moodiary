import 'package:mui/mui.dart';

class MigrationHeader extends StatelessWidget {
  const MigrationHeader({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Column(
      children: [
        const SizedBox(height: 72),
        Icon(icon, size: 48, color: color),
        const SizedBox(height: 20),
        Text(
          title,
          style: theme.typography.titleLarge.text,
          textAlign: .center,
        ),
        const SizedBox(height: 20),
        Text(
          subtitle,
          style: theme.typography.bodyMedium.textMuted,
          textAlign: .center,
        ),
      ],
    );
  }
}

class MigrationCard extends StatelessWidget {
  const MigrationCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return MSurface(
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const MDivider(space: 1, indent: 16, endIndent: 16),
            children[i],
          ],
        ],
      ),
    );
  }
}

class MigrationStepRow extends StatelessWidget {
  const MigrationStepRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.trailingError = false,
    this.iconColor,
    this.progress,
    this.showProgress = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? trailing;
  final bool trailingError;
  final Color? iconColor;

  final double? progress;
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Padding(
      padding: const .all(16),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Row(
            crossAxisAlignment: subtitle == null ? .center : .start,
            children: [
              Icon(icon, size: 20, color: iconColor ?? theme.colors.text),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: .start,
                  children: [
                    Text(title, style: theme.typography.titleSmall.text),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle!,
                        style: theme.typography.bodySmall.textMuted,
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 16),
                Text(
                  trailing!,
                  style: trailingError
                      ? theme.typography.bodySmall.dangerText
                      : theme.typography.bodySmall.textMuted,
                ),
              ],
            ],
          ),
          if (showProgress) ...[
            const SizedBox(height: 12),
            MProgressBar(value: progress),
          ],
        ],
      ),
    );
  }
}

class MigrationSummaryRow extends StatelessWidget {
  const MigrationSummaryRow({
    super.key,
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Padding(
      padding: const .all(16),
      child: Row(
        children: [
          Expanded(child: Text(label, style: theme.typography.bodyMedium.text)),
          Text(value, style: theme.typography.bodyMedium.textMuted),
        ],
      ),
    );
  }
}

class MigrationFootnote extends StatelessWidget {
  const MigrationFootnote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const .only(top: 16, bottom: 24),
      child: Text(
        text,
        style: context.theme.typography.bodySmall.textMuted,
        textAlign: .center,
      ),
    );
  }
}
