part of 'markdown_import_page.dart';

typedef MarkdownDropBuilder = Widget Function(
  Widget child,
  ValueChanged<List<String>> onFiles,
);

class DesktopMarkdownImportPage extends MarkdownImportPage {
  const DesktopMarkdownImportPage({
    super.key,
    super.filePath,
    required this.dropBuilder,
  });
  final MarkdownDropBuilder dropBuilder;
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
      _size = desktopFileSize(await File(path).length());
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
              MInkWell(
                onTap: _scanning ? null : _pickFile,
                borderRadius: context.theme.containerBorderRadius(.group),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    spacing: 8,
                    children: [
                      if (_scanning)
                        const MSpinner()
                      else
                        Icon(
                          LucideIcons.fileUp,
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
                        t.export.importSpecRoundTrip,
                        textAlign: .center,
                        style: type.bodySmall.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
              (paths) {
                if (paths.length == 1 &&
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
          SliverToBoxAdapter(child: MListHeader(title: t.export.importSpec)),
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
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      t.export.importExampleCompact,
                      style: type.bodySmall.text.copyWith(
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ] else ...[
          MSliverSettingGroup(
            first: true,
            title: t.export.importSectionFile,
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
                        variant: .tonal,
                        label: t.export.importChange,
                        onPressed: _pickFile,
                      ),
              ),
            ],
          ),
          MSliverSettingGroup(
            title: _running ? t.export.importing : t.export.importPreview,
            children: [
              for (var i = start; i < math.min(source.count, start + 5); i++)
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
                ready ? t.export.importHint : t.export.importNoFile,
                style: type.bodySmall.textMuted,
              ),
        actions: [
          if (report != null) ...[
            MButton(
              variant: .tonal,
              label: t.export.importMore,
              onPressed: () => setState(() => _result = null),
            ),
            MButton(
              label: t.desktop.done,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ] else if (_running)
            MButton(
              variant: .tonal,
              label: t.common.cancel,
              onPressed: _cancelRequested ? null : () => setState(_cancelRun),
            )
          else if (ready)
            MButton(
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
    return MListTile(
      title: entry.name,
      subtitle: detail.isEmpty ? null : detail,
      trailing: Text(
        label,
        style: context.theme.typography.bodySmall.textMuted,
      ),
    );
  }

  List<Widget> _done(Translations t, MarkdownImportReport report) {
    final type = context.theme.typography;
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            _summary(report, t),
            style: type.titleMedium.emphasized.text,
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 24),
          child: Row(
            crossAxisAlignment: .start,
            children: [
              for (final (name, count) in [
                (t.export.importDiaries, report.diaries),
                (t.export.importCategories, report.categories),
                (t.export.importPlaces, report.places),
                (t.export.importSkipped, report.skipped),
              ])
                Expanded(
                  child: Column(
                    crossAxisAlignment: .start,
                    spacing: 8,
                    children: [
                      Text('$count', style: type.headlineSmall.emphasized.text),
                      Text(name, style: type.bodySmall.textMuted),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      if (report.missingMedia > 0)
        SliverToBoxAdapter(
          child: MCallout(
            level: .warning,
            message: t.export.importMissingMedia(count: report.missingMedia),
          ),
        ),
    ];
  }
}
