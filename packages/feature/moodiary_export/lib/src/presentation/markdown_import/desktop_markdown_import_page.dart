import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../../data/import/import_source.dart';
import '../../data/import/markdown_front_matter.dart';
import '../../data/import/markdown_importer.dart';
import '../export/desktop_export_files.dart';
import 'markdown_import_controller.dart';

class DesktopMarkdownImportPage extends ConsumerStatefulWidget {
  const DesktopMarkdownImportPage({super.key, this.filePath, this.filePaths});
  final String? filePath;
  final List<String>? filePaths;

  @override
  ConsumerState<DesktopMarkdownImportPage> createState() =>
      _DesktopMarkdownImportPageState();
}

class _DesktopMarkdownImportPageState
    extends ConsumerState<DesktopMarkdownImportPage> {
  late final controller = MarkdownImportController(preview: true)
    ..addListener(_refresh);

  void _refresh() => setState(() {});

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (widget.filePaths case final paths? when paths.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scan(paths.first, paths.skip(1));
      });
    } else if (widget.filePath case final path?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scan(path);
      });
    }
  }

  Future<void> _pickFile() => _scan();

  Future<void> _scan([
    String? path,
    Iterable<String> additional = const [],
  ]) async {
    final l10n = context.l10n;
    try {
      final count = path == null
          ? await controller.pickFile(ref.read(filePickerProvider))
          : await controller.scan(path, additional: additional);
      if (count == 0) toast.info(message: l10n.export.importEmpty);
    } catch (e) {
      toast.error(message: l10n.export.importRunFailed(error: '$e'));
    }
  }

  Future<void> _run() async {
    final l10n = context.l10n;
    final finish = TransferScope.begin(
      context,
      .markdownImport,
      cancel: controller.cancelRun,
      progress: controller.progressLabel,
    );
    try {
      final importer = ref.read(markdownImporterProvider);
      final report = await controller.run(importer);
      if (!mounted && report != null) {
        toast.info(message: controller.summary(report, l10n));
      }
    } catch (e) {
      toast.error(message: l10n.export.importRunFailed(error: '$e'));
    } finally {
      finish?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = context.theme.typography;
    final source = controller.source;
    final report = controller.result;
    final ready = source != null && source.count > 0;
    final start = controller.running
        ? math.max(0, controller.entries.length - 3)
        : 0;
    return DesktopSettingsPage(
      title: report == null
          ? context.l10n.export.importTitle
          : context.l10n.export.importFinished,
      parents: [context.l10n.export.pageTitle],
      slivers: [
        if (report != null)
          ..._done(context.l10n, report)
        else if (!ready) ...[
          SliverToBoxAdapter(
            child: FileDropRegion(
              onFiles: (paths) {
                if (controller.scanning || paths.isEmpty) return;
                if (paths.every(FileExtensions.isMarkdown) ||
                    paths.length == 1 && FileExtensions.isZip(paths.single)) {
                  _scan(paths.first, paths.skip(1));
                } else {
                  toast.info(
                    message: context.l10n.export.importMarkdownSubtitle,
                  );
                }
              },
              child: Builder(
                builder: (context) => Padding(
                  padding: const .symmetric(horizontal: 8),
                  child: IgnorePointer(
                    ignoring: controller.scanning,
                    child: MDropZone(
                      active: FileDropRegion.hoveringOf(context),
                      onPick: _pickFile,
                      child: Column(
                        spacing: 8,
                        children: [
                          if (controller.scanning)
                            const MSpinner()
                          else
                            Icon(
                              LucideIcons.upload,
                              size: 32,
                              color: context.theme.colors.textMuted,
                            ),
                          Text(
                            controller.scanning
                                ? context.l10n.export.importScanning
                                : context.l10n.export.dropMarkdown,
                            textAlign: .center,
                            style: type.bodyMedium.emphasized.text,
                          ),
                          Text(
                            context.l10n.export.importMarkdownSubtitle,
                            textAlign: .center,
                            style: type.bodySmall.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: MListGroup(
              children: [MListHeader(title: context.l10n.export.importSpec)],
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: .stretch,
                spacing: 8,
                children: [
                  for (final (index, line) in [
                    context.l10n.export.importSpecEntries,
                    context.l10n.export.importSpecAssets,
                    context.l10n.export.importSpecFrontMatter,
                    context.l10n.export.importSpecRoundTrip,
                  ].indexed)
                    Text(
                      '${index + 1}. $line',
                      style: type.bodySmall.textMuted,
                    ),
                  MSurface(
                    color: context.theme.colors.fillSubtle,
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      context.l10n.export.importExampleCompact,
                      style: type.bodySmall.mono.text,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ] else ...[
          SliverOpacity(
            opacity: controller.running
                ? context.theme.states.disabledOpacity
                : 1,
            sliver: MSliverSettingGroup(
              first: true,
              title: context.l10n.export.importSelectedFile,
              children: [
                MListTile(
                  title: controller.fileName!,
                  subtitle: [
                    context.l10n.export.importDetected(count: source.count),
                    if (controller.mediaCount case final count? when count > 0)
                      context.l10n.export.importMediaCount(count: count),
                    if (controller.sizeBytes case final bytes?)
                      desktopFileSize(bytes),
                  ].join(' · '),
                  trailing: controller.running
                      ? null
                      : MButton(
                          variant: .neutral,
                          label: context.l10n.export.importChange,
                          onPressed: _pickFile,
                        ),
                ),
              ],
            ),
          ),
          MSliverSettingGroup(
            showLeadingIcons: true,
            trailing: controller.running
                ? null
                : Text(
                    context.l10n.export.importPreviewHint(count: source.count),
                    style: type.bodySmall.textMuted,
                  ),
            title: controller.running
                ? context.l10n.export.importStatus
                : context.l10n.export.importPreview,
            children: [
              for (
                var i = start;
                i <
                    math.min(
                      source.count,
                      controller.running ? controller.entries.length + 1 : 5,
                    );
                i++
              )
                _entry(context.l10n, source.entries[i], i),
            ],
          ),
        ],
      ],
      footer: DesktopSettingsFooter(
        summary: report != null
            ? null
            : controller.running
            ? _progressBar(controller.progress!, context.l10n)
            : Text(
                ready
                    ? context.l10n.export.importReady(count: source.count)
                    : context.l10n.export.importNoFile,
                style: type.bodySmall.textMuted,
              ),
        actions: [
          if (report != null) ...[
            MButton(
              variant: .neutral,
              label: context.l10n.export.importMore,
              onPressed: controller.resetReport,
            ),
            MButton(
              label: context.l10n.common.done,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ] else if (controller.running)
            MButton(
              variant: .neutral,
              label: context.l10n.common.cancel,
              onPressed: controller.cancelRequested
                  ? null
                  : controller.cancelRun,
            )
          else if (ready)
            MButton(
              icon: const Icon(LucideIcons.download, size: 16),
              label: context.l10n.export.importRunButton(count: source.count),
              onPressed: _run,
            )
          else
            MButton(
              label: context.l10n.export.importPickFile,
              onPressed: controller.scanning ? null : _pickFile,
            ),
        ],
      ),
    );
  }

  Widget _entry(Translations l10n, MarkdownEntryFile entry, int index) {
    final meta = controller.metadata.elementAtOrNull(index);
    final detail = meta == null
        ? ''
        : [
            ?meta.category,
            ?meta.mood?.labelOf(l10n),
            ?meta.position?.name,
            ...meta.tags,
            if (meta.time == null &&
                MarkdownFrontMatter.dateFromFileName(entry.name) != null)
              context.l10n.export.importDateFromFile,
          ].join(' · ');
    final label = controller.running
        ? switch (controller.entries.elementAtOrNull(index)) {
            .processed => context.l10n.export.importProcessed,
            .skipped => context.l10n.export.importSkipped,
            .failed => context.l10n.export.importErrors,
            null =>
              index == controller.entries.length
                  ? context.l10n.export.importing
                  : '',
          }
        : meta == null
        ? ''
        : identical(meta, MarkdownEntryMeta.empty)
        ? context.l10n.export.plainMarkdown
        : context.l10n.export.frontMatter;
    final colors = context.theme.colors;
    final outcome = controller.entries.elementAtOrNull(index);
    final success = controller.running
        ? outcome == .processed
        : meta != null && !identical(meta, MarkdownEntryMeta.empty);
    return MListTile(
      leading: !controller.running
          ? null
          : switch (outcome) {
              .processed => Icon(
                LucideIcons.check,
                size: 16,
                color: colors.success.text,
              ),
              .skipped => const Icon(LucideIcons.circleMinus, size: 16),
              .failed => Icon(
                LucideIcons.circleAlert,
                size: 16,
                color: colors.danger.text,
              ),
              null => const MSpinner(size: 16),
            },
      title: entry.name,
      subtitle: controller.running || detail.isEmpty ? null : detail,
      trailing: Text(
        label,
        style: context.theme.typography.bodySmall.withColor(
          success
              ? colors.success.text
              : outcome == .failed
              ? colors.danger.text
              : colors.textMuted,
        ),
      ),
    );
  }

  Widget _progressBar((int, int) progress, Translations l10n) {
    final (done, total) = progress;
    return Row(
      spacing: 16,
      children: [
        Text(
          l10n.export.importProgress(done: done, total: total),
          style: context.theme.typography.bodyMedium.emphasized.text,
        ),
        Expanded(child: MProgressBar(value: total == 0 ? null : done / total)),
      ],
    );
  }

  List<Widget> _done(Translations l10n, MarkdownImportReport report) {
    final type = context.theme.typography;
    final colors = context.theme.colors;
    final complete = !report.cancelled && report.failed == 0;
    final base = context.l10n.export.importSummary(
      diary: report.diaries,
      category: report.categories,
      place: report.places,
    );
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const .symmetric(horizontal: 8),
          child: Column(
            crossAxisAlignment: .stretch,
            spacing: 16,
            children: [
              Column(
                crossAxisAlignment: .stretch,
                spacing: 4,
                children: [
                  if (complete)
                    Row(
                      spacing: 6,
                      children: [
                        Expanded(
                          child: Text(
                            context.l10n.export.importSuccess(
                              count: report.diaries,
                            ),
                            style: type.titleMedium.emphasized.text,
                          ),
                        ),
                        Icon(
                          LucideIcons.check,
                          size: 16,
                          color: colors.success.text,
                        ),
                        Text(
                          context.l10n.common.done,
                          style: type.bodySmall.withColor(colors.success.text),
                        ),
                      ],
                    ),
                  Text(
                    complete
                        ? report.skipped == 0
                              ? base
                              : context.l10n.export.importSummarySkipped(
                                  base: base,
                                  skipped: report.skipped,
                                )
                        : controller.summary(report, l10n),
                    style: complete
                        ? type.bodySmall.textMuted
                        : type.bodyMedium.dangerText,
                  ),
                ],
              ),
              Row(
                crossAxisAlignment: .start,
                children: [
                  for (final (name, count, color) in [
                    (
                      context.l10n.export.importDiaries,
                      report.diaries,
                      colors.success.text,
                    ),
                    (
                      context.l10n.export.importCategories,
                      report.categories,
                      colors.text,
                    ),
                    (
                      context.l10n.export.importPlaces,
                      report.places,
                      colors.text,
                    ),
                    (
                      context.l10n.export.importSkipped,
                      report.skipped,
                      colors.textMuted,
                    ),
                  ])
                    Expanded(
                      child: Column(
                        crossAxisAlignment: .start,
                        spacing: 4,
                        children: [
                          Text(name, style: type.bodySmall.textMuted),
                          Text(
                            '$count',
                            style: type.headlineSmall.emphasized.withColor(
                              color,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              if (report.missingMedia > 0) ...[
                const MListDivider(indent: 0, endIndent: 0),
                Row(
                  spacing: 8,
                  children: [
                    Icon(
                      LucideIcons.triangleAlert,
                      size: 16,
                      color: colors.warning.text,
                    ),
                    Expanded(
                      child: Text(
                        context.l10n.export.importMissingMedia(
                          count: report.missingMedia,
                        ),
                        style: type.bodySmall.withColor(colors.warning.text),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    ];
  }
}
