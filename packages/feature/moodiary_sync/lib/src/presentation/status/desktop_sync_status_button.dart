import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'desktop_sync_status_button.g.dart';

@riverpod
Stream<bool> syncNetworkConnected(Ref ref) async* {
  yield await NetworkStatus.isNetworkConnected();
  yield* NetworkStatus.onlineChanges;
}

SingleActivator desktopSyncShortcut(TargetPlatform platform) =>
    MKeys.primary(LogicalKeyboardKey.keyS, shift: true, platform: platform);

Future<void> syncDesktopNow(
  BuildContext context,
  WidgetRef ref,
  bool Function()? canPrompt,
) async {
  if (!await ref.read(openDiaryRegistryProvider).flushPendingEdits()) {
    toast.error(message: l10n.diary.saveFailed);
    return;
  }
  if (!context.mounted) return;
  final result = await triggerManualSync(
    context: context,
    ref: ref,
    canPrompt: () =>
        (canPrompt?.call() ?? true) &&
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
  const DesktopSyncStatusButton({
    super.key,
    required this.onSettings,
    this.canPrompt,
  });

  final ValueChanged<String> onSettings;
  final bool Function()? canPrompt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = _watchSyncState(ref);
    final (
      String label,
      IconData? icon,
      MWindowBarStatusTone tone,
    ) = switch (state) {
      .off => (
        context.l10n.sync.statusOff,
        LucideIcons.cloudOff,
        MWindowBarStatusTone.neutral,
      ),
      .running => (
        context.l10n.sync.statusSyncing,
        null,
        MWindowBarStatusTone.busy,
      ),
      .credentials || .conflict => (
        context.l10n.sync.statusAttention,
        LucideIcons.triangleAlert,
        MWindowBarStatusTone.warning,
      ),
      .offline => (
        context.l10n.sync.statusOffline,
        LucideIcons.cloudOff,
        MWindowBarStatusTone.neutral,
      ),
      .failed => (
        context.l10n.sync.statusFailed,
        LucideIcons.circleAlert,
        MWindowBarStatusTone.danger,
      ),
      .idle => (
        context.l10n.sync.statusTitle,
        LucideIcons.cloud,
        MWindowBarStatusTone.neutral,
      ),
    };
    return MWindowBarStatusButton(
      label: label,
      iconOnly: MediaQuery.sizeOf(context).width < 1040,
      icon: icon,
      tone: tone,
      tooltip: state == .off ? context.l10n.sync.pageTitle : null,
      onPressed: state == .off ? () => onSettings(BackupSyncRoute.path) : null,
      popoverBuilder: state == .off
          ? null
          : (_) => _SyncPanel(onSettings: onSettings, canPrompt: canPrompt),
    );
  }
}

class _SyncPanel extends ConsumerWidget {
  const _SyncPanel({required this.onSettings, this.canPrompt});
  final ValueChanged<String> onSettings;
  final bool Function()? canPrompt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
    final detailStyle = type.bodySmall.textMuted.tabular;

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
        child: Row(
          children: [
            Expanded(child: Text(text, style: type.bodyMedium.text)),
            Icon(LucideIcons.chevronRight, size: 14, color: colors.textMuted),
          ],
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
        return row(context.l10n.sync.openSettings, BackupSyncRoute.path);
      case .running:
        final activity = status.running!;
        final operation = switch (activity.direction) {
          .push => context.l10n.sync.uploading(backend: activity.backendName),
          .pull => context.l10n.sync.downloading(backend: activity.backendName),
          .sync => context.l10n.sync.syncing(backend: activity.backendName),
        };
        return panel([
          title(
            status.stopping
                ? context.l10n.sync.stopping
                : context.l10n.sync.statusRunning,
          ),
          detail(operation),
          const MProgressBar(),
          detail(
            status.stopping
                ? context.l10n.sync.stoppingSubtitle
                : context.l10n.sync.stopSubtitle,
          ),
          MButton(
            variant: .dangerSubtle,
            label: status.stopping
                ? context.l10n.sync.stopping
                : context.l10n.sync.stop,
            onPressed: status.stopping
                ? null
                : ref.read(syncControllerProvider.notifier).stop,
          ),
          row(context.l10n.sync.viewLiveLog, SyncLogRoute.path),
        ]);
      case .offline:
        return panel([
          title(context.l10n.sync.statusOffline),
          detail(
            auto
                ? context.l10n.sync.offlineHint
                : context.l10n.sync.localOnlyHint,
          ),
          if (pending > 0)
            detail(context.l10n.sync.pendingLocal(count: pending)),
          if (last != null)
            detail(
              context.l10n.sync.lastSync(
                time: formatDesktopDateTime(context, last),
              ),
            ),
          MButton(
            label: context.l10n.sync.reconnectAction,
            variant: .tonal,
            onPressed: () => ref.invalidate(syncNetworkConnectedProvider),
          ),
          row(context.l10n.sync.useLanSync, LanReceiveRoute.path),
        ]);
      case .credentials:
      case .conflict:
        final conflict = state == .conflict;
        final attention = conflict ? _watchAttentionCloudState(ref) : null;
        final heading = !conflict
            ? context.l10n.sync.healthAuthFailedShort
            : attention == null || attention.kind == .conflict
            ? context.l10n.sync.healthKeyConflict
            : attention.needsLocalPassword
            ? context.l10n.sync.cloudWrap
            : context.l10n.sync.cloudNeedsAction;
        final subtitle = !conflict
            ? context.l10n.sync.healthAuthFailed
            : attention == null
            ? context.l10n.sync.cloudConflictMessage
            : attention.needsLocalPassword
            ? context.l10n.sync.cloudWrapMessage
            : attention.message;
        return panel([
          title(heading),
          detail(subtitle),
          MButton(
            label: conflict
                ? context.l10n.sync.openEncryptionSettings
                : context.l10n.sync.checkServerConfig,
            onPressed: () => open(BackupSyncRoute.path),
          ),
          row(context.l10n.sync.viewSyncLog, SyncLogRoute.path),
        ]);
      case .failed:
        final since = status.healthSince;
        final summary = [
          if (since != null && status.health.isBad)
            context.l10n.sync.healthSince(time: formatDesktopClock(since)),
          if (last != null)
            context.l10n.sync.lastSuccess(time: formatDesktopClock(last)),
          if (pending > 0) context.l10n.sync.pendingLocal(count: pending),
        ].join(' · ');
        final message = status.healthDetail;
        return panel([
          title(
            syncHealthTitle(context.l10n, status.health, backend: backend) ??
                context.l10n.sync.statusFailed,
          ),
          if (summary.isNotEmpty) detail(summary),
          if (message != null && message.isNotEmpty)
            Text(message, style: type.bodySmall.dangerText),
          action(
            context.l10n.sync.retrySync,
            () => syncDesktopNow(context, ref, canPrompt),
          ),
          const MDivider(),
          links(
            context.l10n.sync.viewSyncLog,
            context.l10n.sync.checkServerConfig,
          ),
        ]);
      case .idle:
        final shortcut = desktopSyncShortcut(theme.platform);
        final check = auto ? ref.watch(autoSyncNextPollAtProvider) : null;
        return CallbackShortcuts(
          bindings: {
            if (!busy) shortcut: () => syncDesktopNow(context, ref, canPrompt),
          },
          child: Focus(
            autofocus: true,
            child: panel([
              Row(
                children: [
                  Expanded(child: title(context.l10n.sync.statusTitle)),
                  Text(backend, style: type.labelSmall.textMuted),
                ],
              ),
              _LastSyncLine(last: last, next: check),
              if (pending > 0)
                detail(context.l10n.sync.pendingLocal(count: pending)),
              action(
                '${context.l10n.sync.syncNow}  ${MKeys.label(shortcut, platform: theme.platform)}',
                () => syncDesktopNow(context, ref, canPrompt),
              ),
              const MDivider(),
              links(context.l10n.sync.logEntry, context.l10n.sync.openSettings),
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
    final stamp = widget.last;
    final label = stamp == null
        ? context.l10n.sync.neverSynced
        : context.l10n.sync.lastSync(
            time: formatDesktopDateTime(context, stamp),
          );
    final seconds = widget.next?.difference(DateTime.now()).inSeconds ?? 0;
    return Text(
      [
        label,
        if (seconds > 0)
          context.l10n.sync.checkedAt(
            time: seconds < 60
                ? context.l10n.sync.nextPollInSeconds(seconds: seconds)
                : context.l10n.sync.nextPollIn(
                    minutes: seconds ~/ 60,
                    seconds: seconds % 60,
                  ),
          ),
      ].join(' · '),
      style: context.theme.typography.bodySmall.textMuted.tabular,
    );
  }
}
