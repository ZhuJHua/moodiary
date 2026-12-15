import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';
import 'package:url_launcher/url_launcher.dart';

class DataLocation extends StatelessWidget {
  const DataLocation({super.key, required this.directory, required this.label});
  final String directory;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final t = context.l10n;
    return Row(
      spacing: 8,
      children: [
        Icon(LucideIcons.folder, size: 16, color: theme.colors.textMuted),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: .ellipsis,
            style: theme.typography.bodySmall.textMuted,
          ),
        ),
        MButton(
          size: .sm,
          variant: .tonal,
          label: theme.platform == TargetPlatform.macOS
              ? t.desktop.showFinder
              : t.desktop.showExplorer,
          onPressed: () async {
            try {
              if (await launchUrl(Uri.directory(directory))) return;
            } catch (_) {}
            if (context.mounted) {
              await MAlert.notice(context, title: t.common.openFailed);
            }
          },
        ),
      ],
    );
  }
}
