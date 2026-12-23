import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_sync/src/application/sync_controller.dart';
import 'package:moodiary_sync/src/application/sync_log_runs.dart';
import 'package:moodiary_sync/src/application/sync_stats_controller.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';
import 'package:moodiary_sync/src/presentation/status/sync_labels.dart';
import 'package:moodiary_sync/src/presentation/widget/desktop_sync_action.dart';

import 'sync_log_controller.dart';
import 'sync_log_widgets.dart';

class DesktopSyncLogPage extends ConsumerStatefulWidget {
  const DesktopSyncLogPage({super.key});

  @override
  ConsumerState<DesktopSyncLogPage> createState() => _DesktopSyncLogPageState();
}

class _DesktopSyncLogPageState extends ConsumerState<DesktopSyncLogPage> {
  late final SyncLogController controller;

  @override
  void initState() {
    super.initState();
    controller = SyncLogController(ref.read(syncLoggerProvider))
      ..start()
      ..addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _pickDay(BuildContext anchorContext) async {
    final picked = await pickLogDay(anchorContext, controller);
    if (picked != null &&
        mounted &&
        !controller.sameDay(picked, controller.selectedDay)) {
      await controller.loadDay(picked);
    }
  }

  Future<void> _clearLogs() async {
    final confirmed = await confirmClearLogs(context);
    if (!mounted || !confirmed) return;
    await controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(syncControllerProvider, (prev, next) {
      if (prev?.isRunning == true && !next.isRunning) {
        ref.invalidate(syncStatsProvider);
      }
    });
    final entries = groupSyncRuns(controller.events)
        .where((entry) => !controller.problemsOnly || entry.hasProblem)
        .toList();
    final stats = ref.watch(syncStatsProvider);
    final value = stats.value;
    final status = ref.watch(syncControllerProvider);
    final type = context.theme.typography;
    final backend = ref.watch(activeSyncProviderTypeProvider);
    final ready = ref.watch(syncBackendReadyProvider).value ?? false;
    final headline = status.isRunning
        ? context.l10n.sync.statusRunning
        : !ready
        ? context.l10n.sync.backupSyncWebdavNoOption
        : syncHealthShort(context.l10n, status.health);
    return DesktopSettingsPage(
      title: context.l10n.sync.logEntry,
      parents: [context.l10n.app.settingsSyncAndBackup],
      action: const DesktopSyncAction(),
      slivers: [
        MSliverSettingGroup(
          first: true,
          title: context.l10n.sync.remoteOverview,
          trailing: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 230),
            child: Text(
              [backend.label, ?headline].join(' · '),
              maxLines: 2,
              overflow: .ellipsis,
              style: status.health.isBad
                  ? type.bodySmall.dangerText
                  : type.bodySmall.textMuted,
            ),
          ),
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: 8,
                top: 8,
                bottom: 8,
              ),
              child: Row(
                children: [
                  for (final (label, count) in [
                    (context.l10n.sync.rowDiary, value?.remoteDiaries),
                    (context.l10n.sync.rowCategory, value?.remoteCategories),
                    (context.l10n.sync.rowTag, value?.remoteTags),
                    (context.l10n.sync.rowMedia, value?.remoteMedia),
                  ])
                    Expanded(
                      child: Column(
                        crossAxisAlignment: .start,
                        spacing: 4,
                        children: [
                          Text(label, style: type.bodySmall.textMuted),
                          Text(
                            count?.toString() ?? '—',
                            style: type.headlineSmall.emphasized.text.tabular,
                          ),
                        ],
                      ),
                    ),
                  SyncProbeButton(
                    icon: LucideIcons.refreshCw,
                    enabled: ready,
                    onProbed: () => ref.invalidate(syncStatsProvider),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (stats.hasError || value?.remoteError != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const .symmetric(horizontal: 8),
              child: Text(
                value?.remoteError ?? context.l10n.common.loadFailed,
                style: type.bodySmall.dangerText,
              ),
            ),
          ),
        MSliverSettingGroup(
          title: context.l10n.sync.eventHistory,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Wrap(
                alignment: .spaceBetween,
                crossAxisAlignment: .center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Builder(
                    builder: (anchor) => MButton(
                      variant: .link,
                      icon: const Icon(LucideIcons.chevronDown, size: 14),
                      label: [
                        if (controller.viewingToday) context.l10n.sync.logToday,
                        formatDesktopFullDate(context, controller.selectedDay),
                      ].join(' · '),
                      onPressed: () => _pickDay(anchor),
                    ),
                  ),
                  MChip(
                    label: context.l10n.sync.logFilterProblems,
                    selected: controller.problemsOnly,
                    onTap: controller.toggleFilter,
                  ),
                  MButton(
                    variant: .link,
                    foregroundColor: context.theme.colors.danger.text,
                    label: context.l10n.sync.logClear,
                    onPressed: controller.loading ? null : _clearLogs,
                  ),
                ],
              ),
            ),
          ],
        ),
        if (controller.loading)
          const SliverToBoxAdapter(child: Center(child: MSpinner()))
        else if (entries.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: MEmptyState(
                icon: LucideIcons.cloudSync,
                title: context.l10n.sync.logEmpty,
              ),
            ),
          )
        else
          SliverList.separated(
            itemCount: entries.length,
            separatorBuilder: (_, _) => const MListDivider(),
            itemBuilder: (_, index) => switch (entries[index]) {
              final SyncLogRun run => SyncRunLine(run: run),
              final SyncLogSingle single => SyncSingleLine(event: single.event),
            },
          ),
      ],
    );
  }
}
