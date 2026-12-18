import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:moodiary_components/desktop.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:share_plus/share_plus.dart';

import '../data/export_options.dart';
import 'desktop_files.dart';
import 'restore_backup.dart';

part 'desktop_export_page.dart';

class ExportPage extends StatelessWidget {
  const ExportPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MScaffold(
      appBar: MAppBar(title: Text(context.l10n.export.pageTitle)),
      body: Padding(
        padding: const .symmetric(horizontal: 8.0),
        child: CustomScrollView(
          slivers: [
            const _ExportSection(),
            const _MarkdownImportSection(),
            const _BackupSection(),
            SliverGap(context.safeBottom),
          ],
        ),
      ),
    );
  }
}

class _ExportSection extends StatelessWidget {
  const _ExportSection({this.desktop = false});
  final bool desktop;

  @override
  Widget build(BuildContext context) {
    return MSliverSettingGroup(
      first: desktop,
      title: context.l10n.export.sectionExport,
      children: [
        MListTile(
          title: context.l10n.export.formatImage,
          leading: const FileTypeIcon('PNG'),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () => _open(context, .image),
        ),
        MListTile(
          title: 'Markdown',
          leading: const FileTypeIcon('MD'),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () => _open(context, .markdown),
        ),
        MListTile(
          title: context.l10n.export.formatDocx,
          leading: const FileTypeIcon('DOCX'),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () => _open(context, .docx),
        ),
        MListTile(
          title: 'PDF',
          leading: const FileTypeIcon('PDF'),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () => _open(context, .pdf),
        ),
      ],
    );
  }

  Future<void> _open(BuildContext context, ExportFormat format) async {
    if (!await AppAuth.verify(context, .dataExport) || !context.mounted) return;
    await ExportFormatRoute(format: format.id).push(context);
  }
}

class _MarkdownImportSection extends StatelessWidget {
  const _MarkdownImportSection();

  @override
  Widget build(BuildContext context) {
    return MSliverSettingGroup(
      title: context.l10n.export.sectionImport,
      children: [
        MListTile(
          title: context.l10n.export.importMarkdown,
          subtitle: context.l10n.export.importMarkdownSubtitle,
          leading: const FileTypeIcon('MD'),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () => const ImportMarkdownRoute().push(context),
        ),
      ],
    );
  }
}

class _BackupSection extends ConsumerWidget {
  const _BackupSection({this.files});
  final DesktopExportFiles? files;

  Future<void> _exportBackup(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    if (!await AppAuth.verify(context, .dataExport) || !context.mounted) return;
    final task = MBlockingTask.run(context, label: l10n.export.packingBackup);
    final finish = TransferScope.begin(context, .backup);
    final String zipPath;
    try {
      try {
        zipPath = await ref.read(backupArchiveProvider).export();
      } finally {
        await task.done();
      }
      if (files case final destination?) {
        await destination.save([zipPath], l10n);
        return;
      }
    } catch (e) {
      toast.error(message: l10n.export.failed(error: '$e'));
      return;
    } finally {
      finish?.call();
    }
    await _share(zipPath, 'application/zip', l10n.export.backupReady);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MSliverSettingGroup(
      title: context.l10n.export.sectionBackup,
      children: [
        MListTile(
          title: context.l10n.export.backupExport,
          subtitle: context.l10n.export.backupExportSubtitle,
          leading: const Icon(LucideIcons.archive),
          trailing: files == null
              ? const Icon(LucideIcons.chevronRight)
              : MButton(
                  variant: .neutral,
                  label: context.l10n.export.sectionExport,
                  onPressed: () => _exportBackup(context, ref),
                ),
          onTap: () => _exportBackup(context, ref),
        ),
        MListTile(
          title: context.l10n.export.restoreFromBackup,
          subtitle: context.l10n.export.backupRestoreSubtitle,
          leading: const Icon(LucideIcons.archiveRestore),
          trailing: files == null
              ? const Icon(LucideIcons.chevronRight)
              : MButton(
                  variant: .neutral,
                  label: context.l10n.export.importPickFile,
                  onPressed: () => restoreBackup(context, ref, desktop: true),
                ),
          onTap: () => restoreBackup(context, ref, desktop: files != null),
        ),
      ],
    );
  }
}

Future<void> _share(String path, String mime, String successMessage) async {
  try {
    await SharePlus.instance.share(
      ShareParams(files: [XFile(path, mimeType: mime)]),
    );
  } catch (_) {
    toast.info(message: '$successMessage: $path');
  }
}

Future<void> shareExported(String path, Translations l10n) async {
  final mime = switch (path.split('.').last.toLowerCase()) {
    'md' => 'text/markdown',
    'docx' =>
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'pdf' => 'application/pdf',
    'png' => 'image/png',
    'zip' => 'application/zip',
    _ => 'application/octet-stream',
  };
  if (!File(path).existsSync()) {
    toast.error(message: l10n.export.artifactMissing);
    return;
  }
  await _share(path, mime, l10n.export.generated);
}
