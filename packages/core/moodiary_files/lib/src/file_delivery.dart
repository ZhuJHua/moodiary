import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_native/moodiary_native.dart';
import 'package:path/path.dart' as path;

abstract final class FileDelivery {
  static Future<String?> pickDirectory() async =>
      (await FilePicker.pickDirectory())?.toFilePath();

  static Future<String?> showSavePanel(String suggestedName) =>
      FileStagingApi().showSavePanel(suggestedName);

  static Future<bool> publish(String staged, String destination) async =>
      switch (await FileStagingApi().publishExport(staged, destination)) {
        null => true,
        'exists' => false,
        final error => throw FileSystemException(error, destination),
      };

  static String _truncate(String value, int budget) {
    final result = StringBuffer();
    for (final rune in value.runes) {
      final char = String.fromCharCode(rune);
      budget -= utf8.encode(char).length;
      if (budget < 0) break;
      result.write(char);
    }
    return result.toString();
  }

  static String _fileName(String name, int number) {
    final safe = path.posix.basename(name.replaceAll('\\', '/'));
    final suffix = number == 1 ? '' : ' ($number)';
    final extension = _truncate(path.extension(safe), 255 - suffix.length - 4);
    final budget = 255 - utf8.encode(extension).length - suffix.length;
    final stem = _truncate(path.basenameWithoutExtension(safe), budget);
    final base = const {'', '.', '..'}.contains(stem) ? 'file' : stem;
    return '$base$suffix$extension';
  }

  /// Only the save panel authorizes replacement. Folder exports never overwrite.
  static Future<bool> save(
    File source,
    String name, {
    String? folder,
    required bool Function() canDeliver,
    Future<bool> Function(String, String) publish = FileDelivery.publish,
  }) async {
    if (!canDeliver()) return false;
    final String? target;
    final Directory directory;
    if (folder == null) {
      target = await showSavePanel(_fileName(name, 1));
      if (target == null || !canDeliver()) return false;
      directory = Directory(
        await FileStagingApi().replacementDirectory(target),
      );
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
      if (target != null) {
        await staged.rename(target);
        return true;
      }
      for (var n = 1; canDeliver(); n++) {
        final dest = path.join(folder!, _fileName(name, n));
        if (await publish(staged.path, dest)) return true;
      }
      return false;
    } finally {
      try {
        if (await staged.exists()) await staged.delete();
        await directory.delete();
      } on FileSystemException catch (error, stack) {
        if (!canDeliver()) rethrow;
        logger.e('Clean up staged export', error: error, stackTrace: stack);
      }
    }
  }
}
