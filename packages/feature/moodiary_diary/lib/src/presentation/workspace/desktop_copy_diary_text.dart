import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:mui/mui.dart';

import 'desktop_diary_host_scope.dart';

Future<void> copyDiaryText(
  BuildContext context,
  WidgetRef ref,
  String diaryId,
) async {
  try {
    final host = DesktopDiaryHostScope.maybeOf(context);
    if (!await ref.read(openDiaryRegistryProvider).flushPendingEdits()) {
      if (context.mounted) toast.error(message: context.l10n.diary.saveFailed);
      return;
    }
    if (!context.mounted || host?.canDeliver() == false) return;
    final repository = ref.read(diaryRepositoryProvider);
    final diary = await repository.getDiaryByBusinessId(diaryId);
    if (!context.mounted || host?.canDeliver() == false) return;
    if (diary == null) {
      toast.error(message: context.l10n.common.loadFailed);
      return;
    }
    final text = MediaMarkup.body(diary.contentText);
    if (text.trim().isEmpty) {
      toast.info(message: context.l10n.share.empty);
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) toast.success(message: context.l10n.common.copied);
  } catch (error, stack) {
    logger.e('Copy diary failed', error: error, stackTrace: stack);
    if (context.mounted) toast.error(message: context.l10n.common.loadFailed);
  }
}
