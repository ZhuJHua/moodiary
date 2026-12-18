library;

import 'dart:convert';

import 'package:moodiary_router/moodiary_router.dart';

import 'src/presentation/desktop_files.dart';
import 'src/presentation/export_page.dart';
import 'src/presentation/format_export_page.dart';
import 'src/presentation/image_export_page.dart';
import 'src/presentation/markdown_import_page.dart';

export 'src/data/export_doc.dart';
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
export 'src/presentation/desktop_diary_export.dart';
export 'src/presentation/desktop_files.dart';
export 'src/presentation/restore_backup.dart';
export 'src/presentation/share_sheet.dart';

List<RouteBase> desktopExportRoutes({
  required DesktopExportFiles files,
  required MarkdownDropBuilder dropBuilder,
}) => [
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
      dropBuilder: dropBuilder,
    ),
  ),
];

List<RouteBase> exportRoutes() => [
  moodiaryRoute(path: ExportRoute.path, builder: (_, _) => const ExportPage()),
  // 路径不能改：app_lock_observer 里按字面量放行它。
  moodiaryRoute(
    path: ShareRoute.path,
    builder: (_, state) => ImageExportPage.fromRoute(state),
  ),
  moodiaryRoute(
    path: ImportMarkdownRoute.path,
    builder: (_, state) => MarkdownImportPage.fromRoute(state),
  ),
  moodiaryRoute(
    path: ExportFormatRoute.path,
    builder: (_, state) => FormatExportPage.fromRoute(state),
  ),
];
