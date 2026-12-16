import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_export/moodiary_export.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../window/desktop_window.dart';
import '../window/image_transfer.dart';
import '../window/media_export.dart';

Future<void> shareDesktopDiary(BuildContext context, String id) async {
  final registry = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(openDiaryRegistryProvider);
  if (!await registry.flushPendingEdits()) {
    if (context.mounted) toast.error(message: context.l10n.diary.saveFailed);
    return;
  }
  if (context.mounted && desktopWindow.canDeliver()) {
    await exportDesktopDiaries(context, {id});
  }
}

Future<bool> saveDiaryExport(
  File source,
  String name, {
  bool Function()? canDeliver,
}) => saveDesktopMedia(
  source,
  name,
  canDeliver: () => desktopWindow.canDeliver() && (canDeliver?.call() ?? true),
);

Future<void> exportDesktopDiaries(
  BuildContext context,
  Set<String> ids, {
  bool Function(String) copyImage = copyDesktopImage,
  Future<bool> Function(String, String, bool Function())? saveFile,
}) {
  final selection = Set<String>.unmodifiable(ids);
  return MSheet.show<void>(
    context,
    width: MSheet.wideWidth,
    height: 620,
    builder: (_) => DesktopDiaryExport(
      ids: selection,
      canDeliver: desktopWindow.canDeliver,
      copyImage: copyImage,
      saveFile:
          saveFile ??
          (path, name, canDeliver) =>
              saveDiaryExport(File(path), name, canDeliver: canDeliver),
    ),
  );
}
