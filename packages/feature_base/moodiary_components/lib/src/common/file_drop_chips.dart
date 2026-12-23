import 'dart:io';

import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';
import 'package:path/path.dart' as p;

enum DropKind {
  image(LucideIcons.image),
  audio(LucideIcons.mic),
  video(LucideIcons.video),
  attachment(LucideIcons.file),
  backup(LucideIcons.archive),
  markdown(LucideIcons.fileText);

  const DropKind(this.icon);
  final IconData icon;

  static DropKind of(String path) {
    if (FileExtensions.isImage(path)) return .image;
    if (FileExtensions.isVideo(path)) return .video;
    if (FileExtensions.isAudio(path)) return .audio;
    if (FileExtensions.isZip(path)) return .backup;
    if (FileExtensions.isMarkdown(path)) return .markdown;
    return .attachment;
  }

  static bool editorFiles(List<String> paths) =>
      paths.every((path) => !const {backup, markdown}.contains(of(path)));

  static bool canImport(List<String> paths) =>
      paths.isNotEmpty &&
      (paths.length == 1 && of(paths.first) == backup ||
          paths.every((path) => of(path) == markdown));
}

class FileDropChips extends StatelessWidget {
  const FileDropChips(this.paths, {super.key});
  final List<String> paths;
  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final type = theme.typography;
    final limit = paths.length > 3 ? 2 : 3;
    Widget pill(Widget child) => DecoratedBox(
      decoration: ShapeDecoration(
        color: theme.colors.fill,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: child,
      ),
    );
    return Row(
      mainAxisSize: .min,
      spacing: 6,
      children: [
        for (final path in paths.take(limit))
          Flexible(
            child: pill(
              Row(
                mainAxisSize: .min,
                spacing: 5,
                children: [
                  Icon(
                    DropKind.of(path).icon,
                    size: 12,
                    color: theme.colors.textMuted,
                  ),
                  Flexible(
                    child: Text(
                      p.basename(path),
                      maxLines: 1,
                      overflow: .ellipsis,
                      style: type.bodySmall.text,
                    ),
                  ),
                  if (const {
                    '.heic',
                    '.heif',
                  }.contains(p.extension(path).toLowerCase()))
                    Flexible(
                      child: Text(
                        '→ JPG',
                        maxLines: 1,
                        overflow: .ellipsis,
                        style: type.bodySmall.textMuted,
                      ),
                    ),
                  if (DropKind.of(path) == .backup)
                    _BackupSize(key: ValueKey(path), path: path),
                ],
              ),
            ),
          ),
        if (paths.length > limit)
          pill(
            Text(
              context.l10n.common.dropMore(count: paths.length - limit),
              style: type.bodySmall.textMuted,
            ),
          ),
      ],
    );
  }
}

class _BackupSize extends StatefulWidget {
  const _BackupSize({super.key, required this.path});
  final String path;
  @override
  State<_BackupSize> createState() => _BackupSizeState();
}

class _BackupSizeState extends State<_BackupSize> {
  late final stat = FileStat.stat(widget.path);
  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: stat,
    builder: (context, result) {
      final file = result.data;
      if (file == null || file.type != FileSystemEntityType.file) {
        return const SizedBox.shrink();
      }
      final units = AppFiles.bytesToUnits(file.size);
      return Text(
        '${units['size']} ${units['unit']}',
        style: context.theme.typography.bodySmall.textMuted.tabular,
      );
    },
  );
}
