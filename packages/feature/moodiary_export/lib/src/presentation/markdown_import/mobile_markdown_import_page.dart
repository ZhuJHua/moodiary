import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';

import '../../data/export_options.dart';
import '../../data/import/markdown_importer.dart';
import '../export/export_sections.dart';
import 'markdown_import_controller.dart';

class MobileMarkdownImportPage extends ConsumerStatefulWidget {
  const MobileMarkdownImportPage({super.key, this.filePath});
  factory MobileMarkdownImportPage.fromRoute(GoRouterState state) =>
      MobileMarkdownImportPage(filePath: state.params['file_path'] as String?);
  final String? filePath;

  @override
  ConsumerState<MobileMarkdownImportPage> createState() =>
      _MobileMarkdownImportPageState();
}

class _MobileMarkdownImportPageState
    extends ConsumerState<MobileMarkdownImportPage> {
  late final controller = MarkdownImportController()..addListener(_refresh);

  void _refresh() => setState(() {});

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (widget.filePath case final path?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scan(path);
      });
    }
  }

  Future<void> _pickFile() => _scan();

  Future<void> _scan([String? path]) async {
    final l10n = context.l10n;
    try {
      final count = path == null
          ? await controller.pickFile(ref.read(filePickerProvider))
          : await controller.scan(path);
      if (count == 0) toast.info(message: l10n.export.importEmpty);
    } catch (e) {
      toast.error(message: l10n.export.importRunFailed(error: '$e'));
    }
  }

  Future<void> _run() async {
    final l10n = context.l10n;

    try {
      final importer = ref.read(markdownImporterProvider);
      await controller.run(
        importer,
        present: (report) async {
          if (mounted) {
            await _report(report, l10n);
          } else {
            toast.info(message: controller.summary(report, l10n));
          }
        },
      );
    } catch (e) {
      toast.error(message: l10n.export.importRunFailed(error: '$e'));
    }
  }

  @override
  Widget build(BuildContext context) {
    return MScaffold(
      appBar: MAppBar(title: Text(context.l10n.export.importTitle)),
      body: ListView(
        padding: const .symmetric(horizontal: 8, vertical: 8),
        children: [_fileSection(), const SizedBox(height: 4), _specSection()],
      ),
      bottomBar: _actionBar(),
    );
  }

  Widget _fileSection() {
    final l10n = context.l10n;
    final theme = context.theme;
    final status = switch (controller.source?.count) {
      _ when controller.scanning => l10n.export.importScanning,
      final count? => l10n.export.importDetected(count: count),
      null => null,
    };
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        MListHeader(title: l10n.export.importSectionFile),
        MListGroup(
          color: theme.colors.fillSubtle,
          children: [
            MListTile(
              title: l10n.export.importPickFile,
              subtitle: controller.fileName ?? l10n.export.importNoFile,
              leading: Icon(ExportFormat.markdown.icon),
              secondaryTrailing: status == null
                  ? null
                  : Text(status, style: theme.typography.bodySmall.textMuted),
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: controller.running || controller.scanning
                  ? null
                  : _pickFile,
            ),
          ],
        ),
      ],
    );
  }

  Widget _specSection() {
    final l10n = context.l10n;
    final theme = context.theme;
    final body = theme.typography.bodyMedium.text;
    final mono = theme.typography.bodySmall.mono.textMuted.copyWith(
      height: 1.5,
    );
    final lines = [
      l10n.export.importSpecEntries,
      l10n.export.importSpecAssets,
      l10n.export.importSpecFrontMatter,
      l10n.export.importSpecRoundTrip,
    ];
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        MListHeader(title: l10n.export.importSpec),
        MSurface(
          padding: const .fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: .stretch,
            children: [
              for (final (i, line) in lines.indexed) ...[
                if (i > 0) const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: .start,
                  children: [
                    Text('${i + 1}.', style: body),
                    const SizedBox(width: 6),
                    Expanded(child: Text(line, style: body)),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              Builder(
                builder: (context) {
                  final outer =
                      MuiRadius.of(context) ??
                      theme.containerBorderRadius(.group);
                  final codeRadius = BorderRadius.circular(
                    math.min(
                      theme.radii.sm,
                      MuiRadius.insideValue(outer.topLeft.x, 4),
                    ),
                  );
                  return Container(
                    width: double.infinity,
                    padding: const .symmetric(horizontal: 12, vertical: 10),
                    decoration: MuiShape.decoration(
                      color: theme.colors.fill,
                      borderRadius: codeRadius,
                    ),
                    child: Text(l10n.export.importSpecExample, style: mono),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _actionBar() {
    final l10n = context.l10n;
    final count = controller.source?.count ?? 0;
    return SafeArea(
      minimum: const .fromLTRB(16, 8, 16, 12),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          if (controller.running && controller.progress != null)
            _progressBar(controller.progress!, l10n),
          SizedBox(
            height: 52,
            child: MButton(
              label: controller.running
                  ? l10n.common.cancel
                  : (count == 0
                        ? l10n.export.importPickFile
                        : l10n.export.importRunButton(count: count)),
              onPressed: controller.running
                  ? controller.cancelRun
                  : (count == 0 || controller.scanning ? null : _run),
              icon: controller.running
                  ? const MSpinner(size: MSpinner.sm)
                  : const Icon(LucideIcons.fileInput, size: 18),
            ),
          ),
        ],
      ),
    );
  }

  Widget _progressBar((int, int) progress, Translations l10n) {
    final (done, total) = progress;
    return Padding(
      padding: const .only(bottom: 10),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Text(
            l10n.export.importProgress(done: done, total: total),
            textAlign: .center,
            style: context.theme.typography.bodySmall.textMuted,
          ),
          const SizedBox(height: 6),
          MProgressBar(value: total == 0 ? null : done / total),
        ],
      ),
    );
  }

  Future<void> _report(MarkdownImportReport report, Translations l10n) async {
    final summary = controller.summary(report, l10n);
    if (report.cancelled || report.failed > 0) {
      toast.error(message: summary);
    } else {
      toast.success(message: summary);
    }
    if (report.missingMedia > 0 && mounted) {
      await MAlert.notice(
        context,
        title: l10n.export.importTitle,
        message: l10n.export.importMissingMedia(count: report.missingMedia),
      );
    }
  }
}
