import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_theme/moodiary_theme.dart';
import 'package:mui/mui.dart';
import 'package:path/path.dart' as p;

class PdfFontPage extends ConsumerStatefulWidget {
  final String selected;

  const PdfFontPage({super.key, required this.selected});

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
    final fonts = await scanDiskFonts();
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
    final theme = context.theme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.export.pdfFontPageTitle)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const .symmetric(horizontal: 8, vertical: 8),
              children: [
                if (_fonts.isEmpty) _empty(),
                if (_fonts.isNotEmpty)
                  Column(
                    crossAxisAlignment: .stretch,
                    children: [
                      SettingTitleTile(title: l10n.export.importedFonts),
                      Card.filled(
                        color: theme.colors.surfaceContainerLow,
                        margin: .zero,
                        child: Column(
                          children: [for (final font in _fonts) _tile(font)],
                        ),
                      ),
                    ],
                  ),
                Padding(
                  padding: const .only(top: 16),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const .fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: .circular(14),
                      ),
                    ),
                    onPressed: _import,
                    icon: const Icon(LucideIcons.fileUp),
                    label: Text(l10n.export.importFont),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _empty() {
    final l10n = context.l10n;
    final theme = context.theme;
    return Container(
      padding: const .symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: theme.colors.surfaceContainerLow,
        borderRadius: .circular(16),
        border: .all(color: theme.colors.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(LucideIcons.type, size: 30, color: theme.colors.primary),
          const SizedBox(height: 10),
          Text(
            l10n.export.noPdfFontTitle,
            style: theme.typography.titleSmall.onSurface,
          ),
          const SizedBox(height: 6),
          Text(
            l10n.export.noPdfFontMessage,
            textAlign: .center,
            style: theme.typography.bodySmall.onSurfaceVariant,
          ),
        ],
      ),
    );
  }

  Widget _tile(Font font) {
    final theme = context.theme;
    return ListTile(
      leading: const Icon(LucideIcons.type),
      title: Text(font.fontFamily),
      trailing: font.fontFileName == widget.selected
          ? Icon(LucideIcons.check, color: theme.colors.primary)
          : null,
      onTap: () => Navigator.of(context).pop(font.fontFileName),
    );
  }
}
