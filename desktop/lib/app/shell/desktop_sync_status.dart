part of 'desktop_workspace.dart';

@riverpod
Stream<bool> syncNetworkConnected(Ref ref) async* {
  yield await NetworkStatus.isNetworkConnected();
  yield* NetworkStatus.onlineChanges;
}

SingleActivator _syncShortcut(TargetPlatform platform) =>
    MKeys.primary(LogicalKeyboardKey.keyS, shift: true, platform: platform);

Future<void> _syncNow(BuildContext context, WidgetRef ref) async {
  final result = await triggerManualSync(
    context: context,
    ref: ref,
    canPrompt: () =>
        !desktopWindow.locked.value &&
        (ModalRoute.of(context)?.isCurrent ?? false),
  );
  showManualSyncToast(result);
}

enum _SyncState { off, running, conflict, credentials, offline, failed, idle }

CloudState? _watchAttentionCloudState(WidgetRef ref) {
  final cloud = ref.watch(cloudStatusProvider).asData?.value;
  if (cloud == null) return null;
  if (!cloud.ready) return cloud;
  final hasDek = ref.watch(hasLocalDekProvider).asData?.value ?? false;
  return hasDek && cloud.needsLocalPassword ? cloud : null;
}

_SyncState _watchSyncState(WidgetRef ref) {
  final status = ref.watch(syncControllerProvider);
  if (status.isRunning) return .running;
  if (ref.watch(syncBackendReadyProvider).value != true ||
      status.health == .notConfigured) {
    return .off;
  }
  if (status.health == .keyConflict || _watchAttentionCloudState(ref) != null) {
    return .conflict;
  }
  if (status.health == .authFailed) return .credentials;
  if (ref.watch(syncNetworkConnectedProvider).value == false) return .offline;
  if (status.health == .unreachable) return .failed;
  // The last outcome and timestamp may belong to a previous destination.
  return .idle;
}

class DesktopSyncStatusButton extends ConsumerWidget {
  const DesktopSyncStatusButton({super.key, required this.onSettings});

  final ValueChanged<String> onSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.l10n;
    final state = _watchSyncState(ref);
    final (
      String label,
      IconData? icon,
      MWindowBarStatusTone tone,
    ) = switch (state) {
      .off => (
        t.desktop.syncOff,
        LucideIcons.cloudOff,
        MWindowBarStatusTone.neutral,
      ),
      .running => (t.desktop.syncing, null, MWindowBarStatusTone.busy),
      .credentials || .conflict => (
        t.desktop.syncAttention,
        LucideIcons.triangleAlert,
        MWindowBarStatusTone.warning,
      ),
      .offline => (
        t.desktop.syncOffline,
        LucideIcons.cloudOff,
        MWindowBarStatusTone.neutral,
      ),
      .failed => (
        t.sync.statusFailed,
        LucideIcons.circleAlert,
        MWindowBarStatusTone.danger,
      ),
      .idle => (
        t.sync.statusTitle,
        LucideIcons.cloud,
        MWindowBarStatusTone.neutral,
      ),
    };
    return MWindowBarStatusButton(
      label: label,
      iconOnly: MediaQuery.sizeOf(context).width < 1040,
      icon: icon,
      tone: tone,
      tooltip: state == .off ? t.sync.pageTitle : null,
      onPressed: state == .off ? () => onSettings(BackupSyncRoute.path) : null,
      popoverBuilder: state == .off
          ? null
          : (_) => _SyncPanel(onSettings: onSettings),
    );
  }
}

class _SyncPanel extends ConsumerWidget {
  const _SyncPanel({required this.onSettings});
  final ValueChanged<String> onSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.l10n;
    final theme = context.theme;
    final colors = theme.colors;
    final type = theme.typography;
    final state = _watchSyncState(ref);
    final status = ref.watch(syncControllerProvider);
    final backend = ref.watch(activeSyncProviderTypeProvider).label;
    final busy = ref.watch(syncOperationBusyProvider);
    final auto = ref.watch(kvValueProvider(MoodiaryKVs.autoSync));
    final pending = ref.watch(syncDirtyDiaryIdsProvider).length;
    final millis = ref.watch(kvValueProvider(MoodiaryKVs.lastSyncTime));
    final last = millis > 0
        ? DateTime.fromMillisecondsSinceEpoch(millis)
        : null;
    final detailStyle = type.bodySmall.textMuted.copyWith(
      fontFeatures: const [.tabularFigures()],
    );

    void open(String path) {
      Navigator.of(context).pop();
      onSettings(path);
    }

    Widget title(String text) =>
        Text(text, style: type.bodyMedium.emphasized.text);
    Widget detail(String text) => Text(text, style: detailStyle);
    Widget row(String text, String path) => MInkWell(
      onTap: () => open(path),
      borderRadius: BorderRadius.circular(
        MuiRadius.forHeight(theme.density.controlMd),
      ),
      backgroundColor: MColors.transparent,
      hoverColor: colors.fill,
      pressedColor: colors.fillHover,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: theme.density.controlMd),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: [
              Expanded(child: Text(text, style: type.bodyMedium.text)),
              Icon(LucideIcons.chevronRight, size: 14, color: colors.textMuted),
            ],
          ),
        ),
      ),
    );
    Widget links(String log, String settings) => Column(
      crossAxisAlignment: .stretch,
      children: [
        row(log, SyncLogRoute.path),
        row(settings, BackupSyncRoute.path),
      ],
    );
    Widget action(String label, VoidCallback run) =>
        MButton(label: label, onPressed: busy ? null : run, expand: true);
    Widget panel(List<Widget> children) => Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 10,
      children: children,
    );

    switch (state) {
      case .off:
        return row(t.desktop.syncSettings, BackupSyncRoute.path);
      case .running:
        final activity = status.running!;
        final operation = switch (activity.direction) {
          .push => t.sync.uploading(backend: activity.backendName),
          .pull => t.sync.downloading(backend: activity.backendName),
          .sync => t.sync.syncing(backend: activity.backendName),
        };
        return panel([
          title(status.stopping ? t.sync.stopping : t.sync.statusRunning),
          detail('$operation · ${syncTriggerLabel(t, activity.trigger)}'),
          const MProgressBar(),
          detail(
            status.stopping ? t.sync.stoppingSubtitle : t.sync.stopSubtitle,
          ),
          MInkWell(
            enabled: !status.stopping,
            onTap: status.stopping
                ? null
                : ref.read(syncControllerProvider.notifier).stop,
            borderRadius: BorderRadius.circular(
              MuiRadius.forHeight(theme.density.controlMd),
            ),
            backgroundColor: colors.danger.subtle,
            hoverColor: colors.danger.subtleHover,
            pressedColor: colors.danger.subtlePressed,
            child: SizedBox(
              height: theme.density.controlMd,
              child: Center(
                child: Text(
                  status.stopping ? t.sync.stopping : t.sync.stop,
                  style: type.labelLarge.dangerText,
                ),
              ),
            ),
          ),
          row(t.desktop.syncLiveLog, SyncLogRoute.path),
        ]);
      case .offline:
        return panel([
          title(t.desktop.syncOffline),
          detail(auto ? t.desktop.syncOfflineHint : t.desktop.syncLocalOnly),
          if (pending > 0) detail(t.sync.pendingLocal(count: pending)),
          if (last != null)
            detail(t.sync.lastSync(time: formatDesktopDateTime(context, last))),
          MButton(
            label: t.desktop.syncReconnect,
            variant: .tonal,
            onPressed: () => ref.invalidate(syncNetworkConnectedProvider),
          ),
          row(t.desktop.syncLan, LanReceiveRoute.path),
        ]);
      case .credentials:
      case .conflict:
        final conflict = state == .conflict;
        final attention = conflict ? _watchAttentionCloudState(ref) : null;
        final heading = !conflict
            ? t.sync.healthAuthFailedShort
            : attention == null || attention.kind == .conflict
            ? t.sync.healthKeyConflict
            : attention.needsLocalPassword
            ? t.sync.cloudWrap
            : t.sync.cloudNeedsAction;
        final subtitle = !conflict
            ? t.sync.healthAuthFailed
            : attention == null
            ? t.sync.cloudConflictMessage
            : attention.needsLocalPassword
            ? t.sync.cloudWrapMessage
            : attention.message;
        return panel([
          title(heading),
          detail(subtitle),
          MButton(
            label: conflict
                ? t.desktop.syncEncryptionSettings
                : t.desktop.syncCheckConfig,
            onPressed: () => open(BackupSyncRoute.path),
          ),
          row(t.desktop.syncViewLog, SyncLogRoute.path),
        ]);
      case .failed:
        final since = status.healthSince;
        final summary = [
          if (since != null && status.health.isBad)
            t.sync.healthSince(time: formatDesktopClock(since)),
          if (last != null) t.sync.lastSuccess(time: formatDesktopClock(last)),
          if (pending > 0) t.sync.pendingLocal(count: pending),
        ].join(' · ');
        final message = status.healthDetail;
        return panel([
          title(
            syncHealthTitle(t, status.health, backend: backend) ??
                t.sync.statusFailed,
          ),
          if (summary.isNotEmpty) detail(summary),
          if (message != null && message.isNotEmpty)
            Text(message, style: type.bodySmall.dangerText),
          action(t.desktop.syncRetry, () => _syncNow(context, ref)),
          const MDivider(),
          links(t.desktop.syncViewLog, t.desktop.syncCheckConfig),
        ]);
      case .idle:
        final shortcut = _syncShortcut(theme.platform);
        final check = auto ? ref.watch(autoSyncNextPollAtProvider) : null;
        return CallbackShortcuts(
          bindings: {if (!busy) shortcut: () => _syncNow(context, ref)},
          child: Focus(
            autofocus: true,
            child: panel([
              Row(
                children: [
                  Expanded(child: title(t.sync.statusTitle)),
                  Flexible(
                    child: Text(
                      backend,
                      textAlign: .end,
                      style: type.labelSmall.textMuted,
                    ),
                  ),
                ],
              ),
              _LastSyncLine(last: last, next: check),
              if (pending > 0) detail(t.sync.pendingLocal(count: pending)),
              action(
                '${t.sync.syncNow}  ${MKeys.label(shortcut, platform: theme.platform)}',
                () => _syncNow(context, ref),
              ),
              const MDivider(),
              links(t.sync.logEntry, t.desktop.syncSettings),
            ]),
          ),
        );
    }
  }
}

class _LastSyncLine extends StatefulWidget {
  const _LastSyncLine({required this.last, required this.next});
  final DateTime? last, next;

  @override
  State<_LastSyncLine> createState() => _LastSyncLineState();
}

class _LastSyncLineState extends State<_LastSyncLine> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(_LastSyncLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.next != widget.next) _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    final due = widget.next;
    if (due == null || !due.isAfter(DateTime.now())) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!due.isAfter(DateTime.now())) timer.cancel();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final stamp = widget.last;
    final label = stamp == null
        ? t.sync.neverSynced
        : t.sync.lastSync(time: formatDesktopDateTime(context, stamp));
    final seconds = widget.next?.difference(DateTime.now()).inSeconds ?? 0;
    return Text(
      [
        label,
        if (seconds > 0)
          t.desktop.syncCheck(
            time: seconds < 60
                ? t.sync.nextPollInSeconds(seconds: seconds)
                : t.sync.nextPollIn(
                    minutes: seconds ~/ 60,
                    seconds: seconds % 60,
                  ),
          ),
      ].join(' · '),
      style: context.theme.typography.bodySmall.textMuted.copyWith(
        fontFeatures: const [.tabularFigures()],
      ),
    );
  }
}
