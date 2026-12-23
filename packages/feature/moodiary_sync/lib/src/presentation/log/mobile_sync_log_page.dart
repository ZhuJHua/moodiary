import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/src/application/auto_sync_watcher.dart';
import 'package:moodiary_sync/src/application/sync_controller.dart';
import 'package:moodiary_sync/src/application/sync_log_runs.dart';
import 'package:moodiary_sync/src/application/sync_runner.dart';
import 'package:moodiary_sync/src/application/sync_stats_controller.dart';
import 'package:moodiary_sync/src/application/user_key_controller.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';
import 'package:moodiary_sync/src/presentation/backup/manual_sync.dart';
import 'package:moodiary_sync/src/presentation/status/sync_labels.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

import 'sync_log_controller.dart';
import 'sync_log_widgets.dart';

class MobileSyncLogPage extends ConsumerStatefulWidget {
  const MobileSyncLogPage({super.key});

  @override
  ConsumerState<MobileSyncLogPage> createState() => _MobileSyncLogPageState();
}

class _MobileSyncLogPageState extends ConsumerState<MobileSyncLogPage> {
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

  Future<void> _openSettings() async {
    await const BackupSyncRoute().push(context);
  }

  Future<void> _syncNow() async {
    final result = await triggerManualSync(
      context: context,
      ref: ref,
      canPrompt: () => mounted && (ModalRoute.of(context)?.isCurrent ?? false),
    );
    showManualSyncToast(result);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(syncControllerProvider, (prev, next) {
      if (prev?.isRunning == true && !next.isRunning) {
        ref.invalidate(syncStatsProvider);
      }
    });
    final entries = groupSyncRuns(
      controller.events,
      active: controller.viewingToday && ref.watch(syncOperationBusyProvider),
    );
    final visible = controller.problemsOnly
        ? entries.where((e) => e.hasProblem).toList()
        : entries;

    return MScaffold(
      appBar: MAppBar(
        title: Text(context.l10n.sync.consoleTitle),
        actions: [
          MIconButton(
            tooltip: context.l10n.sync.logClear,
            icon: const Icon(LucideIcons.eraser),
            onPressed: _clearLogs,
          ),
          MIconButton(
            tooltip: context.l10n.sync.pageTitle,
            icon: const Icon(LucideIcons.slidersHorizontal),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const .fromLTRB(12, 4, 12, 0),
            sliver: SliverToBoxAdapter(
              child: _StatusPanel(
                configured: ref.watch(syncBackendReadyProvider).value ?? false,
                onSync: _syncNow,
              ),
            ),
          ),
          SliverPadding(
            padding: const .fromLTRB(20, 22, 20, 4),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Builder(
                    builder: (anchorContext) => MInkWell.fade(
                      onTap: () => _pickDay(anchorContext),
                      child: Padding(
                        padding: const .symmetric(horizontal: 4, vertical: 4),
                        child: Row(
                          mainAxisSize: .min,
                          children: [
                            Text(
                              controller.viewingToday
                                  ? context.l10n.sync.logToday
                                  : TimeFormat.isoDate(controller.selectedDay),
                              style: context
                                  .theme
                                  .typography
                                  .labelSmall
                                  .textMuted
                                  .copyWith(letterSpacing: 0.8),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              LucideIcons.chevronDown,
                              size: 14,
                              color: context.theme.colors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  MChip(
                    label: context.l10n.sync.logFilterProblems,
                    selected: controller.problemsOnly,
                    onTap: controller.toggleFilter,
                  ),
                ],
              ),
            ),
          ),
          if (controller.loading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: MSpinner.page(),
            )
          else if (visible.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: MEmptyState(
                icon: LucideIcons.cloudSync,
                title: context.l10n.sync.logEmpty,
              ),
            )
          else
            SliverPadding(
              padding: .fromLTRB(12, 0, 12, 24 + context.safeBottom),
              sliver: SliverList.separated(
                separatorBuilder: (_, _) => const MListDivider(),
                itemCount: visible.length,
                itemBuilder: (context, index) => switch (visible[index]) {
                  final SyncLogRun run => SyncRunLine(run: run),
                  final SyncLogSingle single => SyncSingleLine(
                    event: single.event,
                  ),
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _StatusPanel extends ConsumerWidget {
  final bool configured;
  final Future<void> Function() onSync;

  const _StatusPanel({required this.configured, required this.onSync});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncControllerProvider);
    final stats = ref.watch(syncStatsProvider);
    final cloud = ref.watch(cloudStatusProvider).asData?.value;
    final pendingLocal = ref.watch(syncDirtyDiaryIdsProvider).length;
    final stopping = status.stopping;
    final nextPollAt = ref.watch(autoSyncNextPollAtProvider);
    final l10n = context.l10n;
    final scheme = context.theme.colors;
    final typography = context.theme.typography;
    final backend = ref.watch(activeSyncBackendProvider);
    final running = status.isRunning;
    final busy = ref.watch(syncOperationBusyProvider);
    final bad = configured && status.health.isBad;

    final led = syncHealthColor(
      scheme,
      configured ? status.health : .notConfigured,
    );
    final micro = [
      backend.type.label,
      if (configured) ?syncHealthShort(l10n, status.health),
      cloud?.encryptionLabel ?? l10n.sync.cloudUnknown,
    ].join(' · ');

    final (title, sub, warn) = _headline(
      l10n,
      ref,
      status: status,
      configured: configured,
      backendName: backend.type.label,
      pendingLocal: pendingLocal,
    );

    final value = switch (stats) {
      AsyncData(:final value) => value,
      _ => null,
    };
    final autoOn = ref.watch(kvValueProvider(MoodiaryKVs.autoSync));

    return MSurface(
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Padding(
            padding: const .fromLTRB(18, 18, 18, 16),
            child: Row(
              crossAxisAlignment: .start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: .start,
                    children: [
                      Row(
                        children: [
                          StatusDot(color: led),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              micro,
                              maxLines: 1,
                              overflow: .ellipsis,
                              style: typography.labelSmall.textMuted.copyWith(
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        title,
                        style: warn
                            ? typography.headlineSmall.dangerText
                            : typography.headlineSmall.text,
                      ),
                      if (sub != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          sub,
                          maxLines: 2,
                          overflow: .ellipsis,
                          style: typography.bodySmall.textMuted.copyWith(
                            fontFeatures: const [.tabularFigures()],
                          ),
                        ),
                      ],
                      if (running) ...[
                        const SizedBox(height: 10),
                        const RepaintBoundary(child: MProgressBar()),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Padding(
                  padding: const .only(top: 10),
                  child: SyncProbeButton(
                    icon: backend.type == .webdav
                        ? LucideIcons.cloud
                        : LucideIcons.database,
                    enabled: configured && !running,
                    onProbed: () => ref.invalidate(syncStatsProvider),
                  ),
                ),
              ],
            ),
          ),
          const MDivider(space: 1, indent: 18, endIndent: 18),
          Padding(
            padding: const .fromLTRB(10, 14, 10, 14),
            child: Row(
              crossAxisAlignment: .start,
              children: [
                Expanded(
                  child: _Counter(
                    label: l10n.sync.rowDiary,
                    local: value?.localDiaries,
                    remote: value?.remoteDiaries,
                  ),
                ),
                _divider(),
                Expanded(
                  child: _Counter(
                    label: l10n.sync.rowCategory,
                    local: value?.localCategories,
                    remote: value?.remoteCategories,
                  ),
                ),
                _divider(),
                Expanded(
                  child: _Counter(
                    label: l10n.sync.rowTag,
                    local: value?.localTags,
                    remote: value?.remoteTags,
                  ),
                ),
                _divider(),
                Expanded(
                  child: _Counter(
                    label: l10n.sync.rowMedia,
                    local: value?.localMedia,
                    remote: value?.remoteMedia,
                  ),
                ),
              ],
            ),
          ),
          if (!bad)
            if (value?.remoteError case final error?)
              Padding(
                padding: const .fromLTRB(18, 0, 18, 12),
                child: Text(
                  error,
                  maxLines: 2,
                  overflow: .ellipsis,
                  style: typography.bodySmall.dangerText,
                ),
              ),
          const MDivider(space: 1, indent: 18, endIndent: 18),
          Padding(
            padding: const .fromLTRB(18, 12, 18, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    autoOn
                        ? l10n.sync.autoSyncEvery(
                            interval: _fmtInterval(
                              l10n,
                              ref.watch(
                                kvValueProvider(MoodiaryKVs.syncPollInterval),
                              ),
                            ),
                          )
                        : l10n.sync.autoSyncOff,
                    style: typography.bodySmall.textMuted,
                  ),
                ),
                if (autoOn && nextPollAt != null && !running)
                  _PollCountdown(nextPollAt: nextPollAt),
              ],
            ),
          ),
          Padding(
            padding: const .fromLTRB(12, 0, 12, 12),
            child: SizedBox(
              height: 44,
              child: MButton(
                label: running
                    ? (stopping ? l10n.sync.stopping : l10n.sync.stop)
                    : l10n.sync.syncNow,
                onPressed: running
                    ? (stopping
                          ? null
                          : () => ref
                                .read(syncControllerProvider.notifier)
                                .stop())
                    : configured && !busy
                    ? onSync
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  (String, String?, bool) _headline(
    Translations l10n,
    WidgetRef ref, {
    required SyncStatus status,
    required bool configured,
    required String backendName,
    required int pendingLocal,
  }) {
    if (status.running case final activity?) {
      final label = switch (activity.direction) {
        .push => l10n.sync.uploading(backend: backendName),
        .pull => l10n.sync.downloading(backend: backendName),
        .sync => l10n.sync.syncing(backend: backendName),
      };
      return (l10n.sync.statusRunning, label, false);
    }
    if (!configured) {
      return (l10n.sync.statusNoBackend, l10n.sync.statusNoBackendDetail, true);
    }
    final pending = pendingLocal > 0
        ? l10n.sync.pendingLocal(count: pendingLocal)
        : null;
    final healthTitle = syncHealthTitle(
      l10n,
      status.health,
      backend: backendName,
    );
    if (healthTitle != null) {
      final since = status.healthSince;
      final lastOk = ref.watch(kvValueProvider(MoodiaryKVs.lastSyncTime));
      return (
        healthTitle,
        [
          if (since != null)
            l10n.sync.healthSince(time: TimeFormat.clock(since)),
          if (lastOk > 0)
            l10n.sync.lastSuccess(
              time: TimeFormat.clock(.fromMillisecondsSinceEpoch(lastOk)),
            ),
          ?pending,
        ].join(' · '),
        true,
      );
    }
    final last = status.last;
    if (last != null) {
      final stamp = TimeFormat.timeHms(last.at);
      switch (last.kind) {
        case .failed:
          return (l10n.sync.statusFailed, '${last.message}\n$stamp', true);
        case .partial || .stopped || .paused:
          return (l10n.sync.statusPartial, '${last.message}\n$stamp', true);
        case .upToDate || .changed:
          return (l10n.sync.statusSynced, [stamp, ?pending].join(' · '), false);
      }
    }
    final millis = ref.watch(kvValueProvider(MoodiaryKVs.lastSyncTime));
    if (millis > 0) {
      return (
        l10n.sync.statusSynced,
        [
          TimeFormat.listDateTime(.fromMillisecondsSinceEpoch(millis)),
          ?pending,
        ].join(' · '),
        false,
      );
    }
    return (l10n.sync.statusNever, pending, false);
  }

  static String _fmtInterval(Translations l10n, int seconds) {
    if (seconds < 60) return l10n.sync.seconds(count: seconds);
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return s == 0
        ? l10n.sync.minutes(count: m)
        : l10n.sync.minutesSeconds(minutes: m, seconds: s);
  }

  Widget _divider() =>
      const SizedBox(height: 40, child: MDivider.vertical(space: 1));
}

class _PollCountdown extends StatefulWidget {
  const _PollCountdown({required this.nextPollAt});

  final DateTime nextPollAt;

  @override
  State<_PollCountdown> createState() => _PollCountdownState();
}

class _PollCountdownState extends State<_PollCountdown> {
  Timer? _ticker;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (TickerMode.valuesOf(context).enabled) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        setState(() {});
      });
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final remaining = widget.nextPollAt.difference(DateTime.now());
    final total = remaining.inSeconds < 0 ? 0 : remaining.inSeconds;
    final minutes = total ~/ 60;
    final seconds = total % 60;
    return Text(
      minutes == 0
          ? l10n.sync.nextPollInSeconds(seconds: seconds)
          : l10n.sync.nextPollIn(minutes: minutes, seconds: seconds),
      style: context.theme.typography.bodySmall.textMuted.copyWith(
        fontFeatures: const [.tabularFigures()],
      ),
    );
  }
}

class _Counter extends StatelessWidget {
  final String label;
  final int? local;
  final int? remote;

  const _Counter({
    required this.label,
    required this.local,
    required this.remote,
  });

  @override
  Widget build(BuildContext context) {
    final typography = context.theme.typography;
    final differs = local != null && remote != null && local != remote;
    return Padding(
      padding: const .symmetric(horizontal: 8),
      child: Column(
        crossAxisAlignment: .start,
        children: [
          Text(
            label,
            style: typography.labelSmall.textMuted.copyWith(letterSpacing: 0.8),
          ),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: .baseline,
            textBaseline: .alphabetic,
            children: [
              Text(
                local?.toString() ?? '—',
                style: typography.titleLarge.emphasized.text.copyWith(
                  fontFeatures: const [.tabularFigures()],
                ),
              ),
              if (differs) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    context.l10n.sync.remoteCount(count: remote!),
                    maxLines: 1,
                    overflow: .ellipsis,
                    style: typography.labelSmall.textMuted.copyWith(
                      fontFeatures: const [.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
