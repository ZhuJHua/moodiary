part of 'pdf_font_page.dart';

class DesktopPdfFontPage extends PdfFontPage {
  const DesktopPdfFontPage({
    super.key,
    required super.selected,
    super.loadFonts,
    this.standalone = false,
  });
  final bool standalone;
  @override
  ConsumerState<PdfFontPage> createState() => _DesktopPdfFontPageState();
}

class _DesktopPdfFontPageState extends _PdfFontPageState {
  bool _importing = false;
  @override
  Future<void> _import() async {
    setState(() => _importing = true);
    try {
      final error = await ref
          .read(fontControllerProvider.notifier)
          .addFont(ttfOnly: true);
      if (error == null || !mounted) return;
      if (error.isNotEmpty) {
        toast.error(message: error);
        return;
      }
      await _load();
    } catch (error) {
      toast.error(message: l10n.export.importFailed(error: '$error'));
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(fontControllerProvider);
    final t = context.l10n;
    final fonts = _fonts.where(
      (f) => f.fontFileName.toLowerCase().endsWith('.ttf'),
    );
    final selected =
        fonts.where((f) => f.fontFileName == widget.selected).firstOrNull ??
        fonts.firstOrNull;
    final type = context.theme.typography;
    return DesktopSettingsPage(
      title: t.export.pdfFontPageTitle,
      parents: (widget as DesktopPdfFontPage).standalone
          ? const []
          : [t.export.pageTitle, t.export.titlePdf],
      action: MButton(
        variant: .tonal,
        label: t.export.importFont,
        icon: const Icon(LucideIcons.fileUp, size: 16),
        busy: _importing,
        onPressed: _loading || library.isLoading || _importing ? null : _import,
      ),
      slivers: [
        if (_loading)
          const SliverToBoxAdapter(child: Center(child: MSpinner()))
        else if (selected == null)
          SliverToBoxAdapter(
            child: MEmptyState(
              icon: LucideIcons.type,
              title: t.export.noPdfFontTitle,
              description: t.export.noPdfFontMessage,
            ),
          )
        else ...[
          MSliverSettingGroup(
            first: true,
            title: t.export.importedFonts,
            trailing: Text(
              t.export.fontSupport,
              style: type.bodySmall.textMuted,
            ),
            children: [
              for (final font in fonts)
                MListTile(
                  titleWidget: Text(
                    font.fontFamily,
                    style: type.bodyMedium.text.copyWith(
                      fontFamily: font.fontFamily,
                    ),
                  ),
                  trailing: widget.selected == font.fontFileName
                      ? Icon(
                          LucideIcons.check,
                          color: context.theme.colors.accentText,
                        )
                      : null,
                  onTap: () => Navigator.of(context).pop(font.fontFileName),
                ),
            ],
          ),
          SliverToBoxAdapter(
            child: MListHeader(
              title: t.app.fontPreview,
              trailing: Text(
                selected.fontFamily,
                style: type.bodySmall.textMuted,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                t.desktop.fontSample,
                style: type.bodyLarge.text.copyWith(
                  fontFamily: selected.fontFamily,
                  height: 1.6,
                ),
              ),
            ),
          ),
        ],
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
            child: Text(
              t.export.fontManagement,
              style: type.bodySmall.textMuted,
            ),
          ),
        ),
      ],
    );
  }
}
