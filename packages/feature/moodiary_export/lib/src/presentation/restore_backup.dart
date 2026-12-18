import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:path/path.dart' as p;

import 'desktop_files.dart';

Future<void> restoreBackup(
  BuildContext context,
  WidgetRef ref, {
  bool desktop = false,
  String? dropped,
}) async {
  final l10n = context.l10n;
  final path =
      dropped ??
      (await ref.read(filePickerProvider).pickFile(allowedExtensions: ['zip']))
          ?.path;
  if (path == null || !context.mounted) return;
  final stat = desktop ? File(path).statSync() : null;
  final confirmed = await MAlert.confirm(
    context,
    title: l10n.export.restoreFromBackup,
    icon: desktop ? LucideIcons.archiveRestore : null,
    message: l10n.export.restoreConfirmMessage,
    content: stat == null
        ? null
        : _DesktopFileSummary(
            name: p.basename(path),
            detail: stat.type == FileSystemEntityType.file
                ? desktopFileSize(stat.size)
                : "",
          ),
    confirmLabel: l10n.export.restoreConfirmLabel,
  );
  if (!confirmed || !context.mounted) return;

  final task = MBlockingTask.run(context, label: l10n.export.restoring);
  final finish = TransferScope.begin(context, .restore);
  try {
    final BackupImportResult result;
    try {
      final archive = ref.read(backupArchiveProvider);
      if (desktop) {
        final editors = ref.read(openDiaryRegistryProvider);
        if (!await editors.flushPendingEdits()) {
          toast.error(message: l10n.diary.saveFailed);
          return;
        }
        if (!context.mounted) return;
        final diaries = ref.read(diaryRepositoryProvider);
        try {
          result = await archive.import(path);
        } finally {
          // Import can commit a subset before failing. Swap retained documents
          // while the blocking route still owns input, including on failure.
          await Future.wait([
            for (final id in editors.snapshot())
              diaries.getDiaryByBusinessId(id).then((diary) async {
                if (diary != null) await editors.reloadMedia(diary);
              }),
          ]);
        }
      } else {
        result = await archive.import(path);
      }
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
        ? l10n.export.restoreSummarySkipped(base: base, skipped: result.skipped)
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

class _DesktopFileSummary extends StatelessWidget {
  const _DesktopFileSummary({required this.name, required this.detail});
  final String name, detail;
  @override
  Widget build(BuildContext context) => MSurface(
    color: context.theme.colors.fillSubtle,
    padding: const EdgeInsets.all(12),
    child: Row(
      spacing: 10,
      children: [
        Icon(LucideIcons.file, size: 16, color: context.theme.colors.textMuted),
        Expanded(
          child: Text(
            name,
            maxLines: 2,
            overflow: .ellipsis,
            style: context.theme.typography.bodyMedium.text,
          ),
        ),
        Text(detail, style: context.theme.typography.bodySmall.textMuted),
      ],
    ),
  );
}
