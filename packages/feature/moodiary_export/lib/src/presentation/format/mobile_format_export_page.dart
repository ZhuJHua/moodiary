import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/export_options.dart';
import '../../data/export_scope.dart';
import '../../data/export_service.dart';
import '../export/export_warnings.dart';
import '../export/mobile_export_page.dart';
import '../image/mobile_image_export_page.dart';
import '../pdf_font/mobile_pdf_font_page.dart';
import '../scope/mobile_scope_picker_page.dart';
import 'format_export_controller.dart';
import 'format_export_sections.dart';

class MobileFormatExportPage extends ConsumerStatefulWidget {
  final ExportFormat format;

  final ExportScope? lockedScope;

  const MobileFormatExportPage({
    super.key,
    required this.format,
    this.lockedScope,
  });

  factory MobileFormatExportPage.fromRoute(GoRouterState state) =>
      MobileFormatExportPage(format: .byId(state.params['format'] as String));

  @override
  ConsumerState<MobileFormatExportPage> createState() =>
      _MobileFormatExportPageState();
}

class _MobileFormatExportPageState
    extends ConsumerState<MobileFormatExportPage> {
  late final FormatExportController controller;

  @override
  void initState() {
    super.initState();
    controller =
        FormatExportController(
            ref.read(exportServiceProvider),
            widget.format,
            lockedScope: widget.lockedScope,
          )
          ..refreshCount()
          ..addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  late final sections = FormatExportSections(controller);

  @override
  Widget build(BuildContext context) {
    return MScaffold(
      appBar: MAppBar(title: Text(exportTitle(context.l10n, widget.format))),
      body: Padding(
        padding: const .symmetric(horizontal: 8),
        child: CustomScrollView(
          slivers: [
            if (widget.lockedScope == null)
              sections.scopeSection(
                context,
                pickScope: _pickScope,
                editNameTemplate: _editNameTemplate,
                first: false,
              ),
            sections.contentSection(context),
            if (controller.isImage) sections.imageSection(context),
            if (widget.format == .docx || widget.format == .pdf)
              sections.layoutSection(
                context,
                pickPdfFont: _pickPdfFont,
                editFontName: _editFontName,
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 16)),
          ],
        ),
      ),
      bottomBar: _actionBar(),
    );
  }

  Widget _actionBar() {
    final l10n = context.l10n;
    final count = controller.scopeCount;
    final previewScope = controller.previewScope;
    final blocked = controller.needsFont
        ? context.l10n.export.pickFontFirst
        : null;
    return SafeArea(
      minimum: const .fromLTRB(16, 8, 16, 12),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          if (blocked != null)
            Padding(
              padding: const .only(bottom: 8),
              child: Text(
                blocked,
                textAlign: .center,
                style: context.theme.typography.bodySmall.dangerText,
              ),
            ),
          if (controller.progress case final progress?)
            Padding(
              padding: const .only(bottom: 10),
              child: sections.progressBar(context, progress, l10n),
            ),
          Row(
            children: [
              if (controller.isImage) ...[
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: MButton(
                      variant: .neutral,
                      label: l10n.export.previewSample,
                      onPressed: previewScope == null
                          ? null
                          : () => _previewSample(previewScope),
                      icon: const Icon(LucideIcons.eye, size: 18),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: MButton(
                    label: controller.running
                        ? l10n.common.cancel
                        : (count == null
                              ? l10n.export.counting
                              : (count == 0
                                    ? l10n.export.scopeEmpty
                                    : l10n.export.runButton(count: count))),
                    onPressed: controller.running
                        ? controller.cancelRun
                        : ((count == null || count == 0 || blocked != null)
                              ? null
                              : _run),
                    icon: controller.running
                        ? const MSpinner(size: MSpinner.sm)
                        : const Icon(LucideIcons.download, size: 18),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _pickScope() async {
    final picked = await Navigator.of(context).push<ExportScope>(
      MPageRoute(
        builder: (_) => MobileScopePickerPage(initial: controller.scope),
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
            MobilePdfFontPage(selected: controller.settings.pdf.eastAsiaFont),
      ),
    );
    if (picked == null || !mounted) return;
    controller.updateFontName(picked, eastAsia: true);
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
          if (outcome.images.isNotEmpty && mounted) {
            await _deliverImages(outcome.images, l10n);
            return;
          }
          await shareExported(outcome.path, l10n);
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

  Future<void> _previewSample(ExportScope previewScope) async {
    await Navigator.of(context).push<void>(
      MPageRoute(
        builder: (_) => MobileImageExportPage.sample(scope: previewScope),
      ),
    );
  }

  Future<void> _deliverImages(List<String> images, Translations l10n) async {
    List<String> alive() =>
        images.where((path) => File(path).existsSync()).toList();
    if (alive().isEmpty) {
      toast.error(message: l10n.export.artifactMissing);
      return;
    }

    final choice = await MAlert.show<int>(
      context,
      title: l10n.export.generated,
      icon: LucideIcons.image,
      showCloseButton: true,
      actions: [
        MAction(value: 0, label: l10n.share.saveToAlbum),
        MAction(value: 1, label: l10n.share.share, isPrimary: true),
      ],
    );
    if (choice == null) return;

    final files = alive();
    if (files.isEmpty) {
      toast.error(message: l10n.export.artifactMissing);
      return;
    }

    if (choice == 1) {
      await SharePlus.instance.share(
        ShareParams(
          files: [for (final path in files) XFile(path, mimeType: 'image/png')],
          text: l10n.share.subject,
        ),
      );
      return;
    }
    var saved = 0;
    for (final path in files) {
      if (await MediaManager.saveToGallery(path: path, type: .image)) saved++;
    }
    if (saved == 0) {
      toast.error(message: l10n.share.saveToAlbumFailed);
    } else if (saved == 1) {
      toast.success(message: l10n.share.savedToAlbum);
    } else {
      toast.success(message: l10n.share.savedToAlbumCount(count: saved));
    }
  }
}
