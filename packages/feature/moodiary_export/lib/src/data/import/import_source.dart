import 'dart:io';

import 'package:fast_zip/fast_zip.dart' as archive;
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:path/path.dart' as p;

class MarkdownEntryFile {
  final String path;

  String get name => p.basename(path);

  const MarkdownEntryFile(this.path);
}

class MarkdownImportSource {
  final Directory root;

  final List<MarkdownEntryFile> entries;

  final Directory _workDir;

  const MarkdownImportSource._(this.root, this.entries, this._workDir);

  int get count => entries.length;

  factory MarkdownImportSource.scan(Directory root) =>
      MarkdownImportSource._(root, _scan(root), root);

  static Future<MarkdownImportSource> open(
    String path, {
    archive.CancelToken? cancel,
    Iterable<String> additional = const [],
  }) async {
    // A desktop import can outlive its settings window.
    final workspace = Directory(_workspaceRoot());
    if (await workspace.exists()) {
      await for (final dir in workspace.list(followLinks: false)) {
        if (dir is Directory && !_active.contains(dir.path)) {
          await _deleteQuietly(dir);
        }
      }
    }
    final workDir = Directory(
      p.join(
        _workspaceRoot(),
        DateTime.now().microsecondsSinceEpoch.toString(),
      ),
    );
    _active.add(workDir.path);
    try {
      await workDir.create(recursive: true);
      if (additional.isNotEmpty) {
        final entries = <MarkdownEntryFile>[];
        for (final file in [path, ...additional]) {
          if (!FileExtensions.isMarkdown(file)) throw ArgumentError.value(file);
          // Keep the original basename for date inference, even for duplicates.
          final folder = await workDir.createTemp('entry-');
          final copy = await File(file)
              .copy(p.join(folder.path, p.basename(file)));
          entries.add(MarkdownEntryFile(copy.path));
        }
        return MarkdownImportSource._(workDir, entries, workDir);
      }
      if (FileExtensions.isMarkdown(path)) {
        await File(path).copy(p.join(workDir.path, p.basename(path)));
      } else {
        await archive.FastZip.ensureInitialized();
        await archive.Zip.extract(
          zipPath: path,
          destDir: workDir.path,
          cancel: cancel ?? archive.CancelToken(),
        );
      }
      final root = _resolveRoot(workDir);
      return MarkdownImportSource._(root, _scan(root), workDir);
    } catch (_) {
      _active.remove(workDir.path);
      await _deleteQuietly(workDir);
      rethrow;
    }
  }

  // Compressing a folder often adds an outer directory (and __MACOSX/).
  static Directory _resolveRoot(Directory workDir) {
    if (_scan(workDir).isNotEmpty) return workDir;
    final dirs = workDir
        .listSync()
        .whereType<Directory>()
        .where((d) => !_ignored(p.basename(d.path)))
        .toList();
    if (dirs.length == 1) return dirs.single;
    return workDir;
  }

  static List<MarkdownEntryFile> _scan(Directory dir) {
    final files = dir
        .listSync()
        .whereType<File>()
        .where(
          (f) =>
              FileExtensions.isMarkdown(f.path) &&
              !_ignored(p.basename(f.path)),
        )
        .map((f) => MarkdownEntryFile(f.path))
        .toList();
    files.sort((a, b) => a.name.compareTo(b.name));
    return files;
  }

  static bool _ignored(String name) =>
      name.startsWith('.') || name == '__MACOSX';

  static final _active = <String>{};
  Future<void> dispose() async {
    _active.remove(_workDir.path);
    await _deleteQuietly(_workDir);
  }

  static String _workspaceRoot() =>
      p.join(PlatformService.get().applicationCachePath, 'import');

  static Future<void> clearWorkspace() =>
      _deleteQuietly(Directory(_workspaceRoot()));

  static Future<void> _deleteQuietly(Directory dir) async {
    try {
      if (dir.existsSync()) await dir.delete(recursive: true);
    } catch (_) {}
  }
}
