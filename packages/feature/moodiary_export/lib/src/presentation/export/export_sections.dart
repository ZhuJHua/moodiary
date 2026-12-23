import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';

import '../../data/export_options.dart';

extension ExportFormatIcon on ExportFormat {
  IconData get icon => switch (this) {
    .image => LucideIcons.image,
    .markdown => LucideIcons.fileText,
    .docx => LucideIcons.fileType,
    .pdf => LucideIcons.fileType2,
  };

  String label(Translations l10n) => switch (this) {
    .image => l10n.export.formatImage,
    .markdown => 'Markdown',
    .docx => l10n.export.formatDocx,
    .pdf => 'PDF',
  };

  static const displayOrder = <ExportFormat>[.image, .markdown, .docx, .pdf];
}

class ExportSection extends StatelessWidget {
  const ExportSection({super.key, this.first = false});
  final bool first;

  @override
  Widget build(BuildContext context) {
    return MSliverSettingGroup(
      first: first,
      showLeadingIcons: true,
      dividerIndent: MListTile.leadingTextInsetOf(context),
      title: context.l10n.export.sectionExport,
      children: [
        for (final format in ExportFormatIcon.displayOrder)
          MListTile(
            title: format.label(context.l10n),
            leading: Icon(format.icon),
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: () => _open(context, format),
          ),
      ],
    );
  }

  Future<void> _open(BuildContext context, ExportFormat format) async {
    if (!await AppAuth.verify(context, .dataExport) || !context.mounted) return;
    await ExportFormatRoute(format: format.id).push(context);
  }
}

class MarkdownImportSection extends StatelessWidget {
  const MarkdownImportSection({super.key});

  @override
  Widget build(BuildContext context) {
    return MSliverSettingGroup(
      showLeadingIcons: true,
      title: context.l10n.export.sectionImport,
      children: [
        MListTile(
          title: context.l10n.export.importMarkdown,
          subtitle: context.l10n.export.importMarkdownSubtitle,
          leading: Icon(ExportFormat.markdown.icon),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () => const ImportMarkdownRoute().push(context),
        ),
      ],
    );
  }
}

class BackupSection extends StatelessWidget {
  const BackupSection({
    super.key,
    required this.onExport,
    required this.onRestore,
    this.buttons = false,
  });
  final VoidCallback onExport, onRestore;
  final bool buttons;

  @override
  Widget build(BuildContext context) {
    return MSliverSettingGroup(
      title: context.l10n.export.sectionBackup,
      children: [
        MListTile(
          title: context.l10n.export.backupExport,
          subtitle: context.l10n.export.backupExportSubtitle,
          leading: const Icon(LucideIcons.archive),
          trailing: !buttons
              ? const Icon(LucideIcons.chevronRight)
              : MButton(
                  variant: .neutral,
                  label: context.l10n.export.sectionExport,
                  onPressed: onExport,
                ),
          onTap: buttons ? null : onExport,
        ),
        MListTile(
          title: context.l10n.export.restoreFromBackup,
          subtitle: context.l10n.export.backupRestoreSubtitle,
          leading: const Icon(LucideIcons.archiveRestore),
          trailing: !buttons
              ? const Icon(LucideIcons.chevronRight)
              : MButton(
                  variant: .neutral,
                  label: context.l10n.export.importPickFile,
                  onPressed: onRestore,
                ),
          onTap: buttons ? null : onRestore,
        ),
      ],
    );
  }
}
