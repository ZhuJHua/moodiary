part of 'sync_console_page.dart';

class DesktopSyncLogPage extends SyncConsolePage {
  const DesktopSyncLogPage({super.key});
  @override
  ConsumerState<SyncConsolePage> createState() => _DesktopSyncLogPageState();
}

class _DesktopSyncLogPageState extends _SyncConsolePageState {
  @override
  Widget build(BuildContext context) {
    ref.listen(syncControllerProvider, (prev, next) {
      if (prev?.isRunning == true && !next.isRunning) {
        ref.invalidate(syncStatsProvider);
      }
    });
    final t = context.l10n;
    final entries = groupSyncRuns(_events)
        .where((entry) => !_problemsOnly || entry.hasProblem)
        .toList();
    final stats = ref.watch(syncStatsProvider);
    final value = stats.value;
    final status = ref.watch(syncControllerProvider);
    final type = context.theme.typography;
    final backend = ref.watch(activeSyncProviderTypeProvider);
    final ready = ref.watch(syncBackendReadyProvider).value ?? false;
    final headline = status.isRunning
        ? t.sync.statusRunning
        : !ready
        ? t.sync.backupSyncWebdavNoOption
        : syncHealthShort(t, status.health);
    return DesktopSettingsPage(
      title: t.sync.logEntry,
      parents: [t.desktop.settingsSyncAndBackup],
      action: const DesktopSyncAction(),
      slivers: [
        SliverToBoxAdapter(
          child: MListHeader(
            first: true,
            title: t.desktop.syncRemoteOverview,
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
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                for (final (label, count) in [
                  (t.sync.rowDiary, value?.remoteDiaries),
                  (t.sync.rowCategory, value?.remoteCategories),
                  (t.sync.rowTag, value?.remoteTags),
                  (t.sync.rowMedia, value?.remoteMedia),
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
                _ProbeButton(
                  icon: LucideIcons.refreshCw,
                  enabled: !ref.watch(syncOperationBusyProvider) && ready,
                  onProbed: () => ref.invalidate(syncStatsProvider),
                ),
              ],
            ),
          ),
        ),
        if (stats.hasError || value?.remoteError != null)
          SliverToBoxAdapter(
            child: Text(
              value?.remoteError ?? t.common.loadFailed,
              style: type.bodySmall.dangerText,
            ),
          ),
        SliverToBoxAdapter(
          child: MListHeader(title: t.desktop.syncEventHistory),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Wrap(
              alignment: .spaceBetween,
              crossAxisAlignment: .center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Builder(
                  builder: (anchor) => MButton(
                    variant: .plain,
                    icon: const Icon(LucideIcons.chevronDown, size: 14),
                    label: [
                      if (_viewingToday) t.sync.logToday,
                      TimeFormat.isoDate(_selectedDay),
                    ].join(' · '),
                    onPressed: () => _pickDay(anchor),
                  ),
                ),
                MChip(
                  label: t.sync.logFilterProblems,
                  selected: _problemsOnly,
                  onTap: () => setState(() => _problemsOnly = !_problemsOnly),
                ),
                MButton(
                  variant: .plain,
                  foregroundColor: context.theme.colors.danger.text,
                  label: t.sync.logClear,
                  onPressed: _loading ? null : _clearLogs,
                ),
              ],
            ),
          ),
        ),
        if (_loading)
          const SliverToBoxAdapter(child: Center(child: MSpinner()))
        else if (entries.isEmpty)
          SliverToBoxAdapter(
            child: MEmptyState(
              icon: LucideIcons.cloudSync,
              title: t.sync.logEmpty,
            ),
          )
        else
          SliverList.separated(
            itemCount: entries.length,
            separatorBuilder: (_, _) => const MListDivider(),
            itemBuilder: (_, index) => switch (entries[index]) {
              final SyncLogRun run => _RunLine(run: run),
              final SyncLogSingle single => _SingleLine(event: single.event),
            },
          ),
      ],
    );
  }
}
