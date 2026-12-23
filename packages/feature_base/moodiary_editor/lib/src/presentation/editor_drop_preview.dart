import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';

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
                                        context.l10n.editor.dropInsert(
                                          count: paths.length,
                                        ),
                                        style: type.bodyMedium.emphasized.text,
                                      ),
                                      Text(
                                        context.l10n.editor.dropInsertHint,
                                        style: type.bodySmall.textMuted,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            FileDropChips(paths),
                            Text(
                              context.l10n.editor.dropCancel,
                              style: type.bodySmall.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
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

Future<void> insertDesktopFiles(
  BuildContext context,
  WidgetRef ref,
  MoodiaryEditorController controller,
  List<String> paths,
  bool Function() editing,
) async {
  final sameDocument = controller.insertionGuard(checkRevision: false);
  for (final path in paths) {
    if (!context.mounted || !editing() || !sameDocument()) break;
    try {
      final kind = DropKind.of(path);
      if (kind != .image) {
        final insert = controller.insertFile;
        if (insert == null) {
          toast.error(message: context.l10n.editor.toolbar.insertFailed);
          continue;
        }
        if (!await insert(switch (kind) {
          .audio => .audio,
          .video => .video,
          _ => .attachment,
        }, path)) {
          break;
        }
        continue;
      }
      final valid = controller.insertionGuard();
      final name = await MediaManager.saveImage(
        XFile(path),
        decoder: ref.read(heifDecoderProvider),
      );
      if (!context.mounted || !editing() || !valid()) break;
      if (name == null) {
        toast.error(message: context.l10n.editor.toolbar.insertFailed);
        continue;
      }
      await controller.exec(.insertImage, {'name': name});
    } catch (error, stack) {
      logger.e('Insert file failed', error: error, stackTrace: stack);
      if (context.mounted) {
        toast.error(message: context.l10n.editor.toolbar.insertFailed);
      }
    }
  }
}
