import 'dart:convert' show utf8;
import 'dart:io';

import 'package:fast_image/fast_image.dart';
import 'package:fast_press/fast_press.dart' as press;
import 'package:fast_zip/fast_zip.dart' as archive;
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:moodiary_components/moodiary_components.dart' show MoodPalette;
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:path/path.dart' as p;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../presentation/image/card_style.dart';
import 'export_doc.dart';
import 'export_options.dart';
import 'export_scope.dart';
import 'image_composer.dart';
import 'markdown_writer.dart';
import 'tiptap_to_ir.dart';

part 'export_service.g.dart';

class ExportOutcome {
  final String path;

  final List<String> images;

  final int diaryCount;

  final Set<String> unsupportedNodes;

  final int skippedMedia;

  const ExportOutcome({
    required this.path,
    required this.diaryCount,
    this.images = const [],
    this.unsupportedNodes = const {},
    this.skippedMedia = 0,
  });
}

enum ExportError { emptyScope, cancelled }

enum ExportPhase { converting, writing, serializing }

class ExportProgress {
  final ExportPhase phase;
  final int done;

  // 0 means the total is unknown (indeterminate progress).
  final int total;

  const ExportProgress(this.phase, this.done, this.total);
}

class ExportException implements Exception {
  final ExportError error;

  const ExportException(this.error);

  @override
  String toString() => 'ExportException(${error.name})';
}

@Riverpod(keepAlive: true)
ExportService exportService(Ref ref) => ExportService(
  ref.watch(diaryRepositoryProvider),
  ref.watch(categoryRepositoryProvider),
  ref.watch(tagRepositoryProvider),
  ref.watch(placeRepositoryProvider),
);

class ExportService {
  const ExportService(
    this._diaries,
    this._categories,
    this._tags,
    this._placeRepository,
  );
  final DiaryRepository _diaries;
  final CategoryRepository _categories;
  final TagRepository _tags;
  final PlaceRepository _placeRepository;
  Future<List<Diary>> resolve(ExportScope scope) =>
      scope.resolve(_diaries, _categories);

  Future<ExportOutcome> run({
    required ExportFormat format,
    required ExportScope scope,
    required ExportSettings settings,

    required String videoLabel,
    required String audioLabel,
    required String attachmentLabel,
    void Function(ExportProgress progress)? onProgress,

    press.CancelToken? cancel,

    required MoodPalette palette,
    ImageCardStyle? imageStyle,
  }) async {
    await press.FastPress.ensureInitialized();
    final token = cancel ?? press.CancelToken();
    final diaries = await resolve(scope);
    if (diaries.isEmpty) {
      throw const ExportException(.emptyScope);
    }

    await clearWorkspace();
    final workDir = await _freshWorkDir();
    try {
      final categories = await _categoryNames(diaries);
      final tags = await _tags.getTagsByIds(
        diaries.expand((diary) => diary.tagIds),
      );
      final places = await _places(diaries);
      final media = _MediaStage(
        workDir,
        settings.common.media,
        copyOriginals: format == .markdown,
      );

      final docs = <ExportDoc>[];
      final unsupported = <String>{};
      for (var i = 0; i < diaries.length; i++) {
        _throwIfCancelled(token);
        docs.add(
          await _toExportDoc(
            diaries[i],
            categories,
            tags,
            places,
            format == .markdown ? null : media,
            includePosition: settings.common.includePosition,
          ),
        );
        unsupported.addAll(docs.last.unsupportedNodes);
        onProgress?.call(ExportProgress(.converting, i + 1, diaries.length));
        // Yield a frame so text-only diaries don't freeze the progress bar.
        if (i % 8 == 7) await Future<void>.delayed(.zero);
      }

      final images = <String>[];
      final outcome = switch (format) {
        .markdown => await _writeMarkdown(
          docs,
          settings,
          workDir,
          media,
          token,
        ),
        .docx => await _writeDocx(
          docs,
          settings,
          workDir,
          videoLabel,
          audioLabel,
          attachmentLabel,
          token,
        ),
        .pdf => await _writePdf(
          docs,
          settings,
          workDir,
          videoLabel,
          audioLabel,
          attachmentLabel,
          onProgress,
          token,
        ),
        .image => await _writeImage(
          palette,
          docs,
          settings,
          workDir,
          imageStyle ??
              (throw ArgumentError('image export needs an ImageCardStyle')),
          images,
          onProgress,
          token,
        ),
      };

      return ExportOutcome(
        path: outcome,
        images: images,
        diaryCount: docs.length,
        unsupportedNodes: unsupported,
        skippedMedia: media.skipped,
      );
    } catch (e) {
      await _deleteQuietly(workDir);
      if (e is! ExportException && token.isCancelled()) {
        throw const ExportException(.cancelled);
      }
      rethrow;
    }
  }

  static void _throwIfCancelled(press.CancelToken token) {
    if (token.isCancelled()) throw const ExportException(.cancelled);
  }

  Future<List<ExportDoc>> previewDocs(
    List<Diary> diaries, {
    required bool includePosition,
  }) async {
    final categories = await _categoryNames(diaries);
    final tags = await _tags.getTagsByIds(
      diaries.expand((diary) => diary.tagIds),
    );
    final places = await _places(diaries);
    return [
      for (final diary in diaries)
        await _toExportDoc(
          diary,
          categories,
          tags,
          places,
          null,
          includePosition: includePosition,
        ),
    ];
  }

  static Future<ExportDoc> _toExportDoc(
    Diary diary,
    Map<String, String> categories,
    Map<String, Tag> tags,
    Map<String, Place> places,
    _MediaStage? media, {
    required bool includePosition,
  }) async {
    var content = diary.content;
    if (!TiptapContent.parse(content).isDoc) {
      content =
          switch (DiaryType.fromValue(diary.type)) {
            .richText => QuillDeltaToTiptap.convert(content),
            _ => MarkdownToTiptap.convert(content),
          } ??
          content;
    }

    final doc = TiptapToIr.convert(
      id: diary.id,
      fileNameSnippet: diarySnippet(diary.contentText, maxChars: 48),
      time: diary.time.toLocal(),
      content: content,
      mood: diary.mood,
      weather: diary.weather,
      place: includePosition ? places[diary.placeId] : null,
      tags: [
        for (final entry in resolveTagNames(diary.tagIds, tags)) entry.name,
      ],
      categoryName: categories[diary.categoryId],
      resolvePath: AppFiles.getRealPath,
    );

    return media == null ? doc : media.apply(doc);
  }

  Future<Map<String, String>> _categoryNames(List<Diary> diaries) async {
    final ids = diaries
        .map((d) => d.categoryId)
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet();
    final repository = _categories;
    final names = <String, String>{};
    for (final id in ids) {
      final category = await repository.getCategoryById(id);
      if (category != null && !category.deleted) {
        names[id] = category.categoryName;
      }
    }
    return names;
  }

  Future<Map<String, Place>> _places(List<Diary> diaries) async {
    final ids = diaries.map((d) => d.placeId).whereType<String>().toSet();
    if (ids.isEmpty) return const {};
    final all = await _placeRepository.getAllPlaces();
    return {
      for (final p in all)
        if (ids.contains(p.id)) p.id: p,
    };
  }

  static Future<String> _writeMarkdown(
    List<ExportDoc> docs,
    ExportSettings settings,
    Directory workDir,
    _MediaStage media,
    press.CancelToken token,
  ) async {
    final options = MarkdownOptions(
      media: settings.common.media,
      includeMetaLine: settings.common.includeMeta,
    );

    final outDir = Directory(p.join(workDir.path, 'out'))
      ..createSync(recursive: true);

    // Only serialize links after their targets have been staged successfully.
    Future<String> render(ExportDoc doc) async {
      _throwIfCancelled(token);
      final staged = options.media == .embed ? await media.apply(doc) : doc;
      return MarkdownWriter.write(staged, options);
    }

    if (settings.common.merge) {
      final buffer = StringBuffer();
      for (final doc in docs) {
        buffer.writeln(await render(doc));
        buffer.writeln();
        buffer.writeln('---');
        buffer.writeln();
      }
      File(p.join(outDir.path, '${_stamp()}.md'))
          .writeAsStringSync(buffer.toString());
    } else {
      final used = <String>{};
      for (final doc in docs) {
        final name = _reserveName(
          outDir,
          _fileName(doc, settings.common.nameTemplate),
          'md',
          used,
        );
        File(p.join(outDir.path, name)).writeAsStringSync(await render(doc));
      }
    }

    final entries = outDir.listSync();
    if (entries.length == 1 && entries.single is File) {
      return (entries.single as File).path;
    }
    return _zip(
      outDir,
      p.join(workDir.path, 'moodiary-markdown-${_stamp()}.zip'),
      token,
    );
  }

  static Future<String> _writeDocx(
    List<ExportDoc> docs,
    ExportSettings settings,
    Directory workDir,
    String videoLabel,
    String audioLabel,
    String attachmentLabel,
    press.CancelToken token,
  ) async {
    final layout = settings.docx;
    final style = press.DocxStyle(
      eastAsiaFont: layout.eastAsiaFont.isEmpty ? '宋体' : layout.eastAsiaFont,
      asciiFont: layout.asciiFont,
      fontSizePt: layout.fontSizePt,
      lineSpacing: layout.lineSpacing,
      firstLineIndent: layout.firstLineIndent,
      pageWidth: layout.paper.width,
      pageHeight: layout.paper.height,
      pageMargin: layout.margin,
      includeMeta: settings.common.includeMeta,
      pageBreakBetween: true,
      videoLabel: videoLabel,
      audioLabel: audioLabel,
      attachmentLabel: attachmentLabel,
    );

    final outDir = Directory(p.join(workDir.path, 'out'))
      ..createSync(recursive: true);

    if (settings.common.merge) {
      final path = p.join(outDir.path, '${_stamp()}.docx');
      final builder = await press.DocxBuilder.newInstance(style: style);
      try {
        for (final doc in docs) {
          _throwIfCancelled(token);
          await builder.add(doc: _toIrDoc(doc));
        }
        await builder.finish(outPath: path, cancel: token);
      } finally {
        builder.dispose();
      }
      return path;
    }

    final used = <String>{};
    for (final doc in docs) {
      _throwIfCancelled(token);
      final name = _reserveName(
        outDir,
        _fileName(doc, settings.common.nameTemplate),
        'docx',
        used,
      );
      await press.writeDocx(
        docs: _toIr([doc]),
        style: style,
        outPath: p.join(outDir.path, name),
        cancel: token,
      );
    }
    return _zip(
      outDir,
      p.join(workDir.path, 'moodiary-docx-${_stamp()}.zip'),
      token,
    );
  }

  static Future<String> _writePdf(
    List<ExportDoc> docs,
    ExportSettings settings,
    Directory workDir,
    String videoLabel,
    String audioLabel,
    String attachmentLabel,
    void Function(ExportProgress progress)? onProgress,
    press.CancelToken token,
  ) async {
    final layout = settings.pdf;
    final style = press.PdfStyle(
      fontPath: AppFiles.getRealPath('font', layout.eastAsiaFont),
      fontSizePt: layout.fontSizePt,
      lineSpacing: layout.lineSpacing,
      firstLineIndent: layout.firstLineIndent,
      pageWidthMm: layout.paper.widthMm,
      pageHeightMm: layout.paper.heightMm,
      pageMarginMm: layout.margin * 25.4 / 1440,
      includeMeta: settings.common.includeMeta,
      videoLabel: videoLabel,
      audioLabel: audioLabel,
      attachmentLabel: attachmentLabel,
    );

    final outDir = Directory(p.join(workDir.path, 'out'))
      ..createSync(recursive: true);

    if (settings.common.merge) {
      final path = p.join(outDir.path, '${_stamp()}.pdf');
      final builder = await press.PdfBuilder.newInstance(style: style);
      try {
        onProgress?.call(ExportProgress(.writing, 0, docs.length));
        for (var i = 0; i < docs.length; i++) {
          _throwIfCancelled(token);
          await builder.add(doc: _toIrDoc(docs[i]));
          onProgress?.call(ExportProgress(.writing, i + 1, docs.length));
        }
        onProgress?.call(const ExportProgress(.serializing, 0, 0));
        await builder.finish(outPath: path, cancel: token);
      } finally {
        builder.dispose();
      }
      return path;
    }

    final used = <String>{};
    var done = 0;
    onProgress?.call(ExportProgress(.writing, 0, docs.length));
    for (final doc in docs) {
      _throwIfCancelled(token);
      final name = _reserveName(
        outDir,
        _fileName(doc, settings.common.nameTemplate),
        'pdf',
        used,
      );
      await press.writePdf(
        docs: _toIr([doc]),
        style: style,
        outPath: p.join(outDir.path, name),
        cancel: token,
      );
      onProgress?.call(ExportProgress(.writing, ++done, docs.length));
    }
    return _zip(
      outDir,
      p.join(workDir.path, 'moodiary-pdf-${_stamp()}.zip'),
      token,
    );
  }

  static Future<String> _writeImage(
    MoodPalette palette,
    List<ExportDoc> docs,
    ExportSettings settings,
    Directory workDir,
    ImageCardStyle style,
    List<String> images,
    void Function(ExportProgress progress)? onProgress,
    press.CancelToken token,
  ) async {
    final outDir = Directory(p.join(workDir.path, 'out'))
      ..createSync(recursive: true);

    Future<String> compose(List<ExportDoc> group, String name) async {
      final path = p.join(outDir.path, name);
      final result = await ImageComposer.composeToFile(
        palette: palette,
        docs: group,
        common: settings.common,
        options: settings.image,
        style: style,
        outPath: path,
        isCancelled: token.isCancelled,
      );
      return result.path;
    }

    if (settings.common.merge) {
      onProgress?.call(const ExportProgress(.writing, 0, 1));
      final path = await compose(docs, '${_stamp()}.png');
      images.add(path);
      onProgress?.call(const ExportProgress(.writing, 1, 1));
      return path;
    }

    final used = <String>{};
    onProgress?.call(ExportProgress(.writing, 0, docs.length));
    for (var i = 0; i < docs.length; i++) {
      _throwIfCancelled(token);
      final name = _reserveName(
        outDir,
        _fileName(docs[i], settings.common.nameTemplate),
        'png',
        used,
      );
      images.add(await compose([docs[i]], name));
      onProgress?.call(ExportProgress(.writing, i + 1, docs.length));
    }

    if (images.length <= _kLooseImageLimit) return images.first;
    final zipPath = await _zip(
      outDir,
      p.join(workDir.path, 'moodiary-image-${_stamp()}.zip'),
      token,
    );
    images.clear();
    return zipPath;
  }

  static const int _kLooseImageLimit = 9;

  static press.IrDoc _toIrDoc(ExportDoc doc) =>
      doc.toIr(TimeFormat.longDateTime(doc.time));

  static List<press.IrDoc> _toIr(List<ExportDoc> docs) => [
    for (final doc in docs) _toIrDoc(doc),
  ];

  static String _fileName(ExportDoc doc, String template) {
    final t = doc.time;
    String two(int v) => v.toString().padLeft(2, '0');
    final date = '${t.year}-${two(t.month)}-${two(t.day)}';
    if (doc.fileNameSnippet.isEmpty) {
      template = template.replaceAllMapped(
        RegExp(r'[-_ ]*(?:\{title\}[-_ ]*)+'),
        (match) {
          if (match.start == 0 || match.end == template.length) return '';
          final separators = match[0]!.replaceAll('{title}', '');
          return separators.isEmpty ? '' : separators[0];
        },
      );
    }
    final name = template
        .replaceAllMapped(
          RegExp(r'\{(date|id|title)\}'),
          (match) => switch (match[1]) {
            'date' => date,
            'id' => doc.id,
            _ => doc.fileNameSnippet,
          },
        )
        .trim();
    return name.isEmpty ? date : name;
  }

  static const int _kMaxBaseNameBytes = 200;
  static final _illegalFileNameChars = RegExp(r'[/\\:*?"<>|\x00-\x1f\x7f]');
  static final _trailingDotsOrSpaces = RegExp(r'[. ]+$');
  static final _windowsReservedName = RegExp(
    r'^(?:CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$',
    caseSensitive: false,
  );

  static bool _isWindowsReserved(String base) {
    final dot = base.indexOf('.');
    final head = (dot < 0 ? base : base.substring(0, dot)).trimRight();
    return _windowsReservedName.hasMatch(head);
  }

  static String _clipFileNameBase(String base) {
    final buf = StringBuffer();
    var bytes = 0;
    var count = 0;
    for (final cluster in base.characters) {
      if (count >= 80) break;
      final n = utf8.encode(cluster).length;
      if (bytes + n > _kMaxBaseNameBytes) break;
      buf.write(cluster);
      bytes += n;
      count++;
    }
    return buf.toString().trimRight();
  }

  @visibleForTesting
  static String sanitizeFileNameBase(String raw) {
    var base = raw
        .replaceAll(_illegalFileNameChars, '_')
        .trim()
        .replaceFirst(_trailingDotsOrSpaces, '');
    base = _clipFileNameBase(base).replaceFirst(_trailingDotsOrSpaces, '');
    if (base.isEmpty || base == '.' || base == '..') return 'diary';
    if (_isWindowsReserved(base)) {
      base = _clipFileNameBase('_$base')
          .replaceFirst(_trailingDotsOrSpaces, '');
    }
    return base;
  }

  static String _reserveName(
    Directory outDir,
    String raw,
    String extension,
    Set<String> used,
  ) {
    final base = sanitizeFileNameBase(raw);

    // Case-insensitive volumes would merge names that differ only in case.
    for (var n = 1; ; n++) {
      final name = n == 1 ? '$base.$extension' : '$base ($n).$extension';
      if (!used.add(name.toLowerCase())) continue;
      try {
        File(p.join(outDir.path, name)).createSync(exclusive: true);
        return name;
      } on PathExistsException {
        continue;
      }
    }
  }

  static String _stamp() {
    final t = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return 'moodiary-${t.year}${two(t.month)}${two(t.day)}-'
        '${two(t.hour)}${two(t.minute)}${two(t.second)}';
  }

  static Future<String> _zip(
    Directory dir,
    String zipPath,
    press.CancelToken token,
  ) async {
    await archive.FastZip.ensureInitialized();
    final zip = await archive.Zip.newInstance(filePath: zipPath);
    try {
      for (final entity in dir.listSync(recursive: true)) {
        if (entity is! File) continue;
        _throwIfCancelled(token);
        await zip.addFile(
          filePath: entity.path,
          zipPath: p.posix.joinAll(
            p.split(p.relative(entity.path, from: dir.path)),
          ),
          stored: true,
        );
      }
      await zip.finish();
    } finally {
      zip.dispose();
    }
    return zipPath;
  }

  static Future<Directory> _freshWorkDir() async {
    final dir = Directory(
      p.join(
        PlatformService.get().applicationCachePath,
        'export',
        DateTime.now().microsecondsSinceEpoch.toString(),
      ),
    );
    await dir.create(recursive: true);
    return dir;
  }

  static Future<void> _deleteQuietly(Directory dir) async {
    try {
      if (dir.existsSync()) await dir.delete(recursive: true);
    } catch (_) {}
  }

  static Future<void> clearWorkspace() async {
    final root = Directory(
      p.join(PlatformService.get().applicationCachePath, 'export'),
    );
    await _deleteQuietly(root);
  }
}

class _MediaStage {
  final Directory _workDir;
  final ExportMediaPolicy _policy;
  final bool copyOriginals;
  final Map<String, String?> _converted = {};

  final _copied = <String, bool>{};

  int skipped = 0;

  _MediaStage(this._workDir, this._policy, {this.copyOriginals = false});

  Future<ExportDoc> apply(ExportDoc doc) async {
    if (_policy == .none) {
      return _rebuild(doc, await _mapBlocks(doc.blocks, _dropMedia));
    }
    return _rebuild(doc, await _mapBlocks(doc.blocks, _stageBlock));
  }

  Future<List<IrBlock>> _mapBlocks(
    List<IrBlock> blocks,
    Future<IrBlock?> Function(IrBlock) visit,
  ) async {
    final out = <IrBlock>[];
    for (final block in blocks) {
      final mapped = await visit(block);
      if (mapped != null) out.add(mapped);
    }
    return out;
  }

  Future<IrBlock?> _dropMedia(IrBlock block) async => switch (block) {
    IrBlock_Image() || IrBlock_Media() || IrBlock_Attachment() => null,
    _ => _mapChildren(block, _dropMedia),
  };

  Future<IrBlock> _mapChildren(
    IrBlock block,
    Future<IrBlock?> Function(IrBlock) visit,
  ) async => switch (block) {
    IrBlock_Quote(:final children) => IrBlock.quote(
      children: await _mapBlocks(children, visit),
    ),
    IrBlock_List(:final ordered, :final start, :final items) => IrBlock.list(
      ordered: ordered,
      start: start,
      items: [
        for (final item in items)
          IrListItem(
            children: await _mapBlocks(item.children, visit),
            checked: item.checked,
          ),
      ],
    ),
    IrBlock_Table(:final rows) => IrBlock.table(
      rows: [
        for (final row in rows)
          IrRow(
            cells: [
              for (final cell in row.cells)
                IrCell(
                  children: await _mapBlocks(cell.children, visit),
                  colspan: cell.colspan,
                  rowspan: cell.rowspan,
                  align: cell.align,
                  header: cell.header,
                ),
            ],
          ),
      ],
    ),
    _ => block,
  };

  Future<IrBlock?> _stageBlock(IrBlock block) async {
    switch (block) {
      case IrBlock_Image():
        if (block.isExternal) return block;
        if (_policy == .placeholder) return null;
        final staged = await _stageImage(block.path);
        if (staged == null) {
          skipped++;
          return null;
        }
        return .image(
          path: staged,
          alt: block.alt,
          widthPercent: block.widthPercent,
          isExternal: false,
        );

      case IrBlock_Media():
        if (copyOriginals &&
            !_copyAsset(block.path, '${block.kind}/${block.filename}')) {
          skipped++;
          return null;
        }
        final cover = block.coverPath == null || _policy == .placeholder
            ? null
            : await _stageImage(block.coverPath!);
        return .media(
          kind: block.kind,
          name: block.name,
          filename: block.filename,
          path: block.path,
          coverPath: cover,
          widthPercent: block.widthPercent,
        );

      case IrBlock_Attachment():
        if (copyOriginals &&
            !_copyAsset(block.path, 'file/${block.filename}')) {
          skipped++;
          return null;
        }
        return block;

      default:
        return _mapChildren(block, _stageBlock);
    }
  }

  Future<String?> _stageImage(String source) async {
    if (_converted.containsKey(source)) return _converted[source];

    if (!File(source).existsSync()) {
      _converted[source] = null;
      return null;
    }
    if (copyOriginals) {
      return _converted[source] =
          _copyAsset(source, 'image/${p.basename(source)}') ? source : null;
    }

    final name = '${p.basenameWithoutExtension(source)}.jpg';
    final target = p.join(_workDir.path, 'media', name);
    try {
      await FastImageCodec.containToFile(
        filePath: source,
        outputPath: target,
        // maxWidth/maxHeight would enlarge small images.
        spec: const FastCompressSpec(compressFormat: .jpeg, quality: 85),
      );
    } catch (e, st) {
      logger.e('导出转码失败：$source', error: e, stackTrace: st);
      _converted[source] = null;
      return null;
    }
    _converted[source] = target;
    return target;
  }

  bool _copyAsset(String path, String relative) =>
      _copied.putIfAbsent(path, () {
        final source = File(path);
        if (!source.existsSync()) return false;
        final target = File(p.join(_workDir.path, 'out', 'assets', relative));
        target.parent.createSync(recursive: true);
        try {
          source.copySync(target.path);
          return true;
        } on FileSystemException {
          // Skip a source that disappeared; disk errors must fail the export.
          if (source.existsSync()) rethrow;
          if (target.existsSync()) target.deleteSync();
          return false;
        }
      });

  ExportDoc _rebuild(ExportDoc doc, List<IrBlock> blocks) => ExportDoc(
    id: doc.id,
    fileNameSnippet: doc.fileNameSnippet,
    time: doc.time,
    mood: doc.mood,
    weather: doc.weather,
    place: doc.place,
    tags: doc.tags,
    categoryName: doc.categoryName,
    blocks: blocks,
    unsupportedNodes: doc.unsupportedNodes,
  );
}
