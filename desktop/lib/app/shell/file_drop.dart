import 'dart:io';

import 'package:moodiary_export/moodiary_export.dart';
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
    final ext = p.extension(path).toLowerCase();
    if (ext.isEmpty) return .attachment;
    final suffix = ext.substring(1);
    if (NativeFilePicker.imageExtensions.contains(suffix)) return .image;
    if (NativeFilePicker.videoExtensions.contains(suffix)) return .video;
    return switch (ext) {
      '.zip' => .backup,
      '.md' || '.markdown' => .markdown,
      '.mp3' ||
      '.wav' ||
      '.aac' ||
      '.m4a' ||
      '.flac' ||
      '.aiff' ||
      '.aif' ||
      '.opus' ||
      '.ogg' ||
      '.oga' ||
      '.caf' ||
      '.amr' => .audio,
      _ => .attachment,
    };
  }

  static bool editorFiles(List<String> paths) =>
      paths.every((path) => !const {backup, markdown}.contains(of(path)));

  static bool canImport(List<String> paths) =>
      paths.isNotEmpty &&
      (paths.length == 1 && of(paths.first) == backup ||
          paths.every((path) => of(path) == markdown));
}

class _FileChips extends StatelessWidget {
  const _FileChips(this.paths);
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
              context.l10n.desktop.dropMore(count: paths.length - limit),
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
      return Text(
        desktopFileSize(file.size),
        style: context.theme.typography.bodySmall.textMuted.tabular,
      );
    },
  );
}

Widget importDropPreview(
  BuildContext context,
  Offset position,
  List<String> paths,
) {
  final t = context.l10n;
  if (DropKind.editorFiles(paths)) {
    return Align(
      alignment: const Alignment(0, .82),
      child: MSurface.floating(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Text(
          t.desktop.dropToEditor,
          style: context.theme.typography.bodyMedium.text,
        ),
      ),
    );
  }
  if (!DropKind.canImport(paths)) return const SizedBox.shrink();
  final theme = context.theme;
  final type = theme.typography;
  final backup = DropKind.of(paths.first) == .backup;
  return MDropZone.overlay(
    active: true,
    child: SizedBox(
      width: 508,
      child: MSurface.floating(
        radius: theme.containerRadius(.modal),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
        child: Column(
          mainAxisSize: .min,
          children: [
            Icon(
              backup ? LucideIcons.archive : LucideIcons.download,
              size: 32,
              color: theme.colors.text,
            ),
            const SizedBox(height: 14),
            Text(
              backup
                  ? t.desktop.dropRestore
                  : t.desktop.dropMarkdown(count: paths.length),
              style: type.titleLarge.emphasized.text,
              textAlign: .center,
            ),
            const SizedBox(height: 4),
            Text(
              backup ? t.desktop.dropRestoreHint : t.desktop.dropMarkdownHint,
              style: type.bodyMedium.textMuted,
              textAlign: .center,
            ),
            const SizedBox(height: 14),
            _FileChips(paths),
            if (backup) ...[
              const SizedBox(height: 14),
              Text(
                t.desktop.dropConfirm,
                style: type.bodySmall.textMuted,
                textAlign: .center,
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class EditorDropPreview extends StatelessWidget {
  const EditorDropPreview({
    super.key,
    required this.paths,
    required this.caret,
  });
  final List<String> paths;
  final double caret;
  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final type = theme.typography;
    final t = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: 44),
      child: MDropZone.overlay(
        active: true,
        wholeWindow: false,
        child: LayoutBuilder(
          builder: (context, box) {
            final y = (caret - 52).clamp(6.0, box.maxHeight - 6);
            final inset = box.maxWidth > 600 ? 28.0 : 16.0;
            return Stack(
              children: [
                Positioned(
                  top: y - 1,
                  left: inset,
                  right: inset,
                  child: ColoredBox(
                    color: theme.colors.text,
                    child: const SizedBox(height: 2),
                  ),
                ),
                Positioned(
                  top: y - 4,
                  left: inset - 4,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: .circle,
                      color: theme.colors.text,
                    ),
                    child: const SizedBox.square(dimension: 8),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  top: y < box.maxHeight / 2 ? y + 20 : null,
                  bottom: y >= box.maxHeight / 2
                      ? box.maxHeight - y + 20
                      : null,
                  child: Center(
                    child: SizedBox(
                      width: 440,
                      child: MSurface.floating(
                        radius: theme.containerRadius(.modal),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Column(
                          crossAxisAlignment: .start,
                          mainAxisSize: .min,
                          spacing: 10,
                          children: [
                            Row(
                              spacing: 10,
                              children: [
                                Icon(
                                  LucideIcons.download,
                                  size: 16,
                                  color: theme.colors.text,
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: .start,
                                    children: [
                                      Text(
                                        t.desktop.dropInsert(
                                          count: paths.length,
                                        ),
                                        style: type.bodyMedium.emphasized.text,
                                      ),
                                      Text(
                                        t.desktop.dropInsertHint,
                                        style: type.bodySmall.textMuted,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            _FileChips(paths),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (y < box.maxHeight - 64)
                  Positioned(
                    bottom: 16,
                    left: inset,
                    right: inset,
                    child: Text(
                      t.desktop.dropCancel,
                      style: type.bodySmall.textMuted,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
