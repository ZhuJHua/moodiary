import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/desktop.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:path/path.dart' as p;

import '../data/import/import_media_stage.dart';
import '../data/import/import_source.dart';
import '../data/import/markdown_front_matter.dart';
import '../data/import/markdown_importer.dart';
import 'desktop_export_footer.dart';
import 'desktop_files.dart';

part 'desktop_markdown_import_page.dart';

class MarkdownImportPage extends ConsumerStatefulWidget {
  const MarkdownImportPage({super.key, this.filePath});
  factory MarkdownImportPage.fromRoute(GoRouterState state) =>
      MarkdownImportPage(filePath: state.params['file_path'] as String?);
  final String? filePath;

  @override
  ConsumerState<MarkdownImportPage> createState() => _MarkdownImportPageState();
}

class _MarkdownImportPageState extends ConsumerState<MarkdownImportPage> {
  MarkdownImportSource? _source;
  String? _fileName;
  bool _scanning = false;
  bool _running = false;
  bool _cancelRequested = false;
  (int, int)? _progress;

  @override
  void dispose() {
    if (!_running) _source?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MScaffold(
      appBar: MAppBar(title: Text(context.l10n.export.importTitle)),
      body: ListView(
        padding: const .symmetric(horizontal: 8, vertical: 8),
        children: [_fileSection(), const SizedBox(height: 4), _specSection()],
      ),
      bottomBar: _actionBar(),
    );
  }

  Widget _fileSection() {
    final l10n = context.l10n;
    final theme = context.theme;
    final count = _source?.count;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        MListHeader(title: l10n.export.importSectionFile),
        MListGroup(
          color: theme.colors.fillSubtle,
          children: [
            MListTile(
              title: l10n.export.importPickFile,
              subtitle: _fileName ?? l10n.export.importNoFile,
              leading: const FileTypeIcon('MD'),
              trailing: Row(
                mainAxisSize: .min,
                children: [
                  if (_scanning)
                    Text(
                      l10n.export.importScanning,
                      style: theme.typography.bodySmall.textMuted,
                    )
                  else if (count != null)
                    Text(
                      l10n.export.importDetected(count: count),
                      style: theme.typography.bodySmall.textMuted,
                    ),
                  const Icon(LucideIcons.chevronRight),
                ],
              ),
              onTap: _running || _scanning ? null : _pickFile,
            ),
          ],
        ),
      ],
    );
  }

  Widget _specSection() {
    final l10n = context.l10n;
    final theme = context.theme;
    final body = theme.typography.bodyMedium.text;
    final mono = theme.typography.bodySmall.textMuted.copyWith(
      fontFamily: 'monospace',
      fontFamilyFallback: const ['Menlo', 'Courier New', 'monospace'],
      height: 1.5,
    );
    final lines = [
      l10n.export.importSpecEntries,
      l10n.export.importSpecAssets,
      l10n.export.importSpecFrontMatter,
      l10n.export.importSpecRoundTrip,
    ];
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        MListHeader(title: l10n.export.importSpec),
        MSurface(
          padding: const .fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: .stretch,
            children: [
              for (final (i, line) in lines.indexed) ...[
                if (i > 0) const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: .start,
                  children: [
                    Text('${i + 1}.', style: body),
                    const SizedBox(width: 6),
                    Expanded(child: Text(line, style: body)),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              Builder(
                builder: (context) {
                  final outer =
                      MuiRadius.of(context) ??
                      theme.containerBorderRadius(.group);
                  final codeRadius = BorderRadius.circular(
                    math.min(
                      theme.radii.sm,
                      MuiRadius.insideValue(outer.topLeft.x, 4),
                    ),
                  );
                  return Container(
                    width: double.infinity,
                    padding: const .symmetric(horizontal: 12, vertical: 10),
                    decoration: MuiShape.decoration(
                      color: theme.colors.fill,
                      borderRadius: codeRadius,
                    ),
                    child: Text(l10n.export.importSpecExample, style: mono),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    if (widget case DesktopMarkdownImportPage(filePaths: final paths?)
        when paths.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scan(paths.first, additional: paths.skip(1));
      });
    } else if (widget.filePath case final path?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scan(path);
      });
    }
  }

  Future<void> _pickFile() async {
    final file = await ref
        .read(filePickerProvider)
        .pickFile(allowedExtensions: ['zip', 'md']);
    if (file == null || !mounted) return;

    await _scan(file.path);
  }

  Future<void> _preview(MarkdownImportSource source, String path) async {}
  void _onEntry(MarkdownEntryOutcome outcome) {}
  Future<void> _scan(
    String path, {
    Iterable<String> additional = const [],
  }) async {
    if (_running || _scanning) return;
    final l10n = context.l10n;
    final previous = _source;
    setState(() {
      _scanning = true;
      _source = null;
      _fileName = p.basename(path);
    });
    MarkdownImportSource? opened;
    try {
      await previous?.dispose();
      final source = opened = await MarkdownImportSource.open(
        path,
        additional: additional,
      );
      if (mounted) await _preview(source, path);
      if (!mounted) {
        await source.dispose();
        return;
      }
      setState(() => _source = source);
      if (source.count == 0) toast.info(message: l10n.export.importEmpty);
    } catch (e) {
      await opened?.dispose();
      toast.error(message: l10n.export.importRunFailed(error: '$e'));
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Widget _actionBar() {
    final l10n = context.l10n;
    final count = _source?.count ?? 0;
    return SafeArea(
      minimum: const .fromLTRB(16, 8, 16, 12),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          if (_running && _progress != null) _progressBar(_progress!, l10n),
          SizedBox(
            height: 52,
            child: MButton(
              label: _running
                  ? l10n.common.cancel
                  : (count == 0
                        ? l10n.export.importPickFile
                        : l10n.export.importRunButton(count: count)),
              onPressed: _running
                  ? _cancelRun
                  : (count == 0 || _scanning ? null : _run),
              icon: _running
                  ? const MSpinner(size: MSpinner.sm)
                  : const Icon(LucideIcons.fileInput, size: 18),
            ),
          ),
        ],
      ),
    );
  }

  Widget _progressBar((int, int) progress, Translations l10n) {
    final (done, total) = progress;
    return Padding(
      padding: const .only(bottom: 10),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Text(
            l10n.export.importProgress(done: done, total: total),
            textAlign: .center,
            style: context.theme.typography.bodySmall.textMuted,
          ),
          const SizedBox(height: 6),
          MProgressBar(value: total == 0 ? null : done / total),
        ],
      ),
    );
  }

  void _cancelRun() => _cancelRequested = true;

  Future<void> _run() async {
    final l10n = context.l10n;
    final source = _source;
    if (source == null || _running) return;
    setState(() {
      _running = true;
      _cancelRequested = false;
      _progress = (0, source.count);
    });
    final finish = widget is DesktopMarkdownImportPage
        ? TransferScope.begin(
            context,
            .markdownImport,
            cancel: _cancelRun,
            progress: () =>
                _progress == null ? null : '${_progress!.$1} / ${source.count}',
          )
        : null;
    try {
      final importer = MarkdownImporter(
        diaries: ref.read(diaryRepositoryProvider),
        categories: ref.read(categoryRepositoryProvider),
        places: ref.read(placeRepositoryProvider),
        tags: ref.read(tagRepositoryProvider),
        media: AppImportMediaStore(ref.read(heifDecoderProvider)),
      );
      final report = await importer.run(
        source,
        isCancelled: () => _cancelRequested,
        onEntry: _onEntry,
        onProgress: (done, total) {
          _progress = (done, total);
          if (mounted) setState(() {});
        },
      );
      if (mounted) {
        await _report(report, l10n);
      } else {
        toast.info(message: _summary(report, l10n));
      }
    } catch (e) {
      toast.error(message: l10n.export.importRunFailed(error: '$e'));
    } finally {
      finish?.call();
      if (!mounted) await source.dispose();
      if (mounted) {
        setState(() {
          _running = false;
          _progress = null;
        });
      }
    }
  }

  String _summary(MarkdownImportReport report, Translations l10n) {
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

  Future<void> _report(MarkdownImportReport report, Translations l10n) async {
    final summary = _summary(report, l10n);
    if (report.cancelled || report.failed > 0) {
      toast.error(message: summary);
    } else {
      toast.success(message: summary);
    }
    if (report.missingMedia > 0 && mounted) {
      await MAlert.notice(
        context,
        title: l10n.export.importTitle,
        message: l10n.export.importMissingMedia(count: report.missingMedia),
      );
    }
    await _source?.dispose();
    if (mounted) {
      setState(() {
        _source = null;
        _fileName = null;
      });
    }
  }
}
