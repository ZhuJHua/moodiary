part of 'export_page.dart';

class DesktopExportPage extends StatelessWidget {
  const DesktopExportPage({super.key, required this.files});
  final DesktopExportFiles files;
  @override
  Widget build(BuildContext context) => DesktopSettingsPage(
    title: context.l10n.export.pageTitle,
    slivers: [
      const _ExportSection(desktop: true),
      const _MarkdownImportSection(),
      _BackupSection(files: files),
    ],
  );
}
