import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart' show logger;
import 'package:mui/mui.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';

import 'legacy_data_controller.dart';
import 'legacy_data_exporter.dart';
import 'legacy_database_guard.dart';
import 'migration_providers.dart';
import 'migration_widgets.dart';

class LegacyDataGate extends ConsumerStatefulWidget {
  const LegacyDataGate({
    super.key,
    required this.resumeStartup,
    required this.deliver,
    required this.quit,
  });
  final Future<bool> Function(String path) deliver;
  final VoidCallback quit;

  final Future<void> Function() resumeStartup;

  @override
  ConsumerState<LegacyDataGate> createState() => _LegacyDataGateState();
}

class _LegacyDataGateState extends ConsumerState<LegacyDataGate> {
  late final LegacyDataController controller;

  @override
  void initState() {
    super.initState();
    controller =
        LegacyDataController(
            exporter: () => ref.read(legacyDataExporterProvider),
            coordinator: ref.read(startupMigrationCoordinatorProvider),
            openDatabase: () async {
              await ref.read(moodiaryDatabaseAsyncProvider.future);
            },
            diaries: () => ref.read(diaryRepositoryProvider),
            fonts: () => ref.read(fontRepositoryProvider),
          )
          ..start()
          ..addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    try {
      await controller.deliver(widget.deliver);
    } catch (_) {
      if (mounted) toast.error(message: context.l10n.editor.legacyShareFailed);
    }
  }

  Future<void> _abandon() async {
    final saved = controller.phase == LegacyPhase.saved;
    await controller.abandon(
      () => MAlert.confirm(
        context,
        title: context.l10n.editor.legacyAbandonConfirm,
        message: saved
            ? context.l10n.editor.legacyAbandonSaved
            : context.l10n.editor.legacyAbandonWarning,
        confirmLabel: context.l10n.editor.legacyAbandonConfirm,
        isDestructive: true,
        acknowledgeLabel: saved ? null : context.l10n.editor.legacyUnderstand,
      ),
      widget.resumeStartup,
    );
  }

  Future<void> _openReleases() async {
    try {
      if (await launchUrl(
        Uri.parse('https://github.com/ZhuJHua/moodiary/releases'),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (error, stackTrace) {
      logger.e(
        'Opening release downloads failed',
        error: error,
        stackTrace: stackTrace,
      );
    }
    if (mounted) {
      toast.error(message: context.l10n.editor.legacyOpenFailed);
    }
  }

  String _bytes(int bytes) {
    final units = AppFiles.bytesToUnits(bytes);
    return '${units['size']} ${units['unit']}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final version = LegacyDatabaseGuard.sourceVersion;
    final archiveName = controller.archive == null
        ? ''
        : p.basename(controller.archive!);
    final error = context.theme.colors.danger.text;
    final abandon = MButton(
      variant: .outlined,
      foregroundColor: error,
      label: l10n.editor.legacyAbandon,
      onPressed: controller.busy ? null : _abandon,
    );
    final exit = MButton(
      variant: .plain,
      label: l10n.editor.migrationExit,
      onPressed: controller.busy ? null : widget.quit,
    );
    final children = switch (controller.phase) {
      LegacyPhase.landing => <Widget>[
        MigrationHeader(
          icon: LucideIcons.circleAlert,
          color: context.theme.colors.danger.text,
          title: l10n.editor.legacyTitle,
          subtitle: version == null
              ? l10n.editor.legacyIntroUnknown
              : l10n.editor.legacyIntro(version: version),
        ),
        if (controller.summary case final summary?)
          MigrationCard(
            children: [
              MigrationSummaryRow(
                label: l10n.editor.legacyDatabaseSize,
                value: _bytes(summary.databaseBytes),
              ),
              MigrationSummaryRow(
                label: l10n.editor.legacyMedia,
                value: l10n.editor.legacyMediaSummary(
                  count: summary.mediaCount,
                  size: _bytes(summary.mediaBytes),
                ),
              ),
            ],
          )
        else
          const MProgressBar(),
        MButton(
          label: l10n.editor.legacyExport,
          onPressed: controller.busy ? null : controller.export,
        ),
        abandon,
        exit,
      ],
      LegacyPhase.exporting => <Widget>[
        MigrationHeader(
          icon: LucideIcons.database,
          color: context.theme.colors.accentText,
          title: l10n.editor.legacyExporting,
          subtitle: l10n.editor.legacyProgress(
            done: controller.completed,
            total: controller.total,
          ),
        ),
        MProgressBar(
          value: controller.total == 0
              ? null
              : controller.completed / controller.total,
        ),
        MigrationFootnote(text: l10n.editor.legacyKeepOpen),
        MButton(
          variant: .plain,
          label: l10n.common.cancel,
          onPressed: controller.cancelRequested ? null : controller.cancel,
        ),
      ],
      LegacyPhase.generated => <Widget>[
        MigrationHeader(
          icon: LucideIcons.fileText,
          color: context.theme.colors.accentText,
          title: l10n.editor.legacyGenerated,
          subtitle: l10n.editor.legacyGeneratedNote,
        ),
        MigrationCard(
          children: [
            MigrationStepRow(
              icon: LucideIcons.fileText,
              title: archiveName,
              subtitle: _bytes(controller.archiveBytes),
            ),
          ],
        ),
        // After sharing, "I've saved it" becomes the primary action.
        if (controller.shared) ...[
          MButton(
            label: l10n.editor.legacyShareConfirmed,
            onPressed: controller.busy ? null : controller.markSaved,
          ),
          MButton(
            variant: .outlined,
            label: l10n.editor.legacyShare,
            onPressed: controller.busy ? null : _share,
          ),
        ] else
          MButton(
            label: l10n.editor.legacyShare,
            onPressed: controller.busy ? null : _share,
          ),
        abandon,
      ],
      LegacyPhase.saved => <Widget>[
        MigrationHeader(
          icon: LucideIcons.circleCheck,
          color: context.theme.colors.accentText,
          title: l10n.editor.legacySaved,
          subtitle: l10n.editor.legacySharedVerified(name: archiveName),
        ),
        MigrationCard(
          children: [
            for (final step in [
              l10n.editor.legacyRecoverOne,
              l10n.editor.legacyRecoverTwo,
              l10n.editor.legacyRecoverThree,
              l10n.editor.legacyRecoverFour,
            ])
              MigrationStepRow(icon: LucideIcons.fileText, title: step),
          ],
        ),
        MButton(
          variant: .outlined,
          label: l10n.editor.legacyOpenReleases,
          onPressed: _openReleases,
        ),
        MButton(
          label: l10n.editor.legacyFinishExit,
          onPressed: controller.busy ? null : widget.quit,
        ),
        abandon,
      ],
      LegacyPhase.exportFailed => <Widget>[
        MigrationHeader(
          icon: LucideIcons.circleAlert,
          color: context.theme.colors.danger.text,
          title: l10n.editor.legacyExportFailed,
          subtitle: switch (controller.error) {
            LegacyExportInsufficientSpace() => l10n.editor.legacySpaceError,
            LegacyExportFileTooLarge(:final path) =>
              l10n.editor.legacyLargeFile(name: p.basename(path)),
            _ => l10n.editor.legacyExportError,
          },
        ),
        MButton(
          label: l10n.editor.migrationRetry,
          onPressed: controller.busy ? null : controller.export,
        ),
        abandon,
        exit,
      ],
      LegacyPhase.probeFailed => <Widget>[
        MigrationHeader(
          icon: LucideIcons.circleAlert,
          color: context.theme.colors.danger.text,
          title: l10n.editor.legacyProbeFailed,
          subtitle: l10n.editor.legacyProbeNote,
        ),
        MButton(
          label: l10n.editor.migrationRetry,
          onPressed: controller.busy
              ? null
              : () => controller.retryGuard(widget.resumeStartup),
        ),
        exit,
      ],
    };
    return PopScope(
      canPop: false,
      child: MScaffold(
        body: SafeArea(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            itemCount: children.length,
            itemBuilder: (context, index) => children[index],
            separatorBuilder: (_, _) => const SizedBox(height: 12),
          ),
        ),
      ),
    );
  }
}
