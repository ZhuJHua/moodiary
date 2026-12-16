part of 'backup_sync_page.dart';

class DesktopBackupSyncPage extends ConsumerWidget {
  const DesktopBackupSyncPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.l10n;
    final status = ref.watch(syncControllerProvider);
    final enabled = ref.watch(kvValueProvider(MoodiaryKVs.autoSync));
    final seconds = ref.watch(kvValueProvider(MoodiaryKVs.syncPollInterval));
    String interval(int n) => _AutoSyncSection._fmtInterval(t, n);
    return DesktopSettingsPage(
      title: t.desktop.settingsSyncAndBackup,
      action: const DesktopSyncAction(),
      slivers: [
        if (status.isRunning)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 20),
              child: Column(
                crossAxisAlignment: .stretch,
                spacing: 8,
                children: [
                  Text(
                    status.stopping
                        ? t.sync.stoppingSubtitle
                        : t.sync.statusRunning,
                    style: context.theme.typography.bodyMedium.emphasized.text,
                  ),
                  if (status.running case final activity?)
                    Text(
                      [
                        activity.backendName,
                        syncTriggerLabel(t, activity.trigger),
                        TimeFormat.timeHms(activity.startedAt),
                      ].join(' · '),
                      style: context.theme.typography.bodySmall.textMuted,
                    ),
                  const MProgressBar(),
                ],
              ),
            ),
          ),
        const _DesktopRemoteSection(),
        const _LanSection(),
        MSliverSettingGroup(
          title: t.desktop.syncSecurityAndAuto,
          children: [
            const _DesktopKeyTile(),
            MListTile(
              title: t.sync.autoSync,
              subtitle: t.sync.autoSyncSubtitleDetail(
                interval: interval(seconds),
              ),
              trailing: Row(
                mainAxisSize: .min,
                spacing: 12,
                children: [
                  if (enabled)
                    MSelect<int>(
                      semanticLabel: t.sync.pollInterval,
                      value: seconds,
                      placeholder: interval(seconds),
                      options: [
                        for (final n in _AutoSyncSection._pollPresets)
                          MSelectOption(value: n, label: interval(n)),
                      ],
                      onChanged: MoodiaryKVs.syncPollInterval.set,
                    ),
                  MSwitch(
                    semanticLabel: t.sync.autoSync,
                    value: enabled,
                    onChanged: MoodiaryKVs.autoSync.set,
                  ),
                ],
              ),
            ),
          ],
        ),
        if (enabled && seconds < _AutoSyncSection._frequentThreshold)
          SliverToBoxAdapter(
            child: MCallout(level: .warning, message: t.sync.pollIntervalNote),
          ),
        const _NetworkSection(),
      ],
    );
  }
}

class DesktopSyncAction extends ConsumerWidget {
  const DesktopSyncAction({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.l10n.sync;
    final status = ref.watch(syncControllerProvider);
    final ready = ref.watch(syncBackendReadyProvider).value ?? false;
    final busy = ref.watch(syncOperationBusyProvider);
    if (status.isRunning) {
      return MButton(
        variant: .tonal,
        foregroundColor: context.theme.colors.danger.text,
        label: status.stopping ? t.stopping : t.stop,
        icon: const Icon(LucideIcons.circleStop, size: 16),
        onPressed: status.stopping
            ? null
            : () {
                ref.read(syncControllerProvider.notifier).stop();
                toast.info(message: t.willStop);
              },
      );
    }
    return MButton(
      variant: .tonal,
      label: t.syncNow,
      icon: const Icon(LucideIcons.refreshCw, size: 16),
      onPressed: !ready || busy
          ? null
          : () async {
              final result = await triggerManualSync(
                context: context,
                ref: ref,
                canPrompt: () =>
                    context.mounted &&
                    (ModalRoute.of(context)?.isCurrent ?? false),
              );
              showManualSyncToast(result);
            },
    );
  }
}

class _DesktopKeyTile extends ConsumerWidget {
  const _DesktopKeyTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.l10n;
    final busy = ref.watch(syncOperationBusyProvider);
    final status = ref.watch(syncControllerProvider);
    Future<void> open() async {
      final backend = ref.read(activeSyncBackendProvider);
      final mode = await ref
          .read(syncOperationGuardProvider)
          .tryRun(() => resolveUserKeySheetMode(backend));
      if (context.mounted && mode != null) {
        await showUserKeySheet(context, ref, mode, backend);
      }
    }

    return MListTile(
      title: t.sync.e2eTitle,
      subtitle: status.isRunning ? t.desktop.syncEditKeyAfterSync : null,
      trailing: MButton(
        variant: .tonal,
        label: t.sync.e2eManage,
        onPressed: busy ? null : open,
      ),
      onTap: busy ? null : open,
    );
  }
}

class _DesktopRemoteSection extends _RemoteSection {
  const _DesktopRemoteSection();

  @override
  ConsumerState<_RemoteSection> createState() => _DesktopRemoteSectionState();
}

class _DesktopRemoteSectionState extends _RemoteSectionState {
  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final current = ref.watch(activeSyncProviderTypeProvider);
    final configured = ref.watch(syncBackendReadyProvider).value ?? false;
    final busy = ref.watch(syncOperationBusyProvider);
    final status = ref.watch(syncControllerProvider);
    final millis = ref.watch(kvValueProvider(MoodiaryKVs.lastSyncTime));
    Future<void> configure() async {
      if (!await AppAuth.verify(context, .syncConfig) || !context.mounted) {
        return;
      }
      final ok = current == .webdav
          ? await WebDavFormSheet.show(context, ref)
          : await S3FormSheet.show(context, ref);
      if (ok == true &&
          mounted &&
          ref.read(activeSyncProviderTypeProvider) == current) {
        await _unlockRemoteKey();
      }
    }

    return MSliverSettingGroup(
      first: true,
      title: t.sync.cloudSection,
      children: [
        MListTile.select<SyncProviderType>(
          title: t.sync.method,
          leading: const Icon(LucideIcons.arrowRightLeft),
          value: current,
          options: [
            for (final type in SyncProviderType.values)
              MSelectOption(value: type, label: type.label),
          ],
          onChanged: busy
              ? null
              : (picked) => ref
                    .read(activeSyncProviderTypeProvider.notifier)
                    .select(picked),
        ),
        MListTile(
          title: t.sync.methodConfig(name: current.label),
          leading: Icon(
            current == .webdav ? LucideIcons.cloud : LucideIcons.database,
          ),
          subtitleWidget: configured
              ? _DestinationLabel(
                  backend: ref.watch(activeSyncBackendProvider),
                  label:
                      syncHealthShort(t, status.health) ?? t.common.configured,
                )
              : Text(t.sync.backupSyncWebdavNoOption),
          trailing: Row(
            mainAxisSize: .min,
            spacing: 8,
            children: [
              MButton(
                variant: .tonal,
                label: configured
                    ? t.sync.testConnection
                    : t.desktop.syncConfigureNow,
                onPressed: busy
                    ? null
                    : configured
                    ? _testConnection
                    : configure,
              ),
              const Icon(LucideIcons.chevronRight, size: 16),
            ],
          ),
          onTap: busy ? null : configure,
        ),
        MListTile(
          title: t.sync.logEntry,
          subtitle: status.isRunning
              ? t.desktop.syncLiveLog
              : millis > 0
              ? t.sync.lastSync(
                  time: TimeFormat.listDateTime(
                    .fromMillisecondsSinceEpoch(millis),
                  ),
                )
              : t.sync.neverSynced,
          leading: const Icon(LucideIcons.history),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () => const SyncLogRoute().push(context),
        ),
      ],
    );
  }
}

class _DestinationLabel extends StatelessWidget {
  const _DestinationLabel({required this.backend, required this.label});
  final IRemoteSyncBackend backend;
  final String label;
  @override
  Widget build(BuildContext context) => FutureBuilder(
    key: ObjectKey(backend),
    future: backend.savedOptions(),
    builder: (context, snapshot) {
      final address = snapshot.data?.firstOrNull ?? '';
      final host = Uri.tryParse(
        backend.type == .s3 ? 'https://$address' : address,
      )?.host;
      return Text(
        host == null || host.isEmpty ? label : '$label · $host',
        overflow: .ellipsis,
      );
    },
  );
}
