import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:share_plus/share_plus.dart';

import '../data/export_options.dart';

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
  const _ExportSection();

  @override
  Widget build(BuildContext context) {
    return MSliverSettingGroup(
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
  const _BackupSection();

  Future<void> _restoreBackup(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final file = await ref
        .read(filePickerProvider)
        .pickFile(allowedExtensions: ['zip']);
    if (file == null || !context.mounted) return;

    final confirmed = await MAlert.confirm(
      context,
      title: l10n.export.restoreFromBackup,
      message: l10n.export.restoreConfirmMessage,
      confirmLabel: l10n.export.restoreConfirmLabel,
    );
    if (!confirmed || !context.mounted) return;

    final task = MBlockingTask.run(context, label: l10n.export.restoring);
    final finish = TransferScope.begin(context, .restore);
    try {
      final BackupImportResult result;
      try {
        result = await ref.read(backupArchiveProvider).import(file.path);
      } finally {
        finish?.call();
        await task.done();
      }
      final base = l10n.export.restoreSummary(
        diary: result.diaryCount,
        category: result.categoryCount,
        tag: result.tagCount,
        media: result.mediaCount,
      );
      final withSkipped = result.skipped > 0
          ? l10n.export.restoreSummarySkipped(
              base: base,
              skipped: result.skipped,
            )
          : base;
      final summary = result.failed > 0
          ? l10n.export.restoreSummaryFailed(
              base: withSkipped,
              failed: result.failed,
            )
          : withSkipped;
      if (result.cancelled) {
        toast.error(message: l10n.export.restoreStopped(summary: summary));
      } else if (result.failed > 0) {
        toast.error(message: l10n.export.restorePartial(summary: summary));
      } else {
        toast.success(message: l10n.export.restoreDone(summary: summary));
      }
    } catch (e) {
      toast.error(message: l10n.export.restoreFailed(error: '$e'));
    }
  }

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
        finish?.call();
        await task.done();
      }
    } catch (e) {
      toast.error(message: l10n.export.failed(error: '$e'));
      return;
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
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () => _exportBackup(context, ref),
        ),
        MListTile(
          title: context.l10n.export.restoreFromBackup,
          subtitle: context.l10n.export.backupRestoreSubtitle,
          leading: const Icon(LucideIcons.archiveRestore),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () => _restoreBackup(context, ref),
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
