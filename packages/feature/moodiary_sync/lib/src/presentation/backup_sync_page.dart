import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/src/application/sync_controller.dart';
import 'package:moodiary_sync/src/data/model/sync_provider.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';
import 'package:moodiary_sync/src/presentation/manual_sync.dart';
import 'package:moodiary_sync/src/presentation/widget/s3_form_sheet.dart';
import 'package:moodiary_sync/src/presentation/widget/sync_key_guard.dart';
import 'package:moodiary_sync/src/presentation/widget/sync_labels.dart';
import 'package:moodiary_sync/src/presentation/widget/user_key_tile.dart';
import 'package:moodiary_sync/src/presentation/widget/webdav_form_sheet.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

import '../application/user_key_controller.dart';
import '../data/cloud_state.dart';
import '../data/remote_lease.dart';
import '../data/sync_key_manager.dart';

class BackupSyncPage extends StatelessWidget {
  const BackupSyncPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MScaffold(
      appBar: MAppBar(title: Text(context.l10n.sync.pageTitle)),
      body: Padding(
        padding: const .symmetric(horizontal: 8.0),
        child: CustomScrollView(
          slivers: [
            const _RemoteSection(),
            const _LanSection(),
            const _EncryptionSection(),
            const _AutoSyncSection(),
            const _NetworkSection(),
            SliverGap(context.safeBottom),
          ],
        ),
      ),
    );
  }
}

class _RemoteSection extends ConsumerStatefulWidget {
  const _RemoteSection();

  @override
  ConsumerState<_RemoteSection> createState() => _RemoteSectionState();
}

class _RemoteSectionState extends ConsumerState<_RemoteSection> {
  Future<void> _unlockRemoteKey() async {
    try {
      await ref
          .read(syncOperationGuardProvider)
          .tryWithOperation(
            (operation) => ensureSyncKeyReady(
              operation: operation,
              context: context,
              ref: ref,
              backend: ref.read(activeSyncBackendProvider),
            ),
          );
    } on SyncException catch (error) {
      if (mounted) toast.error(message: error.message);
    }
  }

  Future<void> _syncNow() async {
    final result = await triggerManualSync(
      context: context,
      ref: ref,
      canPrompt: () => mounted && (ModalRoute.of(context)?.isCurrent ?? false),
    );
    showManualSyncToast(result);
  }

  Future<void> _testConnection() async {
    final task = MBlockingTask.run(context, label: l10n.sync.testing);
    try {
      final bool tested;
      try {
        tested = await ref
            .read(syncControllerProvider.notifier)
            .testConnection();
      } finally {
        await task.done();
      }
      if (tested) toast.success(message: l10n.sync.connectOk);
    } on SyncException catch (e) {
      toast.error(message: e.message);
    }
  }

  Widget _backendSubtitle(BuildContext context, bool configured) {
    if (!configured) return Text(context.l10n.sync.notConfiguredTap);
    final status = ref.watch(syncControllerProvider);
    final scheme = context.theme.colors;
    final short = syncHealthShort(context.l10n, status.health);
    final since = status.healthSince;
    final text = [
      context.l10n.common.configured,
      if (short != null)
        status.health.isBad && since != null
            ? '$short（${TimeFormat.clock(since)}）'
            : short,
    ].join(' · ');
    return Row(
      mainAxisSize: .min,
      children: [
        if (short != null) ...[
          StatusDot(color: syncHealthColor(scheme, status.health)),
          const SizedBox(width: 6),
        ],
        Flexible(child: Text(text, overflow: .ellipsis)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(activeSyncProviderTypeProvider);
    final configured = ref.watch(syncBackendReadyProvider).value ?? false;
    final busy = ref.watch(syncOperationBusyProvider);
    final conflicts = ref.watch(
      kvValueOrProvider(MoodiaryKVs.syncKeyConflictBackends, const <String>[]),
    );
    final millis = ref.watch(kvValueProvider(MoodiaryKVs.lastSyncTime));
    final status = ref.watch(syncControllerProvider);
    final stopping = status.stopping;
    final backend = ref.watch(activeSyncBackendProvider);
    final id = backend.persistentBackendId;
    final cloud = ref.watch(cloudStatusProvider).value;
    final unresolved = ref
        .watch(
          kvValueOrProvider(
            MoodiaryKVs.syncPasswordConflicts,
            const <String>[],
          ),
        )
        .contains(id);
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
    return MSliverSettingGroup(
      title: context.l10n.sync.cloudSection,
      children: [
        if (cloud != null && (!cloud.ready || cloud.needsLocalPassword))
          MListTile(
            title: cloud.needsLocalPassword
                ? context.l10n.sync.cloudWrap
                : cloud.message,
            subtitle: cloud.kind == CloudKind.wipe
                ? context.l10n.sync.cloudRetry
                : null,
            leading: const Icon(LucideIcons.triangleAlert),
            onTap:
                busy ||
                    cloud.kind == CloudKind.update ||
                    cloud.kind == CloudKind.recovery
                ? null
                : _unlockRemoteKey,
          ),
        if (unresolved)
          MListTile(
            title: context.l10n.sync.cloudChangeConflict,
            onTap: busy
                ? null
                : () async {
                    final overwrite = await MAlert.show<bool>(
                      context,
                      title: l10n.sync.cloudChangeConflict,
                      actions: [
                        MAction(label: l10n.sync.cloudKeep, value: false),
                        MAction(label: l10n.sync.cloudOverwrite, value: true),
                      ],
                    );
                    if (overwrite == null || !context.mounted) return;
                    if (overwrite &&
                        !await AppAuth.verify(context, .syncKeyChange)) {
                      return;
                    }
                    if (!mounted) return;
                    final logger = ref.read(syncLoggerProvider);
                    try {
                      await ref
                          .read(syncOperationGuardProvider)
                          .tryRun(
                            () => RemoteLease.protect(
                              backend,
                              () => SyncKeyManager.uploadPendingKeyfile(
                                backend,
                                overwrite: overwrite,
                              ),
                              logger: logger,
                            ),
                          );
                    } on SyncException catch (e) {
                      toast.error(message: e.message);
                    }
                  },
          ),
        if (report != null &&
            report.destination == id &&
            report.rejected.isNotEmpty)
          MListTile(
            title: context.l10n.sync.cloudRejected(
              count: report.rejected.length,
            ),
            subtitle: context.l10n.sync.cloudSource,
          ),
        MListTile.select<SyncProviderType>(
          title: context.l10n.sync.method,
          leading: const Icon(LucideIcons.arrowRightLeft),
          value: current,
          options: [
            for (final t in SyncProviderType.values)
              MSelectOption(value: t, label: t.label),
          ],
          onChanged: busy
              ? null
              : (picked) => ref
                    .read(activeSyncProviderTypeProvider.notifier)
                    .select(picked),
        ),
        MListTile(
          title: context.l10n.sync.methodConfig(name: current.label),
          leading: Icon(
            current == .webdav ? LucideIcons.cloud : LucideIcons.database,
          ),
          subtitleWidget: _backendSubtitle(context, configured),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: busy
              ? null
              : () async {
                  if (!await AppAuth.verify(context, .syncConfig) ||
                      !context.mounted) {
                    return;
                  }
                  final ok = current == .webdav
                      ? await WebDavFormSheet.show(context, ref)
                      : await S3FormSheet.show(context, ref);
                  if (ok != true || !mounted) return;
                  if (ref.read(activeSyncProviderTypeProvider) == current) {
                    await _unlockRemoteKey();
                  }
                },
        ),
        if (conflicts.contains(id) && cloud == null)
          MListTile(
            title: context.l10n.sync.keyConflictTitle,
            subtitle: context.l10n.sync.keyConflictSubtitle,
            leading: Icon(
              LucideIcons.lockKeyhole,
              color: context.theme.colors.danger.text,
            ),
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: busy ? null : _unlockRemoteKey,
          ),
        MListTile(
          title: context.l10n.sync.testConnection,
          leading: const Icon(LucideIcons.plugZap),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: configured && !busy ? _testConnection : null,
        ),
        if (status.isRunning)
          MListTile(
            title: stopping
                ? context.l10n.sync.stopping
                : context.l10n.sync.stop,
            subtitle: stopping
                ? context.l10n.sync.stoppingSubtitle
                : context.l10n.sync.stopSubtitle,
            leading: const Icon(LucideIcons.circleStop),
            trailing: const MSpinner(),
            onTap: stopping
                ? null
                : () {
                    ref.read(syncControllerProvider.notifier).stop();
                    toast.info(message: l10n.sync.willStop);
                  },
          )
        else
          MListTile(
            title: context.l10n.sync.syncNow,
            subtitle: millis > 0
                ? context.l10n.sync.lastSync(
                    time: TimeFormat.listDateTime(
                      .fromMillisecondsSinceEpoch(millis),
                    ),
                  )
                : context.l10n.sync.neverSynced,
            leading: const Icon(LucideIcons.refreshCw),
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: configured && !busy ? _syncNow : null,
          ),
        MListTile(
          title: context.l10n.sync.logEntry,
          subtitle: context.l10n.sync.logEntrySubtitle,
          leading: const Icon(LucideIcons.history),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () => const SyncLogRoute().push(context),
        ),
      ],
    );
  }
}

class _LanSection extends StatelessWidget {
  const _LanSection();

  @override
  Widget build(BuildContext context) {
    return MSliverSettingGroup(
      title: context.l10n.sync.lanSection,
      children: [
        MListTile(
          title: context.l10n.sync.lanSend,
          subtitle: context.l10n.sync.lanSendSubtitle,
          leading: const Icon(LucideIcons.radioTower),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () async {
            if (!await AppAuth.verify(context, .lanSend) || !context.mounted) {
              return;
            }
            const LanSendRoute().push(context);
          },
        ),
        MListTile(
          title: context.l10n.sync.lanReceive,
          subtitle: context.l10n.sync.lanReceiveSubtitle,
          leading: const Icon(LucideIcons.wifi),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () => const LanReceiveRoute().push(context),
        ),
      ],
    );
  }
}

class _EncryptionSection extends StatelessWidget {
  const _EncryptionSection();

  @override
  Widget build(BuildContext context) {
    return MSliverSettingGroup(
      title: context.l10n.sync.encryptionSection,
      children: const [UserKeyTile()],
    );
  }
}

class _AutoSyncSection extends ConsumerWidget {
  const _AutoSyncSection();

  static const List<int> _pollPresets = [10, 15, 30, 60, 120, 300, 600];

  static const int _frequentThreshold = 30;

  static String _fmtInterval(Translations l10n, int seconds) {
    if (seconds < 60) return l10n.sync.seconds(count: seconds);
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return s == 0
        ? l10n.sync.minutes(count: m)
        : l10n.sync.minutesSeconds(minutes: m, seconds: s);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final enabled = ref.watch(kvValueProvider(MoodiaryKVs.autoSync));
    final seconds = ref.watch(kvValueProvider(MoodiaryKVs.syncPollInterval));
    return SliverMainAxisGroup(
      slivers: [
        MSliverSettingGroup(
          title: l10n.sync.autoSection,
          children: [
            MListTile.switchTile(
              title: l10n.sync.autoSync,
              subtitle: l10n.sync.autoSyncSubtitleDetail(
                interval: _fmtInterval(l10n, seconds),
              ),
              leading: const Icon(LucideIcons.refreshCw),
              value: enabled,
              onChanged: (v) => MoodiaryKVs.autoSync.set(v),
            ),
            MListTile.select<int>(
              title: l10n.sync.pollInterval,
              subtitle: l10n.sync.pollIntervalSubtitle,
              leading: const Icon(LucideIcons.timer),
              value: seconds,
              placeholder: _fmtInterval(l10n, seconds),
              options: [
                for (final preset in _pollPresets)
                  MSelectOption(
                    value: preset,
                    label: _fmtInterval(l10n, preset),
                  ),
              ],
              onChanged: enabled ? MoodiaryKVs.syncPollInterval.set : null,
            ),
          ],
        ),
        if (enabled)
          SliverPadding(
            padding: const EdgeInsets.only(top: 10),
            sliver: SliverToBoxAdapter(
              child: MCallout(
                level: seconds < _frequentThreshold ? .warning : .info,
                message: l10n.sync.pollIntervalNote,
              ),
            ),
          ),
      ],
    );
  }
}

class _NetworkSection extends ConsumerWidget {
  const _NetworkSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(kvValueProvider(MoodiaryKVs.syncConcurrency));
    return MSliverSettingGroup(
      title: context.l10n.sync.networkSection,
      children: [
        MListTile(
          title: context.l10n.sync.concurrency,
          subtitle: context.l10n.sync.concurrencySubtitle,
          leading: const Icon(LucideIcons.server),
          trailing: Text(
            '$value',
            style: context.theme.typography.bodyMedium.textMuted,
          ),
          onTap: () => _editConcurrency(context, value),
        ),
      ],
    );
  }

  Future<void> _editConcurrency(BuildContext context, int current) async {
    double value = current.clamp(1, 16).toDouble();
    final picked = await MSheet.show<int>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return MSheetScaffold<int>(
            title: l10n.sync.concurrency,
            subtitle: '${value.round()}',
            icon: LucideIcons.server,
            actions: [
              MAction(label: ctx.l10n.common.cancel, role: .cancel),
              MAction(
                label: ctx.l10n.common.ok,
                role: .confirm,
                value: value.round(),
                isPrimary: true,
              ),
            ],
            child: Column(
              mainAxisSize: .min,
              crossAxisAlignment: .start,
              children: [
                Text(
                  l10n.sync.concurrencyNote,
                  style: ctx.theme.typography.bodySmall.textMuted,
                ),
                MSlider(
                  value: value,
                  min: 1,
                  max: 16,
                  divisions: 15,
                  label: '${value.round()}',
                  tickLabel: (index) => switch (index + 1) {
                    1 || 8 || 16 => '${index + 1}',
                    _ => null,
                  },
                  semanticFormatter: (value) => '${value.round()}',
                  onChanged: (v) => setSheetState(() => value = v),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (picked != null) MoodiaryKVs.syncConcurrency.set(picked);
  }
}
