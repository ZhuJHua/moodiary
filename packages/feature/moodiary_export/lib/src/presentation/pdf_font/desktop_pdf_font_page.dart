import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';

import 'pdf_font_controller.dart';

class DesktopPdfFontPage extends ConsumerStatefulWidget {
  const DesktopPdfFontPage({
    super.key,
    required this.selected,
    this.loadFonts = scanDiskFonts,
    this.standalone = false,
  });
  final String selected;
  final Future<List<Font>> Function() loadFonts;
  final bool standalone;

  @override
  ConsumerState<DesktopPdfFontPage> createState() => _DesktopPdfFontPageState();
}

class _DesktopPdfFontPageState extends ConsumerState<DesktopPdfFontPage> {
  late final controller = PdfFontController(widget.loadFonts, preview: true)
    ..load()
    ..addListener(_refresh);

  void _refresh() => setState(() {});

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  bool _importing = false;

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
      await controller.load();
    } catch (error) {
      toast.error(message: l10n.export.importFailed(error: '$error'));
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(fontControllerProvider);
    final fonts = controller.fonts.where(
      (f) => f.fontFileName.toLowerCase().endsWith('.ttf'),
    );
    final selected =
        fonts.where((f) => f.fontFileName == widget.selected).firstOrNull ??
        fonts.firstOrNull;
    final type = context.theme.typography;
    return DesktopSettingsPage(
      title: context.l10n.export.pdfFontPageTitle,
      parents: widget.standalone
          ? const []
          : [context.l10n.export.pageTitle, context.l10n.export.titlePdf],
      action: MButton(
        variant: .tonal,
        label: context.l10n.export.importFont,
        icon: const Icon(LucideIcons.fileUp, size: 16),
        busy: _importing,
        onPressed: controller.loading || library.isLoading || _importing
            ? null
            : _import,
      ),
      slivers: [
        if (controller.loading)
          const SliverToBoxAdapter(child: Center(child: MSpinner()))
        else if (selected == null)
          SliverToBoxAdapter(
            child: MEmptyState(
              icon: LucideIcons.type,
              title: context.l10n.export.noPdfFontTitle,
              description: context.l10n.export.noPdfFontMessage,
            ),
          )
        else ...[
          MSliverSettingGroup(
            first: true,
            title: context.l10n.export.importedFonts,
            trailing: Text(
              context.l10n.export.fontSupport,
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
          MSliverSettingGroup(
            title: context.l10n.app.fontPreview,
            trailing: Text(
              selected.fontFamily,
              style: type.bodySmall.textMuted,
            ),
            children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  context.l10n.app.fontSample,
                  style: type.bodyLarge.text.copyWith(
                    fontFamily: selected.fontFamily,
                    height: 1.6,
                  ),
                ),
              ),
            ],
          ),
        ],
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
            child: Text(
              context.l10n.export.fontManagement,
              style: type.bodySmall.textMuted,
            ),
          ),
        ),
      ],
    );
  }
}
