part of 'format_export_page.dart';

class DesktopFormatExportPage extends FormatExportPage {
  const DesktopFormatExportPage({
    super.key,
    required super.format,
    required this.files,
  });
  final DesktopExportFiles files;
  @override
  ConsumerState<FormatExportPage> createState() =>
      _DesktopFormatExportPageState();
}

class _DesktopFormatExportPageState extends _FormatExportPageState {
  @override
  void dispose() {
    _cancelRun();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final count = _scopeCount;
    final blocked = _pdfBlockedReason();
    return DesktopSettingsPage(
      title: _titleOf(t),
      parents: [t.export.pageTitle],
      slivers: [
        SliverIgnorePointer(
          ignoring: _running,
          sliver: SliverMainAxisGroup(
            slivers: [
              _scopeSection(desktop: true),
              _contentSection(),
              if (_isImage) _imageSection(),
              if (widget.format == .docx || widget.format == .pdf)
                _layoutSection(),
            ],
          ),
        ),
      ],
      footer: DesktopExportFooter(
        summary: _running && _progress != null
            ? _progressBar(_progress!, t)
            : blocked == null
            ? null
            : Text(
                blocked,
                style: context.theme.typography.bodySmall.textMuted,
              ),
        actions: [
          if (_running)
            MButton(
              variant: .tonal,
              label: t.common.cancel,
              onPressed: _cancelRun,
            )
          else ...[
            if (_isImage)
              MButton(
                variant: .tonal,
                label: t.export.previewSample,
                onPressed: count == null || count == 0
                    ? null
                    : () => Navigator.of(context).push(
                        MPageRoute<void>(
                          builder: (_) => DesktopImageExportPage.sample(
                            scope: _scope,
                            files: (widget as DesktopFormatExportPage).files,
                          ),
                        ),
                      ),
              ),
            MButton(
              label: count == null
                  ? t.export.counting
                  : count == 0
                  ? t.export.scopeEmpty
                  : t.export.runButton(count: count),
              onPressed: count == null || count == 0 || blocked != null
                  ? null
                  : _run,
            ),
          ],
        ],
      ),
    );
  }
}
