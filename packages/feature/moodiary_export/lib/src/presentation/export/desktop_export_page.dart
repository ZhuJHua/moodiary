import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../backup/restore_backup.dart';
import 'desktop_export_files.dart';
import 'export_sections.dart';

class DesktopExportPage extends ConsumerWidget {
  const DesktopExportPage({super.key, required this.files});
  final DesktopExportFiles files;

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
      await files.save([zipPath], l10n);
    } catch (e) {
      toast.error(message: l10n.export.failed(error: '$e'));
      return;
    } finally {
      finish?.call();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => DesktopSettingsPage(
    title: context.l10n.export.pageTitle,
    slivers: [
      const ExportSection(first: true),
      const MarkdownImportSection(),
      BackupSection(
        buttons: true,
        onExport: () => _exportBackup(context, ref),
        onRestore: () => restoreBackup(context, ref, desktop: true),
      ),
    ],
  );
}
