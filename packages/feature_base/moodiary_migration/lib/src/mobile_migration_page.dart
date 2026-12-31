import 'dart:async';

import 'package:flutter/services.dart' show SystemNavigator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:mui/mui.dart';
import 'package:share_plus/share_plus.dart';

import 'legacy_data_gate.dart';
import 'migration_controller.dart';
import 'migration_providers.dart';
import 'migration_stage.dart';
import 'migration_widgets.dart';

class MobileMigrationPage extends ConsumerStatefulWidget {
  const MobileMigrationPage({required this.resumeStartup, super.key});

  final Future<void> Function() resumeStartup;

  @override
  ConsumerState<MobileMigrationPage> createState() =>
      _MobileMigrationPageState();
}

class _MobileMigrationPageState extends ConsumerState<MobileMigrationPage> {
  late final controller = MigrationController(
    ref.read(startupMigrationCoordinatorProvider),
    readDiaries: () => ref.read(diaryRepositoryProvider),
    readCategories: () => ref.read(categoryRepositoryProvider),
  )..addListener(_refresh);

  void _refresh() => setState(() {});

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  bool _homePending = false;

  Future<void> _run() async {
    if (await controller.run() && mounted) setState(() => _homePending = true);
  }

  Future<void> _resumeStartup() async {
    if (await controller.resumeStartup(widget.resumeStartup) && mounted) {
      setState(() => _homePending = true);
    }
  }

  Future<void> _shareLog() async {
    final path = controller.logPath;
    if (path == null) return;
    await SharePlus.instance.share(
      ShareParams(files: [XFile(path, mimeType: 'text/plain')]),
    );
  }

  Future<bool> _deliverArchive(String path) async {
    final result = await SharePlus.instance.share(
      ShareParams(files: [XFile(path, mimeType: 'application/zip')]),
    );
    return result.status != ShareResultStatus.dismissed;
  }

  @override
  Widget build(BuildContext context) {
    if (_homePending && ModalRoute.isCurrentOf(context) == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            !_homePending ||
            ModalRoute.of(context)?.isCurrent != true) {
          return;
        }
        _homePending = false;
        const DiaryHomeRoute().go(context);
      });
    }
    final gate = ref.watch(migrationGateProvider);
    if (controller.legacyGate || !gate.canStartData) {
      return LegacyDataGate(
        resumeStartup: _resumeStartup,
        deliver: _deliverArchive,
        quit: () => unawaited(SystemNavigator.pop()),
      );
    }
    return MScaffold(
      body: SafeArea(
        child: Padding(
          padding: const .symmetric(horizontal: 24),
          child: switch (controller.phase) {
            .landing => _buildLanding(context),
            .running => _buildRunning(context),
            .failed => _buildFailed(context),
            .done => _buildDone(context),
          },
        ),
      ),
    );
  }

  static IconData _stageIcon(MigrationStage stage) => switch (stage) {
    .editor => LucideIcons.fileText,
    .content => LucideIcons.fileCog,
  };

  String _stageTitle(BuildContext context, MigrationStage stage) =>
      switch (stage) {
        .editor => context.l10n.migration.stepEditor,
        .content => context.l10n.migration.stepContent,
      };

  String _stageDescription(BuildContext context, MigrationStage stage) =>
      switch (stage) {
        .editor => context.l10n.migration.stepEditorDesc,
        .content => context.l10n.migration.stepContentDesc,
      };

  Widget _buildLanding(BuildContext context) {
    final theme = context.theme;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        MigrationHeader(
          icon: LucideIcons.database,
          color: theme.colors.accentText,
          title: l10n.migration.title,
          subtitle: l10n.migration.contentIntro,
        ),
        const SizedBox(height: 32),
        MigrationCard(
          children: [
            for (final stage in controller.stages)
              MigrationStepRow(
                icon: _stageIcon(stage),
                title: _stageTitle(context, stage),
                subtitle: _stageDescription(context, stage),
              ),
          ],
        ),
        const Spacer(),
        SizedBox(
          height: 48,
          child: MButton(label: l10n.migration.start, onPressed: _run),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 48,
          child: MButton(
            variant: .plain,
            label: l10n.migration.exit,
            onPressed: SystemNavigator.pop,
          ),
        ),
        MigrationFootnote(text: l10n.migration.landingNote),
      ],
    );
  }

  Widget _buildRunning(BuildContext context) {
    final theme = context.theme;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        MigrationHeader(
          icon: LucideIcons.refreshCw,
          color: theme.colors.accentText,
          title: l10n.migration.runningTitle,
          subtitle: l10n.migration.runningSubtitle,
        ),
        const SizedBox(height: 32),
        MigrationCard(
          children: [
            for (final stage in controller.stages)
              if (controller.completed.contains(stage))
                MigrationStepRow(
                  icon: LucideIcons.circleCheck,
                  title: _stageTitle(context, stage),
                  trailing: l10n.migration.stageDone,
                )
              else if (stage == controller.activeStage)
                MigrationStepRow(
                  icon: _stageIcon(stage),
                  title: _stageTitle(context, stage),
                  trailing: '${controller.done} / ${controller.total}',
                  progress: controller.total == 0
                      ? null
                      : controller.done / controller.total,
                  showProgress: true,
                )
              else
                MigrationStepRow(
                  icon: _stageIcon(stage),
                  title: _stageTitle(context, stage),
                  trailing: l10n.migration.stagePending,
                ),
          ],
        ),
        const Spacer(),
        MigrationFootnote(text: l10n.migration.dataSafeNote),
      ],
    );
  }

  Widget _buildFailed(BuildContext context) {
    final theme = context.theme;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        MigrationHeader(
          icon: LucideIcons.circleAlert,
          color: theme.colors.danger.text,
          title: controller.editorFailed > 0
              ? l10n.migration.failedTitle
              : l10n.migration.errorTitle,
          subtitle: controller.editorFailed > 0
              ? l10n.migration.failedSubtitle(count: controller.editorFailed)
              : l10n.migration.errorSubtitle,
        ),
        const SizedBox(height: 32),
        MigrationCard(
          children: [
            for (final stage in controller.stages)
              if (stage == controller.failedStage)
                MigrationStepRow(
                  icon: LucideIcons.circleAlert,
                  iconColor: theme.colors.danger.text,
                  title: _stageTitle(context, stage),
                  trailing: stage == .editor && controller.editorFailed > 0
                      ? l10n.migration.stageFailedCount(
                          count: controller.editorFailed,
                        )
                      : l10n.migration.stageFailed,
                  trailingError: true,
                )
              else if (controller.completed.contains(stage))
                MigrationStepRow(
                  icon: LucideIcons.circleCheck,
                  title: _stageTitle(context, stage),
                  trailing: l10n.migration.stageDone,
                )
              else
                MigrationStepRow(
                  icon: _stageIcon(stage),
                  title: _stageTitle(context, stage),
                  trailing: l10n.migration.stagePending,
                ),
          ],
        ),
        const Spacer(),
        SizedBox(
          height: 48,
          child: MButton(label: l10n.migration.retry, onPressed: _run),
        ),
        if (controller.logPath != null) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 48,
            child: MButton(
              variant: .outlined,
              label: l10n.migration.shareLog,
              onPressed: _shareLog,
              icon: const Icon(LucideIcons.share2, size: 18),
            ),
          ),
        ],
        const SizedBox(height: 8),
        SizedBox(
          height: 48,
          child: MButton(
            variant: .plain,
            label: l10n.migration.exit,
            onPressed: SystemNavigator.pop,
          ),
        ),
        MigrationFootnote(text: l10n.migration.failedNote),
      ],
    );
  }

  Widget _buildDone(BuildContext context) {
    final theme = context.theme;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        MigrationHeader(
          icon: LucideIcons.circleCheck,
          color: theme.colors.accentText,
          title: l10n.migration.doneTitle,
          subtitle: l10n.migration.contentDoneSubtitle,
        ),
        const SizedBox(height: 32),
        MigrationCard(
          children: [
            MigrationSummaryRow(
              label: l10n.migration.summaryDiaries,
              value: l10n.migration.summaryDiariesCount(
                count: controller.summaryDiaries,
              ),
            ),
            MigrationSummaryRow(
              label: l10n.migration.summaryCategories,
              value: l10n.migration.summaryCategoriesCount(
                count: controller.summaryCategories,
              ),
            ),
          ],
        ),
        const Spacer(),
        SizedBox(
          height: 48,
          child: MButton(
            label: l10n.migration.enter,
            onPressed: () => const DiaryHomeRoute().go(context),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
