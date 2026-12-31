import 'dart:io';

import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:path/path.dart' as p;

String desktopFileSize(int bytes) {
  final units = AppFiles.bytesToUnits(bytes);
  return '${units['size']} ${units['unit']}';
}

class DesktopExportFiles {
  const DesktopExportFiles({
    required this.canDeliver,
    this.pickFolder = FileDelivery.pickDirectory,
    this.publish = FileDelivery.publish,
  });

  /// Read the current lock state even when the settings route stays mounted.
  final bool Function() canDeliver;

  final Future<String?> Function() pickFolder;

  /// Atomically move on the same volume. Return false only for a collision.
  final Future<bool> Function(String staged, String destination) publish;

  Future<void> save(
    List<String> paths,
    Translations l10n, {
    bool Function()? isCancelled,
  }) async {
    bool stopped() => !canDeliver() || (isCancelled?.call() ?? false);
    try {
      if (stopped()) return;
      final directory = await pickFolder();
      if (directory == null || stopped()) return;
      for (final source in paths) {
        if (!await FileDelivery.save(
          File(source),
          p.basename(source),
          folder: directory,
          canDeliver: () => !stopped(),
          publish: publish,
        )) {
          return;
        }
      }
      if (!stopped()) {
        toast.success(message: l10n.export.exported(count: paths.length));
      }
    } catch (error) {
      if (!stopped()) toast.error(message: l10n.export.failed(error: '$error'));
    }
  }
}
