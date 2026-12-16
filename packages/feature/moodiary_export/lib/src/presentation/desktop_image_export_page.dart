part of 'image_export_page.dart';

class DesktopImageExportPage extends ImageExportPage {
  const DesktopImageExportPage.sample({
    super.key,
    required super.scope,
    required this.files,
  }) : super.sample();
  final DesktopExportFiles files;
  @override
  ConsumerState<ImageExportPage> createState() =>
      _DesktopImageExportPageState();
}

class _DesktopImageExportPageState extends _ImageExportPageState {
  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return DesktopSettingsPage(
      title: t.share.previewSampleTitle,
      parents: [t.export.pageTitle, t.export.titleImage],
      action: MIconButton(
        onPressed: _busy ? null : _toggleBrightness,
        tooltip: t.export.imageBrightness,
        icon: Icon(
          _effectiveBrightness == Brightness.dark
              ? LucideIcons.sun
              : LucideIcons.moon,
        ),
      ),
      slivers: [SliverFillRemaining(child: _body(t))],
      footer: DesktopExportFooter(
        actions: [
          MButton(
            label: t.common.save,
            busy: _busy,
            onPressed: _bands.isEmpty ? null : _saveToAlbum,
          ),
        ],
      ),
    );
  }
}
