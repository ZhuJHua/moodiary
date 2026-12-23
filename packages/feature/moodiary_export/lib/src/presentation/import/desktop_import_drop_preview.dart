import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

Widget desktopImportDropPreview(
  BuildContext context,
  Offset position,
  List<String> paths,
) {
  if (DropKind.editorFiles(paths)) {
    return Align(
      alignment: const Alignment(0, .82),
      child: MSurface.floating(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Text(
          context.l10n.export.dropToEditor,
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
                  ? context.l10n.export.dropRestore
                  : context.l10n.export.dropMarkdownCount(count: paths.length),
              style: type.titleLarge.emphasized.text,
              textAlign: .center,
            ),
            const SizedBox(height: 4),
            Text(
              backup
                  ? context.l10n.export.dropRestoreHint
                  : context.l10n.export.dropMarkdownHint,
              style: type.bodyMedium.textMuted,
              textAlign: .center,
            ),
            const SizedBox(height: 14),
            FileDropChips(paths),
            if (backup) ...[
              const SizedBox(height: 14),
              Text(
                context.l10n.export.dropConfirm,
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
