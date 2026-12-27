import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';
import 'package:url_launcher/url_launcher.dart';

String _compactPath(String text) {
  final container = RegExp(r'/Users/[^/]+/Library/Containers/[^/]+/Data/');
  if (container.hasMatch(text)) {
    return text.replaceFirst(container, '~/Library/Containers/…/');
  }
  final macHome = RegExp(r'/Users/[^/]+/');
  if (macHome.hasMatch(text)) {
    return text.replaceFirst(macHome, '~/');
  }
  final winHome = RegExp(r'[A-Za-z]:\\Users\\[^\\]+\\', caseSensitive: false);
  return text.replaceFirst(winHome, r'~\');
}

String showInFileManagerLabel(BuildContext context) =>
    context.theme.platform == TargetPlatform.windows
    ? context.l10n.storage.showInExplorer
    : context.l10n.storage.showInFinder;

class DataLocation extends StatelessWidget {
  const DataLocation({super.key, required this.directory});
  final String directory;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final label = context.l10n.storage.dataDirectory(path: directory);
    final display = _compactPath(label);
    final text = Text(
      display,
      maxLines: 1,
      overflow: .ellipsis,
      style: theme.typography.bodySmall.textMuted,
    );
    return Row(
      spacing: 8,
      children: [
        Icon(LucideIcons.folder, size: 16, color: theme.colors.textMuted),
        Flexible(
          child: display == label
              ? text
              : MTooltip(message: label, child: text),
        ),
        MButton(
          size: .sm,
          variant: .neutral,
          label: showInFileManagerLabel(context),
          onPressed: () async {
            try {
              if (await launchUrl(Uri.directory(directory))) return;
            } catch (_) {}
            if (context.mounted) {
              await MAlert.notice(
                context,
                title: context.l10n.common.openFailed,
              );
            }
          },
        ),
      ],
    );
  }
}
