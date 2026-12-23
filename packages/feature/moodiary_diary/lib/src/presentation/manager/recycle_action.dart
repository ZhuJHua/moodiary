import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/presentation/controllers/diary_controller.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

void showRecycleResult(
  BuildContext snackbarContext,
  DiaryRepository repository,
  List<String> moved,
  int total,
  String undoLabel,
) {
  if (moved.isEmpty) {
    toast.info(message: l10n.diary.managerRecycled(done: 0, total: total));
    return;
  }
  MSnackbar.show(
    snackbarContext,
    message: moved.length != total
        ? l10n.diary.managerRecycled(done: moved.length, total: total)
        : total == 1
        ? l10n.diary.movedToRecycle
        : l10n.app.homeMovedToRecycle(count: total),
    icon: LucideIcons.trash2,
    action: MSnackbarAction(
      label: undoLabel,
      onPressed: () async {
        if (!snackbarContext.mounted) return;
        late final RestoreBatchResult result;
        try {
          final ran = await WriteScope.run(snackbarContext, () async {
            result = await restoreDiariesByIds(repository, moved);
            if (result.failed > 0) throw const _RestoreIncomplete();
          });
          if (!ran) return;
        } on _RestoreIncomplete {
          // Reported from the batch result below.
        }
        if (result.failed == 0) {
          toast.success(message: l10n.diary.recycleRestored);
        } else if (result.restored > 0) {
          toast.error(
            message: l10n.diary.recycleRestorePartial(
              restored: result.restored,
              failed: result.failed,
            ),
          );
        } else {
          toast.error(message: l10n.diary.recycleRestoreFailed);
        }
      },
    ),
  );
}

class _RestoreIncomplete implements Exception {
  const _RestoreIncomplete();
}
