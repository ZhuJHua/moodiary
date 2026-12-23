library;

import 'dart:convert';

import 'package:moodiary_router/moodiary_router.dart';

import 'src/presentation/export/desktop_export_files.dart';
import 'src/presentation/export/desktop_export_page.dart';
import 'src/presentation/export/mobile_export_page.dart';
import 'src/presentation/format/desktop_format_export_page.dart';
import 'src/presentation/format/mobile_format_export_page.dart';
import 'src/presentation/image/mobile_image_export_page.dart';
import 'src/presentation/markdown_import/desktop_markdown_import_page.dart';
import 'src/presentation/markdown_import/mobile_markdown_import_page.dart';

export 'src/data/export_doc.dart' hide formatExportWeather;
export 'src/data/export_options.dart';
export 'src/data/export_scope.dart';
export 'src/data/export_service.dart';
export 'src/data/image_composer.dart';
export 'src/data/import/import_media_stage.dart';
export 'src/data/import/import_source.dart';
export 'src/data/import/markdown_front_matter.dart';
export 'src/data/import/markdown_importer.dart';
export 'src/data/markdown_writer.dart';
export 'src/data/tiptap_to_ir.dart';
export 'src/presentation/backup/restore_backup.dart';
export 'src/presentation/export/desktop_export_files.dart';
export 'src/presentation/import/desktop_import_drop_preview.dart';
export 'src/presentation/share/desktop_diary_export_sheet.dart';
export 'src/presentation/share/desktop_diary_share.dart';
export 'src/presentation/share/mobile_diary_share_sheet.dart';

List<RouteBase> desktopExportRoutes({required DesktopExportFiles files}) => [
  moodiaryRoute(
    path: ExportRoute.path,
    builder: (_, _) => DesktopExportPage(files: files),
  ),
  moodiaryRoute(
    path: ExportFormatRoute.path,
    builder: (_, state) => DesktopFormatExportPage(
      format: .byId(state.params['format'] as String),
      files: files,
    ),
  ),
  moodiaryRoute(
    path: ImportMarkdownRoute.path,
    builder: (_, state) => DesktopMarkdownImportPage(
      filePath: state.params['file_path'] as String?,
      filePaths: switch (state.params['file_paths']) {
        final String encoded => (jsonDecode(encoded) as List).cast<String>(),
        _ => null,
      },
    ),
  ),
];

List<RouteBase> exportRoutes() => [
  moodiaryRoute(
    path: ExportRoute.path,
    builder: (_, _) => const MobileExportPage(),
  ),
  moodiaryRoute(
    path: ShareRoute.path,
    builder: (_, state) => MobileImageExportPage.fromRoute(state),
  ),
  moodiaryRoute(
    path: ImportMarkdownRoute.path,
    builder: (_, state) => MobileMarkdownImportPage.fromRoute(state),
  ),
  moodiaryRoute(
    path: ExportFormatRoute.path,
    builder: (_, state) => MobileFormatExportPage.fromRoute(state),
  ),
];
