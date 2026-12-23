import 'dart:convert';
import 'dart:io';

import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:path/path.dart' as p;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../data/import/import_media_stage.dart';
import '../../data/import/import_source.dart';
import '../../data/import/markdown_front_matter.dart';
import '../../data/import/markdown_importer.dart';

part 'markdown_import_controller.g.dart';

@riverpod
MarkdownImporter markdownImporter(Ref ref) => MarkdownImporter(
  diaries: ref.watch(diaryRepositoryProvider),
  categories: ref.watch(categoryRepositoryProvider),
  places: ref.watch(placeRepositoryProvider),
  tags: ref.watch(tagRepositoryProvider),
  media: AppImportMediaStore(ref.watch(heifDecoderProvider)),
);

class MarkdownImportController extends ChangeNotifier {
  MarkdownImportController({this.preview = false});
  final bool preview;
  bool _disposed = false;
  MarkdownImportSource? source;
  String? fileName;
  bool scanning = false;
  bool running = false;
  bool cancelRequested = false;
  (int, int)? progress;

  @override
  void dispose() {
    if (!running) source?.dispose();
    _disposed = true;
    super.dispose();
  }

  MarkdownImportReport? result;
  final entries = <MarkdownEntryOutcome>[];
  final metadata = <MarkdownEntryMeta>[];
  int? sizeBytes;
  int? mediaCount;

  Future<void> _preview(MarkdownImportSource source, String path) async {
    metadata.clear();
    entries.clear();
    sizeBytes = null;
    mediaCount = null;
    try {
      if (source.count > 1 && !FileExtensions.isZip(path)) {
        fileName = source.entries
            .take(2)
            .map((entry) => entry.name)
            .join(' · ');
        var bytes = 0;
        for (final entry in source.entries) {
          bytes += await File(entry.path).length();
        }
        sizeBytes = bytes;
      } else {
        sizeBytes = await File(path).length();
      }
      final assets = Directory(p.join(source.root.path, 'assets'));
      mediaCount = await assets.exists()
          ? await assets
                .list(recursive: true, followLinks: false)
                .where((file) => file is File)
                .length
          : 0;
      for (final entry in source.entries.take(5)) {
        final bytes = await File(entry.path)
            .openRead(0, 65536)
            .expand((chunk) => chunk)
            .toList();
        metadata.add(
          MarkdownFrontMatter.parse(utf8.decode(bytes, allowMalformed: true))
              .meta,
        );
      }
    } on FileSystemException {
      // The importer reports unreadable entries individually.
    }
  }

  Future<int?> pickFile(IFilePicker picker) async {
    final file = await picker.pickFile(
      allowedExtensions: const [
        ...FileExtensions.zip,
        ...FileExtensions.markdown,
      ],
    );
    if (file == null || _disposed) return null;

    return scan(file.path);
  }

  Future<int?> scan(
    String path, {
    Iterable<String> additional = const [],
  }) async {
    if (_disposed || running || scanning) return null;
    final previous = source;
    scanning = true;
    source = null;
    fileName = p.basename(path);
    notifyListeners();
    MarkdownImportSource? opened;
    try {
      await previous?.dispose();
      opened = await MarkdownImportSource.open(path, additional: additional);
      if (!_disposed && preview) await _preview(opened, path);
      if (_disposed) return null;
      source = opened;
      return opened.count;
    } finally {
      if (source == null) await opened?.dispose();
      scanning = false;
      if (!_disposed) notifyListeners();
    }
  }

  void resetReport() {
    result = null;
    notifyListeners();
  }

  void cancelRun() {
    cancelRequested = true;
    if (!_disposed) notifyListeners();
  }

  String? progressLabel() =>
      progress == null ? null : '${progress!.$1} / ${progress!.$2}';

  Future<MarkdownImportReport?> run(
    MarkdownImporter importer, {
    Future<void> Function(MarkdownImportReport)? present,
  }) async {
    final selected = source;
    if (_disposed || selected == null || running) return null;
    running = true;
    entries.clear();
    cancelRequested = false;
    progress = (0, selected.count);
    notifyListeners();
    try {
      final report = await importer.run(
        selected,
        isCancelled: () => cancelRequested,
        onEntry: preview ? entries.add : null,
        onProgress: (done, total) {
          progress = (done, total);
          if (!_disposed) notifyListeners();
        },
      );
      await present?.call(report);
      result = report;
      source = null;
      fileName = null;
      return report;
    } finally {
      if (_disposed || source == null) await selected.dispose();
      running = false;
      progress = null;
      if (!_disposed) notifyListeners();
    }
  }

  String summary(MarkdownImportReport report, Translations l10n) {
    final base = l10n.export.importSummary(
      diary: report.diaries,
      category: report.categories,
      place: report.places,
    );
    final withSkipped = report.skipped > 0
        ? l10n.export.importSummarySkipped(base: base, skipped: report.skipped)
        : base;
    final summary = report.failed > 0
        ? l10n.export.importSummaryFailed(
            base: withSkipped,
            failed: report.failed,
          )
        : withSkipped;
    return report.cancelled
        ? l10n.export.importStopped(summary: summary)
        : report.failed > 0
        ? l10n.export.importPartial(summary: summary)
        : l10n.export.importDone(summary: summary);
  }
}
