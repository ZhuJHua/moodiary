import 'dart:io';

import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:path/path.dart' as p;

String desktopFileSize(int bytes) {
  final units = AppFiles.bytesToUnits(bytes);
  return "${units['size']} ${units['unit']}";
}

class DesktopExportFiles {
  const DesktopExportFiles({
    required this.canDeliver,
    required this.pickFolder,
    required this.publish,
  });

  /// Read the current lock state even when the settings route stays mounted.
  final bool Function() canDeliver;

  final Future<String?> Function() pickFolder;

  /// Atomically move on the same volume. Return false only for a collision.
  final Future<bool> Function(String staged, String destination) publish;

  Future<void> save(
    List<String> paths,
    Translations t, {
    bool Function()? isCancelled,
  }) async {
    bool stopped() => !canDeliver() || (isCancelled?.call() ?? false);
    try {
      if (stopped()) return;
      final directory = await pickFolder();
      if (directory == null || stopped()) return;
      final staging = await Directory(directory).createTemp('.moodiary-');
      try {
        final staged = File(p.join(staging.path, 'payload'));
        for (final source in paths) {
          if (stopped()) return;
          final handle = await staged.open(mode: FileMode.write);
          try {
            await for (final bytes in File(source).openRead()) {
              if (stopped()) return;
              await handle.writeFrom(bytes);
            }
            await handle.flush();
          } finally {
            await handle.close();
          }
          final stem = p.basenameWithoutExtension(source);
          final ext = p.extension(source);
          for (var suffix = 0; ; suffix++) {
            if (stopped()) return;
            final name = suffix == 0 ? '$stem$ext' : '$stem ($suffix)$ext';
            if (await publish(staged.path, p.join(directory, name))) break;
          }
        }
      } finally {
        await staging.delete(recursive: true);
      }
      if (!stopped()) {
        toast.success(message: t.media.exported(count: paths.length));
      }
    } catch (error) {
      if (!stopped()) toast.error(message: t.export.failed(error: '$error'));
    }
  }
}
