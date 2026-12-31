import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/src/application/sync_controller.dart';
import 'package:moodiary_sync/src/data/model/sync_provider.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';
import 'package:moodiary_sync/src/presentation/backup/cloud_status_card.dart';
import 'package:moodiary_sync/src/presentation/status/sync_labels.dart';

import '../../application/cloud_key_service.dart';
import '../../application/user_key_controller.dart';
import '../widget/desktop_sync_action.dart';
import 'backup_sync_sections.dart';
import 'cloud_action_runner.dart';

class DesktopBackupSyncPage extends ConsumerWidget {
  const DesktopBackupSyncPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(kvValueProvider(MoodiaryKVs.autoSync));
    final seconds = ref.watch(kvValueProvider(MoodiaryKVs.syncPollInterval));
    String interval(int n) => syncIntervalLabel(context.l10n, n);
    return DesktopSettingsPage(
      title: context.l10n.app.settingsSyncAndBackup,
      action: const DesktopSyncAction(),
      slivers: [
        const SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          sliver: CloudStatusCard(),
        ),
        const _DesktopRemoteSection(),
        const _DesktopEncryptionSection(),
        MSliverSettingGroup(
          title: context.l10n.sync.autoSection,
          children: [
            MListSubgroup(
              parent: MListTile.switchTile(
                title: context.l10n.sync.autoSync,
                subtitle: context.l10n.sync.autoSyncSubtitle,
                value: enabled,
                onChanged: MoodiaryKVs.autoSync.set,
              ),
              children: [
                if (enabled)
                  MListTile.select<int>(
                    title: context.l10n.sync.pollInterval,
                    value: seconds,
                    placeholder: interval(seconds),
                    options: [
                      for (final n in pollPresets)
                        MSelectOption(value: n, label: interval(n)),
                    ],
                    onChanged: MoodiaryKVs.syncPollInterval.set,
                  ),
              ],
            ),
          ],
        ),
        if (enabled && seconds < frequentThreshold)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            sliver: SliverToBoxAdapter(
              child: MCallout(
                level: .warning,
                message: context.l10n.sync.pollIntervalNote,
              ),
            ),
          ),
        const LanSection(),
        const NetworkSection(),
      ],
    );
  }
}

class _DesktopEncryptionSection extends ConsumerWidget {
  const _DesktopEncryptionSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(syncOperationBusyProvider);
    final status = ref.watch(syncControllerProvider);
    final working = busy && !status.isRunning && !status.testing;
    final cloud = ref.watch(cloudStatusProvider);
    final state = cloud.hasError ? null : cloud.value;
    final hasDek = ref.watch(hasLocalDekProvider).value;
    final enabled = !busy && !cloud.isLoading;
    final encrypted = switch (state?.kind) {
      .encrypted => true,
      .plain => false,
      _ => hasDek ?? false,
    };
    final needsAction =
        state != null && (!state.ready || state.needsLocalPassword);
    final String subtitle;
    if (status.isRunning) {
      subtitle = context.l10n.sync.editKeyAfterSync;
    } else if (working) {
      subtitle = context.l10n.sync.cloudBusy;
    } else if (state == null || hasDek == null) {
      subtitle = context.l10n.sync.cloudUnknown;
    } else if (needsAction) {
      subtitle =
          '${context.l10n.sync.cloudNeedsAction} · ${state.needsLocalPassword ? context.l10n.sync.cloudWrap : state.message}';
    } else {
      subtitle = encrypted
          ? context.l10n.sync.encrypted
          : context.l10n.sync.notEncrypted;
    }

    final canChangePassword =
        state != null &&
        hasDek != null &&
        state.kind == .encrypted &&
        state.envelope?.keyId != null;
    final canResetCloud =
        state != null &&
        hasDek != null &&
        (hasDek ||
            actionsFor(state, hasDek: hasDek).contains(CloudAction.reset));

    return MSliverSettingGroup(
      title: context.l10n.sync.encryptionSection,
      children: [
        MListSubgroup(
          parent: MListTile.switchTile(
            title: context.l10n.sync.e2eTitle,
            subtitle: subtitle,
            value: encrypted,
            busy: working,
            onChanged:
                !enabled || state == null || hasDek == null || needsAction
                ? null
                : (on) => runCloudAction(
                    context,
                    ref,
                    state,
                    on ? .enable : .disable,
                  ),
          ),
          children: [
            if (canChangePassword)
              MListTile(
                title: context.l10n.sync.keyChangeAction,
                subtitle: context.l10n.sync.keyChangeSubtitle,
                trailing: const Icon(LucideIcons.chevronRight),
                onTap: enabled
                    ? () => changeCloudPassword(context, ref, state)
                    : null,
              ),
          ],
        ),
        if (canResetCloud)
          MListTile(
            title: context.l10n.sync.keyResetAction,
            subtitle: context.l10n.sync.cloudResetHint,
            trailing: MButton(
              variant: .dangerSubtle,
              label: context.l10n.common.reset,
              onPressed: enabled
                  ? () => runCloudAction(context, ref, state, .reset)
                  : null,
            ),
          ),
      ],
    );
  }
}

class _DesktopRemoteSection extends ConsumerStatefulWidget {
  const _DesktopRemoteSection();

  @override
  ConsumerState<_DesktopRemoteSection> createState() =>
      _DesktopRemoteSectionState();
}

class _DesktopRemoteSectionState extends ConsumerState<_DesktopRemoteSection> {
  @override
  Widget build(BuildContext context) {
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

    Future<void> configure() => configureSync(context, ref, current);
    final short = syncHealthShort(context.l10n, status.health);
    final since = status.healthSince;
    final healthLabel = !configured
        ? context.l10n.sync.backupSyncWebdavNoOption
        : short == null
        ? context.l10n.common.configured
        : status.health.isBad && since != null
        ? context.l10n.sync.healthStatusSince(
            status: short,
            time: formatDesktopClock(since),
          )
        : short;

    return MSliverSettingGroup(
      first: true,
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
            for (final type in SyncProviderType.values)
              MSelectOption(value: type, label: type.label),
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
                : Text(context.l10n.sync.backupSyncWebdavNoOption),
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: busy ? null : configure,
          ),
          children: [
            if (configured)
              MListTile(
                title: context.l10n.sync.testConnection,
                trailing: MButton(
                  variant: .neutral,
                  label: context.l10n.sync.test,
                  busy: status.testing,
                  onPressed: busy ? null : () => testSyncConnection(ref),
                ),
              ),
          ],
        ),
        MListTile(
          title: context.l10n.sync.logEntry,
          subtitle: status.stopping
              ? context.l10n.sync.stoppingSubtitle
              : status.isRunning
              ? context.l10n.sync.statusSyncing
              : millis > 0
              ? context.l10n.sync.lastSync(
                  time: formatEditorDateTime(
                    context,
                    .fromMillisecondsSinceEpoch(millis),
                  ),
                )
              : context.l10n.sync.neverSynced,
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
