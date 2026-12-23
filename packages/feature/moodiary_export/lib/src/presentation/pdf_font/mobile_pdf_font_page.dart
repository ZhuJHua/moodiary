import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_theme/moodiary_theme.dart';

import 'pdf_font_controller.dart';

class MobilePdfFontPage extends ConsumerStatefulWidget {
  final String selected;
  final Future<List<Font>> Function() loadFonts;

  const MobilePdfFontPage({
    super.key,
    required this.selected,
    this.loadFonts = scanDiskFonts,
  });

  @override
  ConsumerState<MobilePdfFontPage> createState() => _MobilePdfFontPageState();
}

class _MobilePdfFontPageState extends ConsumerState<MobilePdfFontPage> {
  late final controller = PdfFontController(widget.loadFonts)
    ..load()
    ..addListener(_refresh);

  void _refresh() => setState(() {});

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    final l10n = context.l10n;
    final picked = await FontManager.pickFont(ref.read(filePickerProvider));
    if (picked == null || !mounted) return;

    final task = MBlockingTask.run(context, label: l10n.export.importingFont);
    try {
      String? fileName;
      try {
        fileName = await controller.importFont(picked);
      } finally {
        await task.done();
      }
      if (fileName == null) {
        toast.error(message: l10n.export.fontNameUnreadable);
        return;
      }
      await controller.load();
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
      body: controller.loading
          ? const MSpinner.page()
          : ListView(
              padding: const .symmetric(horizontal: 8, vertical: 8),
              children: [
                if (controller.fonts.isEmpty) _empty(),
                if (controller.fonts.isNotEmpty)
                  Column(
                    crossAxisAlignment: .stretch,
                    children: [
                      MListHeader(title: l10n.export.importedFonts),
                      MSurface(
                        child: Column(
                          children: [
                            for (final font in controller.fonts) _tile(font),
                          ],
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
