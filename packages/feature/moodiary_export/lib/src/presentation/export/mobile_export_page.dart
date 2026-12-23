import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:share_plus/share_plus.dart';

import '../backup/restore_backup.dart';
import 'export_sections.dart';

class MobileExportPage extends ConsumerWidget {
  const MobileExportPage({super.key});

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
    } catch (e) {
      toast.error(message: l10n.export.failed(error: '$e'));
      return;
    } finally {
      finish?.call();
    }
    await _shareFile(zipPath, 'application/zip', l10n.export.backupReady);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MScaffold(
      appBar: MAppBar(title: Text(context.l10n.export.pageTitle)),
      body: Padding(
        padding: const .symmetric(horizontal: 8.0),
        child: CustomScrollView(
          slivers: [
            const ExportSection(),
            const MarkdownImportSection(),
            BackupSection(
              buttons: false,
              onExport: () => _exportBackup(context, ref),
              onRestore: () => restoreBackup(context, ref, desktop: false),
            ),
            SliverGap(context.safeBottom),
          ],
        ),
      ),
    );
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
  await _shareFile(path, mime, l10n.export.generated);
}

Future<void> _shareFile(String path, String mime, String successMessage) async {
  try {
    await SharePlus.instance.share(
      ShareParams(files: [XFile(path, mimeType: mime)]),
    );
  } catch (_) {
    toast.info(message: '$successMessage: $path');
  }
}
