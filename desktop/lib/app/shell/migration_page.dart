import 'package:flutter/services.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_migration/moodiary_migration.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:mui/mui.dart';

class DesktopMigrationPage extends StatelessWidget {
  const DesktopMigrationPage({super.key, required this.view});
  final MigrationView view;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final c = theme.colors;
    final type = theme.typography;
    final e = context.l10n.editor;
    final d = context.l10n.desktop;
    final (icon, title, subtitle) = switch (view.phase) {
      .landing => (
        LucideIcons.database,
        e.migrationTitle,
        e.migrationContentIntro,
      ),
      .running => (
        LucideIcons.refreshCw,
        e.migrationRunningTitle,
        d.migrationIntro,
      ),
      .failed when view.failures > 0 => (
        LucideIcons.circleAlert,
        e.migrationFailedTitle,
        e.migrationFailedSubtitle(count: view.failures),
      ),
      .failed => (
        LucideIcons.circleAlert,
        e.migrationErrorTitle,
        e.migrationErrorSubtitle,
      ),
      .done => (
        LucideIcons.circleCheck,
        e.migrationDoneTitle,
        e.migrationContentDoneSubtitle,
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
                    '${e.migrationSummaryDiaries} ${e.migrationSummaryDiariesCount(count: view.diaries)} · ${e.migrationSummaryCategories} ${e.migrationSummaryCategoriesCount(count: view.categories)}',
                    style: type.bodyMedium.text,
                  ),
                  MButton(
                    label: e.migrationEnter,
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
                          label: e.migrationExit,
                          onPressed: () => ServicesBinding.instance
                              .exitApplication(.cancelable),
                        ),
                        if (view.shareLog case final share?)
                          MButton(
                            variant: .tonal,
                            label: e.migrationShareLog,
                            onPressed: share,
                          ),
                        MButton(
                          label: view.phase == .landing
                              ? e.migrationStart
                              : e.migrationRetry,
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
                              ? e.migrationFailedNote
                              : view.phase == .running
                              ? d.migrationNote
                              : e.migrationLandingNote,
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
    final e = context.l10n.editor;
    final d = context.l10n.desktop;
    final completed = view.completed.contains(stage);
    final current =
        view.active ??
        view.stages.where((s) => !view.completed.contains(s)).firstOrNull;
    final active = view.phase == .running && stage == current;
    final failed = view.phase == .failed && stage == view.failed;
    final pending = !active && !completed && !failed && view.phase != .landing;
    final (title, description) = switch (stage) {
      .editor => (
        e.migrationStepEditor,
        completed ? d.converted : e.migrationStepEditorDesc,
      ),
      .content => (
        e.migrationStepContent,
        active ? d.upgrading : e.migrationStepContentDesc,
      ),
      null => (d.verify, d.verifyDetail),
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
                        ? e.migrationStageFailed
                        : completed
                        ? e.migrationStageDone
                        : d.waiting,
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
