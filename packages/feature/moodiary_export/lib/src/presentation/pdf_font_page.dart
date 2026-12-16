import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/desktop.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_theme/moodiary_theme.dart';
import 'package:path/path.dart' as p;

part 'desktop_pdf_font_page.dart';

class PdfFontPage extends ConsumerStatefulWidget {
  final String selected;
  final Future<List<Font>> Function() loadFonts;

  const PdfFontPage({
    super.key,
    required this.selected,
    this.loadFonts = scanDiskFonts,
  });

  @override
  ConsumerState<PdfFontPage> createState() => _PdfFontPageState();
}

class _PdfFontPageState extends ConsumerState<PdfFontPage> {
  List<Font> _fonts = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final fonts = await widget.loadFonts();
    if (widget is DesktopPdfFontPage) {
      for (final font in fonts) {
        if (font.fontFileName.toLowerCase().endsWith('.ttf')) {
          await FontManager.loadFont(
            fontName: font.fontFamily,
            fontPath: AppFiles.getRealPath('font', font.fontFileName),
          );
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _fonts = fonts;
      _loading = false;
    });
  }

  Future<void> _import() async {
    final l10n = context.l10n;
    final picked = await FontManager.pickFont(ref.read(filePickerProvider));
    if (picked == null || !mounted) return;

    final task = MBlockingTask.run(context, label: l10n.export.importingFont);
    try {
      String? fileName;
      try {
        final name = await FontManager.getFontName(filePath: picked.path);
        if (name != null) {
          fileName = '$name${p.extension(picked.path)}';
          await picked.saveTo(AppFiles.getRealPath('font', fileName));
        }
      } finally {
        await task.done();
      }
      if (fileName == null) {
        toast.error(message: l10n.export.fontNameUnreadable);
        return;
      }
      await _load();
      if (mounted) Navigator.of(context).pop(fileName);
    } catch (e) {
      toast.error(message: l10n.export.importFailed(error: '$e'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return MScaffold(
      appBar: MAppBar(title: Text(l10n.export.pdfFontPageTitle)),
      body: _loading
          ? const MSpinner.page()
          : ListView(
              padding: const .symmetric(horizontal: 8, vertical: 8),
              children: [
                if (_fonts.isEmpty) _empty(),
                if (_fonts.isNotEmpty)
                  Column(
                    crossAxisAlignment: .stretch,
                    children: [
                      MListHeader(title: l10n.export.importedFonts),
                      MSurface(
                        child: Column(
                          children: [for (final font in _fonts) _tile(font)],
                        ),
                      ),
                    ],
                  ),
                Padding(
                  padding: const .only(top: 16),
                  child: MButton(
                    variant: .outlined,
                    expand: true,
                    size: .lg,
                    label: l10n.export.importFont,
                    onPressed: _import,
                    icon: const Icon(LucideIcons.fileUp),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _empty() {
    final l10n = context.l10n;
    final theme = context.theme;
    return MSurface.outlined(
      padding: const .symmetric(horizontal: 20, vertical: 24),
      child: Column(
        children: [
          Icon(LucideIcons.type, size: 30, color: theme.colors.textMuted),
          const SizedBox(height: 10),
          Text(
            l10n.export.noPdfFontTitle,
            style: theme.typography.titleSmall.text,
          ),
          const SizedBox(height: 6),
          Text(
            l10n.export.noPdfFontMessage,
            textAlign: .center,
            style: theme.typography.bodySmall.textMuted,
          ),
        ],
      ),
    );
  }

  Widget _tile(Font font) {
    final selected = font.fontFileName == widget.selected;
    void selectFont() => Navigator.of(context).pop(font.fontFileName);

    return Semantics(
      container: true,
      excludeSemantics: true,
      label: font.fontFamily,
      selected: selected,
      button: true,
      onTap: selectFont,
      child: MListTile(
        leading: const Icon(LucideIcons.type),
        title: font.fontFamily,
        selected: selected,
        trailing: selected ? const Icon(LucideIcons.check) : null,
        onTap: selectFont,
      ),
    );
  }
}
