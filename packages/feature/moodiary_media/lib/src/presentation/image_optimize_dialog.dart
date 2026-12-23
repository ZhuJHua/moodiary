import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';

import '../application/image_optimizer.dart';

Future<void> optimizeDiaryImages(
  BuildContext context,
  WidgetRef ref, {
  VoidCallback? onComplete,
}) async {
  if (!await MAlert.confirm(
        context,
        title: l10n.app.imageOptimizeTitle,
        message: l10n.app.imageOptimizeMessage,
        confirmLabel: l10n.app.imageOptimizeStart,
      ) ||
      !context.mounted) {
    return;
  }
  try {
    ImageOptimizeReport? result;
    final ran = await WriteScope.run(context, () async {
      final progress = MAlert.progress<void>(
        context,
        title: l10n.app.imageOptimizeRunning,
      );
      try {
        final registry = ref.read(openDiaryRegistryProvider);
        if (!await registry.flushPendingEdits()) {
          throw StateError('Could not flush editors');
        }
        if (!context.mounted) return;
        result = await ImageOptimizer.run(
          repo: ref.read(diaryRepositoryProvider),
          decoder: ref.read(heifDecoderProvider),
          onWritten: registry.reloadMedia,
          onProgress: (done, total) => progress.update(
            value: total > 0 ? done / total : null,
            label: total > 0 ? '$done / $total' : null,
          ),
        );
      } finally {
        progress.close();
      }
    });
    if (!ran) return;
    final report = result;
    if (!context.mounted || report == null) return;
    onComplete?.call();
    await MAlert.notice(
      context,
      title: l10n.app.imageOptimizeDoneTitle,
      closeLabel: l10n.app.imageOptimizeOk,
      message: [
        l10n.app.imageOptimizeScanned(count: report.images),
        if (report.heicConverted > 0)
          l10n.app.imageOptimizeConverted(count: report.heicConverted),
        if (report.heicFailed > 0)
          l10n.app.imageOptimizeConvertFailed(count: report.heicFailed),
        l10n.app.imageOptimizeThumbs,
      ].join('\n'),
    );
  } catch (e, s) {
    logger.e('Optimize images', error: e, stackTrace: s);
    if (context.mounted) toast.error(message: l10n.app.imageOptimizeFailed);
  }
}
