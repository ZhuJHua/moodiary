import 'dart:convert';
import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:path/path.dart' as path;

import 'window_events.g.dart';

/// A save panel confirms replacement. Folder exports must never replace.
Future<bool> saveDesktopMedia(
  File source,
  String name, {
  String? folder,
  required bool Function() canDeliver,
}) async {
  if (!canDeliver()) return false;
  final File? target;
  final Directory directory;
  if (folder == null) {
    final location = await FileSelectorPlatform.instance.getSaveLocation(
      options: SaveDialogOptions(suggestedName: name),
    );
    if (location == null || !canDeliver()) return false;
    target = File(location.path);
    // A sandboxed save panel grants access to one file, not its siblings.
    directory = Platform.isMacOS
        ? Directory(await MacExportHost().replacementDirectory(target.path))
        : await target.parent.createTemp('.moodiary-');
  } else {
    target = null;
    directory = await Directory(folder).createTemp('.moodiary-');
  }
  final staged = File.fromUri(directory.uri.resolve('payload'));
  try {
    if (!canDeliver()) return false;
    final handle = await staged.open(mode: FileMode.write);
    try {
      await for (final bytes in source.openRead()) {
        if (!canDeliver()) return false;
        await handle.writeFrom(bytes);
      }
      await handle.flush();
    } finally {
      await handle.close();
    }
    if (!canDeliver()) return false;
    if (target == null) {
      final host = WindowHost();
      final safe = path.posix.basename(name.replaceAll('\\', '/'));
      final ext = path.extension(safe);
      final stem = path.basenameWithoutExtension(safe);
      for (var n = 1; canDeliver(); n++) {
        final suffix = n == 1 ? '' : ' ($n)';
        var base = stem;
        while (base.isNotEmpty &&
            utf8.encode('$base$suffix$ext').length > 255) {
          base = String.fromCharCodes(base.runes.take(base.runes.length - 1));
        }
        final dest = path.join(folder!, '$base$suffix$ext');
        if (await host.publishExport(staged.path, dest)) return true;
      }
      return false;
    }
    if (Platform.isWindows) {
      await WindowsExportHost().commitExport(staged.path, target.path);
    } else {
      await staged.rename(target.path);
    }
    return true;
  } finally {
    try {
      if (await staged.exists()) await staged.delete();
      await directory.delete();
    } on FileSystemException catch (e, s) {
      if (!canDeliver()) rethrow;
      logger.e('Clean up staged media export', error: e, stackTrace: s);
    }
  }
}
