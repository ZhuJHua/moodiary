import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';

import '../../data/export_options.dart';
import '../../data/export_scope.dart';
import '../../data/export_service.dart';
import '../export/desktop_export_files.dart';
import '../export/export_warnings.dart';
import '../image/desktop_image_export_page.dart';
import '../pdf_font/desktop_pdf_font_page.dart';
import '../scope/desktop_scope_picker_page.dart';
import 'format_export_controller.dart';
import 'format_export_sections.dart';

class DesktopFormatExportPage extends ConsumerStatefulWidget {
  const DesktopFormatExportPage({
    super.key,
    required this.format,
    required this.files,
  });
  final ExportFormat format;
  final DesktopExportFiles files;

  @override
  ConsumerState<DesktopFormatExportPage> createState() =>
      _DesktopFormatExportPageState();
}

class _DesktopFormatExportPageState
    extends ConsumerState<DesktopFormatExportPage> {
  late final FormatExportController controller;

  @override
  void initState() {
    super.initState();
    controller =
        FormatExportController(ref.read(exportServiceProvider), widget.format)
          ..refreshCount()
          ..addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    controller.cancelRun();
    controller.dispose();
    super.dispose();
  }

  late final sections = FormatExportSections(controller);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final count = controller.scopeCount;
    final previewScope = controller.previewScope;
    final blocked = controller.needsFont
        ? context.l10n.export.pickFontFirst
        : null;
    return DesktopSettingsPage(
      title: exportTitle(l10n, widget.format),
      parents: [l10n.export.pageTitle],
      slivers: [
        SliverIgnorePointer(
          ignoring: controller.running,
          sliver: SliverMainAxisGroup(
            slivers: [
              sections.scopeSection(
                context,
                pickScope: _pickScope,
                editNameTemplate: _editNameTemplate,
                first: true,
              ),
              sections.contentSection(context),
              if (controller.isImage) sections.imageSection(context),
              if (widget.format == .docx || widget.format == .pdf)
                sections.layoutSection(
                  context,
                  pickPdfFont: _pickPdfFont,
                  editFontName: _editFontName,
                  showLayout: () => _showLayout(context),
                ),
            ],
          ),
        ),
      ],
      footer: DesktopSettingsFooter(
        summary: controller.progress != null
            ? sections.progressBar(context, controller.progress!, l10n)
            : blocked == null
            ? null
            : Text(
                blocked,
                style: context.theme.typography.bodySmall.textMuted,
              ),
        actions: [
          if (controller.running)
            MButton(
              variant: .neutral,
              label: l10n.common.cancel,
              onPressed: controller.cancelRun,
            )
          else ...[
            if (controller.isImage)
              MButton(
                variant: .neutral,
                label: l10n.export.previewSample,
                onPressed: previewScope == null
                    ? null
                    : () => Navigator.of(context).push(
                        MPageRoute<void>(
                          builder: (_) => DesktopImageExportPage.sample(
                            scope: previewScope,
                            files: widget.files,
                          ),
                        ),
                      ),
              ),
            MButton(
              label: count == null
                  ? l10n.export.counting
                  : count == 0
                  ? l10n.export.scopeEmpty
                  : l10n.export.runButton(count: count),
              onPressed: count == null || count == 0 || blocked != null
                  ? null
                  : _run,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _pickScope() async {
    final picked = await Navigator.of(context).push<ExportScope>(
      MPageRoute(
        builder: (_) => DesktopScopePickerPage(
          initial: controller.scope,
          parent: exportTitle(context.l10n, widget.format),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    await controller.selectScope(picked);
  }

  Future<void> _editNameTemplate() async {
    final value = await sections.promptNameTemplate(context);
    if (mounted && value != null) controller.updateNameTemplate(value);
  }

  Future<void> _editFontName({required bool eastAsia}) async {
    final value = await sections.promptFontName(context, eastAsia: eastAsia);
    if (mounted && value != null) {
      controller.updateFontName(value, eastAsia: eastAsia);
    }
  }

  Future<void> _pickPdfFont() async {
    final picked = await Navigator.of(context).push<String>(
      MPageRoute(
        builder: (_) =>
            DesktopPdfFontPage(selected: controller.settings.pdf.eastAsiaFont),
      ),
    );
    if (picked == null || !mounted) return;
    controller.updateFontName(picked, eastAsia: true);
  }

  void _showLayout(BuildContext context) {
    var draft = controller.layout;
    MSheet.show<void>(
      context,
      width: 440,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => MSheetScaffold<void>(
          title: ctx.l10n.export.layoutOptions,
          actions: [
            MAction(label: ctx.l10n.common.cancel, role: .cancel),
            MAction(
              label: ctx.l10n.common.save,
              role: .confirm,
              isPrimary: true,
              onPressed: () {
                if (mounted) controller.updateLayout(draft);
                Navigator.of(ctx).pop();
              },
            ),
          ],
          child: MListGroup(
            children: sections.layoutControls(
              ctx.l10n,
              draft,
              (value) => refresh(() => draft = value),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _run() async {
    final l10n = context.l10n;
    try {
      await controller.run(
        l10n: l10n,
        palette: MoodPalette.of(context),
        brightness: context.theme.brightness,
        appSettings: controller.isImage
            ? ref.read(appSettingsControllerProvider)
            : null,
        register: () => TransferScope.begin(
          context,
          .export,
          cancel: controller.cancelRun,
          progress: controller.progressLabel,
        ),
        deliver: (outcome, isCancelled) async {
          final notes = outcome.warnings(l10n, controller.scope);
          if (notes.isNotEmpty && mounted) {
            await MAlert.notice(
              context,
              title: l10n.export.partialTitle,
              message: notes.join('\n'),
            );
          }
          if (!mounted) return;
          await widget.files.save(
            outcome.images.isEmpty ? [outcome.path] : outcome.images,
            l10n,
            isCancelled: isCancelled,
          );
        },
      );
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
}
