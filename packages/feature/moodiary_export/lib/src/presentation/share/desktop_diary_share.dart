import 'dart:io';

import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_export/moodiary_export.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

DiaryShareHandler shareDesktopDiary(
  OpenDiaryRegistry registry,
  bool Function() canDeliver,
) =>
    (context, id) => exportDesktopDiaries(
      context,
      {id},
      registry: registry,
      canDeliver: canDeliver,
    );

Future<bool> saveDiaryExport(
  File source,
  String name, {
  bool Function()? canDeliver,
}) => FileDelivery.save(
  source,
  name,
  canDeliver: () => canDeliver?.call() ?? true,
);

Future<void> exportDesktopDiaries(
  BuildContext context,
  Set<String> ids, {
  required OpenDiaryRegistry registry,
  required bool Function() canDeliver,
  Future<bool> Function(String, String, bool Function())? saveFile,
}) async {
  final selection = Set<String>.unmodifiable(ids);
  if (!await registry.flushPendingEdits()) {
    if (context.mounted) toast.error(message: context.l10n.diary.saveFailed);
    return;
  }
  if (!context.mounted ||
      !canDeliver() ||
      !await AppAuth.verify(context, .dataExport) ||
      !context.mounted ||
      !canDeliver()) {
    return;
  }
  await MSheet.show<void>(
    context,
    width: MSheet.wideWidth,
    height: 620,
    builder: (_) => DesktopDiaryExportSheet(
      ids: selection,
      canDeliver: canDeliver,
      saveFile:
          saveFile ??
          (path, name, canDeliver) =>
              saveDiaryExport(File(path), name, canDeliver: canDeliver),
    ),
  );
}
