import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/presentation/controllers/diary_controller.dart';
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
  if (!snackbarContext.mounted) return;
  MSnackbar.show(
    snackbarContext,
    message: l10n.diary.managerRecycled(done: moved.length, total: total),
    icon: LucideIcons.trash2,
    action: MSnackbarAction(
      label: undoLabel,
      onPressed: () async {
        final result = await restoreDiariesByIds(repository, moved);
        if (result.failed == 0 &&
            (result.restored > 0 || result.alreadyVisible > 0)) {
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
