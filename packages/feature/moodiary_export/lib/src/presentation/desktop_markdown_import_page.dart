part of 'markdown_import_page.dart';

typedef MarkdownDropBuilder = Widget Function(
  Widget child,
  ValueChanged<List<String>> onFiles,
);

class DesktopMarkdownImportPage extends MarkdownImportPage {
  const DesktopMarkdownImportPage({
    super.key,
    super.filePath,
    this.filePaths,
    required this.dropBuilder,
  });
  final MarkdownDropBuilder dropBuilder;
  final List<String>? filePaths;
  @override
  ConsumerState<MarkdownImportPage> createState() =>
      _DesktopMarkdownImportPageState();
}

class _DesktopMarkdownImportPageState extends _MarkdownImportPageState {
  MarkdownImportReport? _result;
  final _entries = <MarkdownEntryOutcome>[];
  final _metadata = <MarkdownEntryMeta>[];
  String? _size;
  int? _mediaCount;

  @override
  Future<void> _preview(MarkdownImportSource source, String path) async {
    _metadata.clear();
    _entries.clear();
    _size = null;
    _mediaCount = null;
    try {
      if (source.count > 1 && p.extension(path).toLowerCase() != '.zip') {
        _fileName = source.entries
            .take(2)
            .map((entry) => entry.name)
            .join(' · ');
        var bytes = 0;
        for (final entry in source.entries) {
          bytes += await File(entry.path).length();
        }
        _size = desktopFileSize(bytes);
      } else {
        _size = desktopFileSize(await File(path).length());
      }
      final assets = Directory(p.join(source.root.path, 'assets'));
      _mediaCount = await assets.exists()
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
        _metadata.add(
          MarkdownFrontMatter.parse(utf8.decode(bytes, allowMalformed: true))
              .meta,
        );
      }
    } on FileSystemException {
      // The importer reports unreadable entries individually.
    }
  }

  @override
  void _onEntry(MarkdownEntryOutcome outcome) => _entries.add(outcome);

  @override
  Future<void> _report(MarkdownImportReport report, Translations l10n) async {
    final source = _source;
    _source = null;
    _fileName = null;
    _result = report;
    await source?.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final type = context.theme.typography;
    final source = _source;
    final report = _result;
    final ready = source != null && source.count > 0;
    final start = _running ? math.max(0, _entries.length - 3) : 0;
    return DesktopSettingsPage(
      title: report == null ? t.export.importTitle : t.export.importFinished,
      parents: [t.export.pageTitle],
      slivers: [
        if (report != null)
          ..._done(t, report)
        else if (!ready) ...[
          SliverToBoxAdapter(
            child: (widget as DesktopMarkdownImportPage).dropBuilder(
              Padding(
                padding: const .symmetric(horizontal: 8),
                child: IgnorePointer(
                  ignoring: _scanning,
                  child: MDropZone(
                    active: false,
                    onPick: _pickFile,
                    child: Column(
                      spacing: 8,
                      children: [
                        if (_scanning)
                          const MSpinner()
                        else
                          Icon(
                            LucideIcons.upload,
                            size: 32,
                            color: context.theme.colors.textMuted,
                          ),
                        Text(
                          _scanning
                              ? t.export.importScanning
                              : t.export.dropMarkdown,
                          textAlign: .center,
                          style: type.bodyMedium.emphasized.text,
                        ),
                        Text(
                          t.export.importMarkdownSubtitle,
                          textAlign: .center,
                          style: type.bodySmall.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              (paths) {
                if (paths.length > 1 &&
                    paths.every(
                      (path) => const {
                        '.md',
                        '.markdown',
                      }.contains(p.extension(path).toLowerCase()),
                    )) {
                  _scan(paths.first, additional: paths.skip(1));
                } else if (paths.length == 1 &&
                    const {
                      '.zip',
                      '.md',
                      '.markdown',
                    }.contains(p.extension(paths.single).toLowerCase())) {
                  _scan(paths.single);
                } else {
                  toast.info(message: t.export.importMarkdownSubtitle);
                }
              },
            ),
          ),
          SliverToBoxAdapter(
            child: MListGroup(
              children: [MListHeader(title: t.export.importSpec)],
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: .stretch,
                spacing: 8,
                children: [
                  for (final (index, line) in [
                    t.export.importSpecEntries,
                    t.export.importSpecAssets,
                    t.export.importSpecFrontMatter,
                    t.export.importSpecRoundTrip,
                  ].indexed)
                    Text(
                      '${index + 1}. $line',
                      style: type.bodySmall.textMuted,
                    ),
                  MSurface(
                    color: context.theme.colors.fillSubtle,
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      t.export.importExampleCompact,
                      style: type.bodySmall.text.copyWith(
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ] else ...[
          SliverOpacity(
            opacity: _running ? context.theme.states.disabledOpacity : 1,
            sliver: MSliverSettingGroup(
              first: true,
              title: t.desktop.selectedFile,
              children: [
                MListTile(
                  title: _fileName!,
                  subtitle: [
                    t.export.importDetected(count: source.count),
                    if (_mediaCount != null)
                      t.export.importMediaCount(count: _mediaCount!),
                    ?_size,
                  ].join(' · '),
                  trailing: _running
                      ? null
                      : MButton(
                          variant: .neutral,
                          label: t.export.importChange,
                          onPressed: _pickFile,
                        ),
                ),
              ],
            ),
          ),
          MSliverSettingGroup(
            showLeadingIcons: true,
            trailing: _running
                ? null
                : Text(
                    t.desktop.importPreviewHint(count: source.count),
                    style: type.bodySmall.textMuted,
                  ),
            title: _running ? t.desktop.importStatus : t.export.importPreview,
            children: [
              for (
                var i = start;
                i < math.min(source.count, _running ? _entries.length + 1 : 5);
                i++
              )
                _entry(t, source.entries[i], i),
            ],
          ),
        ],
      ],
      footer: DesktopExportFooter(
        summary: report != null
            ? null
            : _running
            ? _progressBar(_progress!, t)
            : Text(
                ready
                    ? t.desktop.importReady(count: source.count)
                    : t.export.importNoFile,
                style: type.bodySmall.textMuted,
              ),
        actions: [
          if (report != null) ...[
            MButton(
              variant: .neutral,
              label: t.export.importMore,
              onPressed: () => setState(() => _result = null),
            ),
            MButton(
              label: t.desktop.done,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ] else if (_running)
            MButton(
              variant: .neutral,
              label: t.common.cancel,
              onPressed: _cancelRequested ? null : () => setState(_cancelRun),
            )
          else if (ready)
            MButton(
              icon: const Icon(LucideIcons.download, size: 16),
              label: t.export.importRunButton(count: source.count),
              onPressed: () {
                _entries.clear();
                _run();
              },
            )
          else
            MButton(
              label: t.export.importPickFile,
              onPressed: _scanning ? null : _pickFile,
            ),
        ],
      ),
    );
  }

  Widget _entry(Translations t, MarkdownEntryFile entry, int index) {
    final meta = _metadata.elementAtOrNull(index);
    final detail = meta == null
        ? ''
        : [
            ?meta.category,
            ?meta.mood?.labelOf(t),
            ?meta.position?.name,
            ...meta.tags,
            if (meta.time == null &&
                MarkdownFrontMatter.dateFromFileName(entry.name) != null)
              t.export.importDateFromFile,
          ].join(' · ');
    final label = _running
        ? switch (_entries.elementAtOrNull(index)) {
            .processed => t.export.importProcessed,
            .skipped => t.export.importSkipped,
            .failed => t.export.importErrors,
            null => index == _entries.length ? t.export.importing : '',
          }
        : meta == null
        ? ''
        : identical(meta, MarkdownEntryMeta.empty)
        ? t.export.plainMarkdown
        : t.export.frontMatter;
    final colors = context.theme.colors;
    final outcome = _entries.elementAtOrNull(index);
    final success = _running
        ? outcome == .processed
        : meta != null && !identical(meta, MarkdownEntryMeta.empty);
    return MListTile(
      leading: !_running
          ? null
          : switch (outcome) {
              .processed => Icon(
                LucideIcons.check,
                size: 16,
                color: colors.success.text,
              ),
              .skipped => const Icon(LucideIcons.circleMinus, size: 16),
              .failed => Icon(
                LucideIcons.circleAlert,
                size: 16,
                color: colors.danger.text,
              ),
              null => const MSpinner(size: 16),
            },
      title: entry.name,
      subtitle: _running || detail.isEmpty ? null : detail,
      trailing: Text(
        label,
        style: context.theme.typography.bodySmall.withColor(
          success
              ? colors.success.text
              : outcome == .failed
              ? colors.danger.text
              : colors.textMuted,
        ),
      ),
    );
  }

  @override
  Widget _progressBar((int, int) progress, Translations t) {
    final (done, total) = progress;
    return Row(
      spacing: 16,
      children: [
        Text(
          t.export.importProgress(done: done, total: total),
          style: context.theme.typography.bodyMedium.emphasized.text,
        ),
        Expanded(child: MProgressBar(value: total == 0 ? null : done / total)),
      ],
    );
  }

  List<Widget> _done(Translations t, MarkdownImportReport report) {
    final type = context.theme.typography;
    final colors = context.theme.colors;
    final complete = !report.cancelled && report.failed == 0;
    final base = t.export.importSummary(
      diary: report.diaries,
      category: report.categories,
      place: report.places,
    );
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const .symmetric(horizontal: 8),
          child: Column(
            crossAxisAlignment: .stretch,
            spacing: 16,
            children: [
              Column(
                crossAxisAlignment: .stretch,
                spacing: 4,
                children: [
                  if (complete)
                    Row(
                      spacing: 6,
                      children: [
                        Expanded(
                          child: Text(
                            t.desktop.importSuccess(count: report.diaries),
                            style: type.titleMedium.emphasized.text,
                          ),
                        ),
                        Icon(
                          LucideIcons.check,
                          size: 16,
                          color: colors.success.text,
                        ),
                        Text(
                          t.desktop.done,
                          style: type.bodySmall.withColor(colors.success.text),
                        ),
                      ],
                    ),
                  Text(
                    complete
                        ? report.skipped == 0
                              ? base
                              : t.export.importSummarySkipped(
                                  base: base,
                                  skipped: report.skipped,
                                )
                        : _summary(report, t),
                    style: complete
                        ? type.bodySmall.textMuted
                        : type.bodyMedium.dangerText,
                  ),
                ],
              ),
              Row(
                crossAxisAlignment: .start,
                children: [
                  for (final (name, count, color) in [
                    (
                      t.export.importDiaries,
                      report.diaries,
                      colors.success.text,
                    ),
                    (t.export.importCategories, report.categories, colors.text),
                    (t.export.importPlaces, report.places, colors.text),
                    (t.export.importSkipped, report.skipped, colors.textMuted),
                  ])
                    Expanded(
                      child: Column(
                        crossAxisAlignment: .start,
                        spacing: 4,
                        children: [
                          Text(name, style: type.bodySmall.textMuted),
                          Text(
                            '$count',
                            style: type.headlineSmall.emphasized.withColor(
                              color,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const MListDivider(indent: 0),
              if (report.missingMedia > 0)
                Row(
                  spacing: 8,
                  children: [
                    Icon(
                      LucideIcons.triangleAlert,
                      size: 16,
                      color: colors.warning.text,
                    ),
                    Expanded(
                      child: Text(
                        t.export.importMissingMedia(count: report.missingMedia),
                        style: type.bodySmall.withColor(colors.warning.text),
                      ),
                    ),
                  ],
                ),
              if (report.diaries > 0)
                Text(t.desktop.importIndex, style: type.bodySmall.textMuted),
            ],
          ),
        ),
      ),
    ];
  }
}
