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
        const SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          sliver: CloudStatusCard(),
        ),
        const _DesktopRemoteSection(),
        const _DesktopEncryptionSection(),
        MSliverSettingGroup(
          title: t.sync.autoSection,
          children: [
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
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            sliver: SliverToBoxAdapter(
              child: MCallout(
                level: .warning,
                message: t.sync.pollIntervalNote,
              ),
            ),
          ),
        const _LanSection(),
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
        variant: .dangerSubtle,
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

class _DesktopEncryptionSection extends ConsumerWidget {
  const _DesktopEncryptionSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.l10n;
    final busy = ref.watch(syncOperationBusyProvider);
    final status = ref.watch(syncControllerProvider);
    final state = ref.watch(cloudStatusProvider).asData?.value;
    final local = ref.watch(hasLocalDekProvider);
    final hasDek = busy ? local.value : local.asData?.value;
    final encrypted = switch (state?.kind) {
      .encrypted => true,
      .plain => false,
      _ => hasDek ?? false,
    };
    final needsAction =
        state != null && (!state.ready || state.needsLocalPassword);
    final String subtitle;
    if (status.isRunning) {
      subtitle = t.desktop.syncEditKeyAfterSync;
    } else if (busy) {
      subtitle = t.sync.cloudBusy;
    } else if (state == null || hasDek == null) {
      subtitle = t.sync.cloudUnknown;
    } else if (needsAction) {
      subtitle =
          '${t.sync.cloudNeedsAction} · ${state.needsLocalPassword ? t.sync.cloudWrap : state.message}';
    } else {
      subtitle = encrypted ? t.sync.encrypted : t.sync.notEncrypted;
    }

    final canChangePassword =
        !busy &&
        state != null &&
        hasDek != null &&
        state.kind == .encrypted &&
        state.envelope?.keyId != null;
    final canResetCloud =
        !busy &&
        state != null &&
        hasDek != null &&
        (hasDek ||
            actionsFor(state, hasDek: hasDek).contains(CloudAction.reset));

    return MSliverSettingGroup(
      title: t.sync.encryptionSection,
      children: [
        MListTile.switchTile(
          title: t.sync.e2eTitle,
          subtitle: subtitle,
          value: encrypted,
          busy: busy && !status.isRunning,
          onChanged: busy || state == null || hasDek == null || needsAction
              ? null
              : (on) => runCloudAction(
                  context,
                  ref,
                  state,
                  on ? .enable : .disable,
                ),
        ),
        if (canChangePassword)
          MListTile(
            title: t.sync.keyChangeAction,
            subtitle: t.sync.keyChangeSubtitle,
            trailing: MButton(
              variant: .neutral,
              label: t.sync.keyChangeAction,
              onPressed: () => changeCloudPassword(context, ref, state),
            ),
            onTap: () => changeCloudPassword(context, ref, state),
          ),
        if (canResetCloud)
          MListTile(
            title: t.sync.keyResetAction,
            subtitle: t.sync.cloudResetHint,
            trailing: MButton(
              variant: .dangerSubtle,
              label: t.sync.keyResetAction,
              onPressed: () => runCloudAction(context, ref, state, .reset),
            ),
            onTap: () => runCloudAction(context, ref, state, .reset),
          ),
      ],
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
    final backend = ref.watch(activeSyncBackendProvider);
    final id = backend.persistentBackendId;
    final report = status.last?.report;
    final migrated = ref.watch(kvValueProvider(MoodiaryKVs.syncMigrated));
    if (migrated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && MoodiaryKVs.syncMigrated.get() == true) {
          MoodiaryKVs.syncMigrated.set(false);
          toast.info(message: l10n.sync.cloudOther);
        }
      });
    }

    Future<void> configure() async {
      if (!await AppAuth.verify(context, .syncConfig) || !context.mounted) {
        return;
      }
      final ok = current == .webdav
          ? await WebDavFormSheet.show(context, ref)
          : await S3FormSheet.show(context, ref);
      if (ok == true && mounted) {
        ref.invalidate(cloudStatusProvider);
      }
    }

    final short = syncHealthShort(t, status.health);
    final since = status.healthSince;
    final healthLabel = !configured
        ? t.sync.backupSyncWebdavNoOption
        : short == null
        ? t.common.configured
        : status.health.isBad && since != null
        ? '$short（${TimeFormat.clock(since)}）'
        : short;

    return MSliverSettingGroup(
      first: true,
      title: t.sync.cloudSection,
      children: [
        if (report != null &&
            report.destination == id &&
            report.rejected.isNotEmpty)
          MListTile(
            title: t.sync.cloudRejected(count: report.rejected.length),
            subtitle: t.sync.cloudSource,
          ),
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
              ? Row(
                  mainAxisSize: .min,
                  children: [
                    if (short != null) ...[
                      StatusDot(
                        color: syncHealthColor(
                          context.theme.colors,
                          status.health,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: _DestinationLabel(
                        backend: backend,
                        label: healthLabel,
                      ),
                    ),
                  ],
                )
              : Text(t.sync.backupSyncWebdavNoOption),
          trailing: Row(
            mainAxisSize: .min,
            spacing: 8,
            children: [
              MButton(
                variant: configured ? .neutral : .tonal,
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
