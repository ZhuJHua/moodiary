import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/src/application/sync_controller.dart';
import 'package:moodiary_sync/src/data/model/sync_provider.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';
import 'package:moodiary_sync/src/presentation/backup/cloud_status_card.dart';
import 'package:moodiary_sync/src/presentation/backup/encryption_section.dart';
import 'package:moodiary_sync/src/presentation/backup/manual_sync.dart';
import 'package:moodiary_sync/src/presentation/status/sync_labels.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

import 'backup_sync_sections.dart';

class MobileBackupSyncPage extends StatelessWidget {
  const MobileBackupSyncPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MScaffold(
      appBar: MAppBar(title: Text(context.l10n.sync.pageTitle)),
      body: Padding(
        padding: const .symmetric(horizontal: 8.0),
        child: CustomScrollView(
          slivers: [
            const CloudStatusCard(),
            const _RemoteSection(),
            const LanSection(),
            const EncryptionSection(),
            const _AutoSyncSection(),
            const NetworkSection(),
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
  Future<void> _syncNow() async {
    final result = await triggerManualSync(
      context: context,
      ref: ref,
      canPrompt: () => mounted && (ModalRoute.of(context)?.isCurrent ?? false),
    );
    showManualSyncToast(result);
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
            ? context.l10n.sync.healthStatusSince(
                status: short,
                time: TimeFormat.clock(since),
              )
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
    final millis = ref.watch(kvValueProvider(MoodiaryKVs.lastSyncTime));
    final status = ref.watch(syncControllerProvider);
    final stopping = status.stopping;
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
    return MSliverSettingGroup(
      title: context.l10n.sync.cloudSection,
      children: [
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
        MListSubgroup(
          parent: MListTile(
            title: context.l10n.sync.methodConfig(name: current.label),
            leading: Icon(
              current == .webdav ? LucideIcons.cloud : LucideIcons.database,
            ),
            subtitleWidget: _backendSubtitle(context, configured),
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: busy ? null : () => configureSync(context, ref, current),
          ),
          children: [
            if (configured)
              MListTile(
                title: context.l10n.sync.testConnection,
                trailing: status.testing
                    ? const MSpinner()
                    : const Icon(LucideIcons.chevronRight),
                onTap: busy ? null : () => testSyncConnection(ref),
              ),
          ],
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

class _AutoSyncSection extends ConsumerWidget {
  const _AutoSyncSection();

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
            MListSubgroup(
              parent: MListTile.switchTile(
                title: l10n.sync.autoSync,
                subtitle: l10n.sync.autoSyncSubtitle,
                leading: const Icon(LucideIcons.refreshCw),
                value: enabled,
                onChanged: (v) => MoodiaryKVs.autoSync.set(v),
              ),
              children: [
                if (enabled)
                  MListTile.select<int>(
                    title: l10n.sync.pollInterval,
                    subtitle: l10n.sync.pollIntervalSubtitle,
                    value: seconds,
                    placeholder: syncIntervalLabel(l10n, seconds),
                    options: [
                      for (final preset in pollPresets)
                        MSelectOption(
                          value: preset,
                          label: syncIntervalLabel(l10n, preset),
                        ),
                    ],
                    onChanged: MoodiaryKVs.syncPollInterval.set,
                  ),
              ],
            ),
          ],
        ),
        if (enabled)
          SliverPadding(
            padding: const EdgeInsets.only(top: 10),
            sliver: SliverToBoxAdapter(
              child: MCallout(
                level: seconds < frequentThreshold ? .warning : .info,
                message: l10n.sync.pollIntervalNote,
              ),
            ),
          ),
      ],
    );
  }
}
