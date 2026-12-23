import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';

import '../../data/sync_data_providers.dart';

Future<void> repairDiaryData(BuildContext context, WidgetRef ref) async {
  if (!await MAlert.confirm(
        context,
        title: l10n.app.repairTitle,
        message: l10n.app.repairMessage,
        confirmLabel: l10n.app.repairStart,
      ) ||
      !context.mounted) {
    return;
  }
  // Rewrites whole rows from one snapshot, so no sync may land in between.
  final operation = ref.read(syncOperationGuardProvider).tryAcquire();
  if (operation == null) {
    toast.info(message: l10n.sync.statusRunning);
    return;
  }
  DiaryRepairReport? result;
  try {
    final ran = await WriteScope.run(context, () async {
      final task = MBlockingTask.run(context, label: l10n.app.repairRunning);
      try {
        if (!await ref.read(openDiaryRegistryProvider).flushPendingEdits()) {
          throw StateError('Could not flush editors');
        }
        if (!context.mounted) return;
        result = await ref.read(diaryRepositoryProvider).repairData();
      } finally {
        await task.done();
      }
    });
    if (!ran) return;
  } catch (e, s) {
    logger.e('Repair diary data', error: e, stackTrace: s);
    if (context.mounted) toast.error(message: l10n.app.repairFailed);
    return;
  } finally {
    operation.release();
  }
  final report = result;
  if (!context.mounted || report == null) return;
  await MAlert.notice(
    context,
    title: l10n.app.repairDoneTitle,
    closeLabel: l10n.app.repairOk,
    message: [
      l10n.app.repairScanned(count: report.scanned),
      if (!report.hasFix)
        l10n.app.repairAllGood
      else ...[
        l10n.app.repairFixed(count: report.changed),
        if (report.contentTextFixed > 0)
          l10n.app.repairFixedPreview(count: report.contentTextFixed),
        if (report.mediaFixed > 0)
          l10n.app.repairFixedMedia(count: report.mediaFixed),
      ],
      l10n.app.repairReindexed(count: report.reindexed),
    ].join('\n'),
  );
}
