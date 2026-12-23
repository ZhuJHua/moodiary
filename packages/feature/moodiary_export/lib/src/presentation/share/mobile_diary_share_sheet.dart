import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import '../../data/export_options.dart';
import '../../data/export_scope.dart';
import '../../data/export_service.dart';
import '../export/export_sections.dart';
import '../export/mobile_export_page.dart' show shareExported;
import '../pdf_font/mobile_pdf_font_page.dart';

Future<void> showMobileDiaryShareSheet(
  BuildContext context,
  String diaryId,
) async {
  final l10n = context.l10n;
  final settings = ExportSettings.decode(
    MoodiaryKVs.exportSettings.get() ?? '',
  );
  final needsFont = settings.pdf.eastAsiaFont.isEmpty;

  final format = await MMenu.show<ExportFormat>(
    context,
    alignEnd: true,
    entries: [
      for (final value in ExportFormatIcon.displayOrder)
        MMenuEntry(
          value: value,
          label: value.label(l10n),
          icon: value.icon,
          subtitle: switch (value) {
            .image => l10n.share.optionImageSubtitle,
            .markdown => l10n.share.optionMarkdownSubtitle,
            .docx => l10n.share.optionDocxSubtitle,
            .pdf =>
              needsFont
                  ? l10n.share.optionPdfNeedFont
                  : l10n.share.optionPdfSubtitle,
          },
        ),
    ],
  );
  if (format == null || !context.mounted) return;

  if (format == ExportFormat.image) {
    ShareRoute(diaryId: diaryId).push(context);
    return;
  }
  await _exportSingle(context, format: format, diaryId: diaryId);
}

Future<void> _exportSingle(
  BuildContext context, {
  required ExportFormat format,
  required String diaryId,
}) async {
  final l10n = context.l10n;
  final service = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(exportServiceProvider);
  final palette = MoodPalette.of(context);
  var settings = ExportSettings.decode(MoodiaryKVs.exportSettings.get() ?? '');

  // PDF needs a font first: without the font file, writing the document fails.
  if (format == ExportFormat.pdf && settings.pdf.eastAsiaFont.isEmpty) {
    final picked = await Navigator.of(context).push<String>(
      MPageRoute(builder: (_) => const MobilePdfFontPage(selected: '')),
    );
    if (picked == null || !context.mounted) return;
    settings = settings.copyWith(
      pdf: settings.pdf.copyWith(eastAsiaFont: picked),
    );
    MoodiaryKVs.exportSettings.set(settings.encode());
  }

  final finish = TransferScope.begin(context, .export);
  final task = MBlockingTask.run(
    context,
    label: l10n.share.generating(format: format.label(l10n)),
  );
  try {
    final ExportOutcome outcome;
    try {
      outcome = await service.run(
        palette: palette,
        format: format,
        scope: PickedScope({diaryId}),
        settings: settings.copyWith(
          common: settings.common.copyWith(merge: true),
        ),
        videoLabel: l10n.common.video,
        audioLabel: l10n.common.audio,
        attachmentLabel: l10n.export.mediaAttachment,
      );
    } finally {
      finish?.call();
      await task.done();
    }
    await shareExported(outcome.path, l10n);
  } on ExportException catch (e) {
    toast.error(
      message: switch (e.error) {
        .emptyScope => l10n.export.scopeEmpty,
        .cancelled => l10n.export.cancelled,
      },
    );
  } catch (e) {
    toast.error(message: l10n.export.failed(error: '$e'));
  }
}
