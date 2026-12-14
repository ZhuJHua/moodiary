import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:mui/mui.dart';

Future<void> copyDiaryText(BuildContext context, String diaryId) async {
  try {
    final repository = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(diaryRepositoryProvider);
    final diary = await repository.getDiaryByBusinessId(diaryId);
    if (!context.mounted) return;
    if (diary == null) {
      toast.error(message: context.l10n.common.loadFailed);
      return;
    }
    if (diary.contentText.trim().isEmpty) {
      toast.info(message: context.l10n.share.empty);
      return;
    }
    await Clipboard.setData(ClipboardData(text: diary.contentText));
    if (context.mounted) toast.success(message: context.l10n.common.copied);
  } catch (error, stack) {
    logger.e('Copy diary failed', error: error, stackTrace: stack);
    if (context.mounted) toast.error(message: context.l10n.common.loadFailed);
  }
}
