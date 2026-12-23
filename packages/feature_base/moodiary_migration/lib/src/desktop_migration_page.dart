import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show ServicesBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:mui/mui.dart';
import 'package:path/path.dart' as p;

import 'legacy_data_gate.dart';
import 'migration_controller.dart';
import 'migration_providers.dart';
import 'migration_stage.dart';

class DesktopMigrationPage extends ConsumerStatefulWidget {
  const DesktopMigrationPage({required this.resumeStartup, super.key});

  final Future<void> Function() resumeStartup;

  @override
  ConsumerState<DesktopMigrationPage> createState() =>
      _DesktopMigrationPageState();
}

class _DesktopMigrationPageState extends ConsumerState<DesktopMigrationPage> {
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
    await AttachmentLauncher.openPath(path, mime: 'text/plain');
  }

  Future<bool> _deliverArchive(String path) async {
    var cancelled = false;
    late final Future<bool> delivery;
    final finish = TransferScope.begin(
      context,
      .backup,
      cancel: () async {
        cancelled = true;
        await delivery;
      },
    );
    try {
      delivery = FileDelivery.save(
        File(path),
        p.basename(path),
        canDeliver: () => mounted && !cancelled,
      );
      return await delivery && mounted && !cancelled;
    } finally {
      finish?.call();
    }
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
        quit: () =>
            unawaited(ServicesBinding.instance.exitApplication(.cancelable)),
      );
    }
    return DesktopMigrationContent(
      view: MigrationView(
        phase: controller.phase,
        stages: List.unmodifiable(controller.stages),
        completed: Set.unmodifiable(controller.completed),
        active: controller.activeStage,
        failed: controller.failedStage,
        done: controller.done,
        total: controller.total,
        failures: controller.editorFailed,
        diaries: controller.summaryDiaries,
        categories: controller.summaryCategories,
        start: _run,
        shareLog: controller.logPath == null ? null : _shareLog,
      ),
    );
  }
}

class MigrationView {
  const MigrationView({
    required this.phase,
    required this.stages,
    required this.completed,
    required this.active,
    required this.failed,
    required this.done,
    required this.total,
    required this.failures,
    required this.diaries,
    required this.categories,
    required this.start,
    required this.shareLog,
  });

  final MigrationPhase phase;
  final List<MigrationStage> stages;
  final Set<MigrationStage> completed;
  final MigrationStage? active;
  final MigrationStage? failed;
  final int done;
  final int total;
  final int failures;
  final int diaries;
  final int categories;
  final VoidCallback start;
  final VoidCallback? shareLog;
}

class DesktopMigrationContent extends StatelessWidget {
  const DesktopMigrationContent({super.key, required this.view});
  final MigrationView view;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final c = theme.colors;
    final type = theme.typography;
    final (icon, title, subtitle) = switch (view.phase) {
      .landing => (
        LucideIcons.database,
        context.l10n.editor.migrationTitle,
        context.l10n.editor.migrationContentIntro,
      ),
      .running => (
        LucideIcons.refreshCw,
        context.l10n.editor.migrationRunningTitle,
        context.l10n.editor.migrationDesktopIntro,
      ),
      .failed when view.failures > 0 => (
        LucideIcons.circleAlert,
        context.l10n.editor.migrationFailedTitle,
        context.l10n.editor.migrationFailedSubtitle(count: view.failures),
      ),
      .failed => (
        LucideIcons.circleAlert,
        context.l10n.editor.migrationErrorTitle,
        context.l10n.editor.migrationErrorSubtitle,
      ),
      .done => (
        LucideIcons.circleCheck,
        context.l10n.editor.migrationDoneTitle,
        context.l10n.editor.migrationContentDoneSubtitle,
      ),
    };
    final stages = <MigrationStage?>[...view.stages, null];
    return MScaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 0, 32, 64),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              spacing: 28,
              children: [
                Column(
                  spacing: 8,
                  children: [
                    Icon(
                      icon,
                      size: 32,
                      color: view.phase == .failed ? c.danger.text : c.text,
                    ),
                    Text(
                      title,
                      style: type.titleLarge.emphasized.text,
                      textAlign: .center,
                    ),
                    Text(
                      subtitle,
                      style: type.bodyMedium.textMuted,
                      textAlign: .center,
                    ),
                  ],
                ),
                if (view.phase == .done) ...[
                  Text(
                    '${context.l10n.editor.migrationSummaryDiaries} ${context.l10n.editor.migrationSummaryDiariesCount(count: view.diaries)} · ${context.l10n.editor.migrationSummaryCategories} ${context.l10n.editor.migrationSummaryCategoriesCount(count: view.categories)}',
                    style: type.bodyMedium.text,
                  ),
                  MButton(
                    label: context.l10n.editor.migrationEnter,
                    onPressed: () => const DiaryHomeRoute().go(context),
                  ),
                ] else ...[
                  Column(
                    children: [
                      for (final (index, stage) in stages.indexed) ...[
                        if (index > 0) const MListDivider(indent: 38),
                        _step(context, stage),
                      ],
                    ],
                  ),
                  if (view.phase != .running)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        MButton(
                          variant: .tonal,
                          label: context.l10n.editor.migrationExit,
                          onPressed: () => ServicesBinding.instance
                              .exitApplication(.cancelable),
                        ),
                        if (view.shareLog case final share?)
                          MButton(
                            variant: .tonal,
                            label: context.l10n.editor.migrationShareLog,
                            onPressed: share,
                          ),
                        MButton(
                          label: view.phase == .landing
                              ? context.l10n.editor.migrationStart
                              : context.l10n.editor.migrationRetry,
                          onPressed: view.start,
                        ),
                      ],
                    ),
                  Row(
                    mainAxisAlignment: .center,
                    spacing: 6,
                    children: [
                      Icon(LucideIcons.shield, size: 14, color: c.textMuted),
                      Flexible(
                        child: Text(
                          view.phase == .failed
                              ? context.l10n.editor.migrationFailedNote
                              : view.phase == .running
                              ? context.l10n.editor.migrationDesktopNote
                              : context.l10n.editor.migrationLandingNote,
                          style: type.bodySmall.textMuted,
                          textAlign: .center,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _step(BuildContext context, MigrationStage? stage) {
    final theme = context.theme;
    final type = theme.typography;
    final c = theme.colors;
    final completed = view.completed.contains(stage);
    final current =
        view.active ??
        view.stages.where((s) => !view.completed.contains(s)).firstOrNull;
    final active = view.phase == .running && stage == current;
    final failed = view.phase == .failed && stage == view.failed;
    final pending = !active && !completed && !failed && view.phase != .landing;
    final (title, description) = switch (stage) {
      .editor => (
        context.l10n.editor.migrationStepEditor,
        completed
            ? context.l10n.editor.migrationConverted
            : context.l10n.editor.migrationStepEditorDesc,
      ),
      .content => (
        context.l10n.editor.migrationStepContent,
        active
            ? context.l10n.editor.migrationUpgrading
            : context.l10n.editor.migrationStepContentDesc,
      ),
      null => (
        context.l10n.editor.migrationVerify,
        context.l10n.editor.migrationVerifyDetail,
      ),
    };
    return Opacity(
      opacity: pending ? theme.states.disabledOpacity : 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        child: Column(
          spacing: 10,
          children: [
            Row(
              spacing: 12,
              children: [
                if (active)
                  const MSpinner(size: 18)
                else
                  Icon(
                    failed
                        ? LucideIcons.circleAlert
                        : completed
                        ? LucideIcons.circleCheck
                        : LucideIcons.circle,
                    size: 18,
                    color: failed
                        ? c.danger.text
                        : completed
                        ? c.success.text
                        : c.textMuted,
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: .start,
                    spacing: 2,
                    children: [
                      Text(
                        title,
                        style: active
                            ? type.bodyMedium.emphasized.text
                            : type.labelLarge.text,
                      ),
                      Text(description, style: type.bodySmall.textMuted),
                    ],
                  ),
                ),
                if (active && view.total > 0)
                  Text(
                    '${view.done} / ${view.total}',
                    style: type.bodySmall.emphasized.text.tabular,
                  )
                else if (failed || pending || completed)
                  Text(
                    failed
                        ? context.l10n.editor.migrationStageFailed
                        : completed
                        ? context.l10n.editor.migrationStageDone
                        : context.l10n.editor.migrationWaiting,
                    style: completed
                        ? type.bodySmall.emphasized.withColor(c.success.text)
                        : failed
                        ? type.bodySmall.withColor(c.danger.text)
                        : type.bodySmall.textMuted,
                  ),
              ],
            ),
            if (active)
              Padding(
                padding: const EdgeInsets.only(left: 30),
                child: MProgressBar(
                  height: 4,
                  value: view.total > 0 ? view.done / view.total : null,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
