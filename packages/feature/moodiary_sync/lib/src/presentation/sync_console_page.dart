import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/src/application/auto_sync_watcher.dart';
import 'package:moodiary_sync/src/application/sync_controller.dart';
import 'package:moodiary_sync/src/application/sync_log_runs.dart';
import 'package:moodiary_sync/src/application/sync_runner.dart';
import 'package:moodiary_sync/src/application/sync_stats_controller.dart';
import 'package:moodiary_sync/src/application/user_key_controller.dart';
import 'package:moodiary_sync/src/data/model/sync_event.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';
import 'package:moodiary_sync/src/presentation/manual_sync.dart';
import 'package:moodiary_sync/src/presentation/widget/sync_labels.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:mui/mui.dart';

class SyncConsolePage extends ConsumerStatefulWidget {
  const SyncConsolePage({super.key});

  @override
  ConsumerState<SyncConsolePage> createState() => _SyncConsolePageState();
}

class _SyncConsolePageState extends ConsumerState<SyncConsolePage> {
  List<SyncEvent> _events = const [];
  List<SyncLogEntry>? _entries;
  StreamSubscription<SyncEvent>? _sub;
  bool _loading = true;
  List<SyncEvent> _pending = [];
  bool _problemsOnly = false;
  DateTime _selectedDay = .now();

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool get _viewingToday => _sameDay(_selectedDay, .now());

  @override
  void initState() {
    super.initState();
    // 先订阅再读文件，否则漏掉订阅期间到达的事件
    _sub = ref.read(syncLoggerProvider).events.listen((event) {
      if (!mounted || !_sameDay(event.at.toLocal(), _selectedDay)) return;
      if (_loading) {
        _pending.add(event);
      } else {
        setState(() => _setEvents([..._events, event]));
      }
    });
    _loadDay(_selectedDay, initial: true);
  }

  void _setEvents(List<SyncEvent> next) {
    _events = next;
    _entries = null;
  }

  Future<void> _loadDay(DateTime day, {bool initial = false}) async {
    final pending = _pending = [];
    if (!initial) {
      setState(() {
        _selectedDay = day;
        _loading = true;
        _setEvents(const []);
      });
    }
    List<SyncEvent> fromFile;
    try {
      fromFile = await ref.read(syncLoggerProvider).readDay(day);
    } catch (error, stack) {
      logger.e('读取同步日志失败', error: error, stackTrace: stack);
      fromFile = const [];
    }
    if (!mounted || !identical(pending, _pending)) return;
    setState(() {
      _setEvents([...fromFile, ...pending]);
      _loading = false;
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final days = await ref.read(syncLoggerProvider).availableDays();
    final today = DateTime.now();
    if (!days.any((d) => _sameDay(d, today))) days.insert(0, today);
    if (!mounted) return;
    DateTime? selected;
    for (final day in days) {
      if (_sameDay(day, _selectedDay)) selected = day;
    }
    final picked = await MSheet.picker<DateTime>(
      context,
      title: l10n.sync.logPickDate,
      icon: LucideIcons.calendarDays,
      selected: selected,
      options: [
        for (final day in days)
          MSheetOption(
            value: day,
            label:
                TimeFormat.isoDate(day) +
                (_sameDay(day, today) ? l10n.sync.logTodaySuffix : ''),
            icon: _sameDay(day, today)
                ? LucideIcons.calendarCheck
                : LucideIcons.calendarDays,
          ),
      ],
    );
    if (picked != null && mounted && !_sameDay(picked, _selectedDay)) {
      await _loadDay(picked);
    }
  }

  Future<void> _clearLogs() async {
    final confirmed = await MAlert.confirm(
      context,
      title: l10n.sync.logClear,
      message: l10n.sync.logClearMessage,
      confirmLabel: l10n.diary.recycleClearConfirm,
      isDestructive: true,
    );
    if (!mounted || !confirmed) return;
    final pending = _pending = [];
    setState(() {
      _setEvents(const []);
      _loading = true;
    });
    try {
      await ref.read(syncLoggerProvider).clearAll();
    } catch (error, stack) {
      logger.e('清空同步日志失败', error: error, stackTrace: stack);
    }
    if (!mounted || !identical(pending, _pending)) return;
    setState(() {
      _setEvents([...pending]);
      _loading = false;
    });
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
    if (!mounted) return;
    switch (result) {
      case ManualSyncUnreachable():
        toast.error(message: context.l10n.sync.pullUnreachable);
      case ManualSyncFailed():
        toast.error(message: context.l10n.sync.pullFailed);
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(syncControllerProvider, (prev, next) {
      if (prev?.isRunning == true && !next.isRunning) {
        ref.invalidate(syncStatsProvider);
      }
    });
    final entries = _entries ??= groupSyncRuns(_events);
    final visible = _problemsOnly
        ? entries.where((e) => e.hasProblem).toList()
        : entries;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.sync.consoleTitle),
        actions: [
          IconButton(
            tooltip: context.l10n.sync.logClear,
            icon: const Icon(LucideIcons.eraser),
            onPressed: _clearLogs,
          ),
          IconButton(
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
                  MInkWell.fade(
                    onTap: _pickDay,
                    child: Padding(
                      padding: const .symmetric(horizontal: 4, vertical: 4),
                      child: Row(
                        mainAxisSize: .min,
                        children: [
                          Text(
                            _viewingToday
                                ? context.l10n.sync.logToday
                                : TimeFormat.isoDate(_selectedDay),
                            style: context
                                .theme
                                .typography
                                .labelSmall
                                .onSurfaceVariant
                                .copyWith(letterSpacing: 0.8),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            LucideIcons.chevronDown,
                            size: 14,
                            color: context.theme.colors.outline,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  _Pill(
                    label: context.l10n.sync.logFilterProblems,
                    selected: _problemsOnly,
                    onTap: () => setState(() => _problemsOnly = !_problemsOnly),
                  ),
                ],
              ),
            ),
          ),
          if (_loading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: RepaintBoundary(child: CircularProgressIndicator()),
              ),
            )
          else if (visible.isEmpty)
            const SliverFillRemaining(hasScrollBody: false, child: _Empty())
          else
            SliverPadding(
              padding: .fromLTRB(12, 0, 12, 24 + context.safeBottom),
              sliver: SliverList.builder(
                itemCount: visible.length,
                itemBuilder: (context, index) => switch (visible[index]) {
                  final SyncLogRun run => _RunLine(run: run),
                  final SyncLogSingle single => _SingleLine(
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
    final encrypted = ref
        .watch(syncDekControllerProvider)
        .maybeWhen(
          data: (key) => key != null && key.isNotEmpty,
          orElse: () => false,
        );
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

    final led = !configured
        ? scheme.outline
        : bad
        ? scheme.error
        : status.health == .reachable
        ? context.theme.success
        : scheme.outline;
    final micro = [
      backend.type.label,
      if (configured) ?syncHealthShort(l10n, status.health),
      encrypted ? l10n.sync.encrypted : l10n.sync.notEncrypted,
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

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: AppBorderRadius.largeBorderRadius,
      ),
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
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: .circle,
                              color: led,
                              boxShadow: [
                                BoxShadow(
                                  color: led.withValues(alpha: 0.6),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              micro,
                              maxLines: 1,
                              overflow: .ellipsis,
                              style: typography.labelSmall.onSurfaceVariant
                                  .copyWith(letterSpacing: 0.8),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        title,
                        style: warn
                            ? typography.headlineSmall.error
                            : typography.headlineSmall.onSurface,
                      ),
                      if (sub != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          sub,
                          maxLines: 2,
                          overflow: .ellipsis,
                          style: typography.bodySmall.outline.copyWith(
                            fontFeatures: const [.tabularFigures()],
                          ),
                        ),
                      ],
                      if (running) ...[
                        const SizedBox(height: 10),
                        const ClipRRect(
                          borderRadius: .all(.circular(2)),
                          child: RepaintBoundary(
                            // ignore: deprecated_member_use
                            child: LinearProgressIndicator(year2023: false),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Padding(
                  padding: const .only(top: 10),
                  child: _ProbeButton(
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
          _hair(context),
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
                _divider(context),
                Expanded(
                  child: _Counter(
                    label: l10n.sync.rowCategory,
                    local: value?.localCategories,
                    remote: value?.remoteCategories,
                  ),
                ),
                _divider(context),
                Expanded(
                  child: _Counter(
                    label: l10n.sync.rowTag,
                    local: value?.localTags,
                    remote: value?.remoteTags,
                  ),
                ),
                _divider(context),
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
                  style: typography.bodySmall.error,
                ),
              ),
          _hair(context),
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
                    style: typography.bodySmall.onSurfaceVariant,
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
              child: FilledButton(
                onPressed: running
                    ? (stopping
                          ? null
                          : () => ref
                                .read(syncControllerProvider.notifier)
                                .stop())
                    : configured && !busy
                    ? onSync
                    : null,
                style: FilledButton.styleFrom(
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppBorderRadius.mediumBorderRadius,
                  ),
                ),
                child: Text(
                  running
                      ? (stopping ? l10n.sync.stopping : l10n.sync.stop)
                      : l10n.sync.syncNow,
                ),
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
      final trigger = activity.trigger;
      final label = switch (activity.direction) {
        .push => l10n.sync.uploading(backend: backendName),
        .pull => l10n.sync.downloading(backend: backendName),
        .sync => l10n.sync.syncing(backend: backendName),
      };
      return (
        l10n.sync.statusRunning,
        trigger == .manual
            ? label
            : '$label · ${syncTriggerLabel(l10n, trigger)}',
        false,
      );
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
    final last = status.last?.outcome;
    if (last != null) {
      final stamp =
          '${TimeFormat.timeHms(last.at)} · ${syncTriggerLabel(l10n, last.trigger)}';
      switch (last.kind) {
        case .failed:
          return (l10n.sync.statusFailed, '${last.message}\n$stamp', true);
        case .partial || .stopped:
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

  Widget _hair(BuildContext context) => Padding(
    padding: const .symmetric(horizontal: 18),
    child: Divider(
      height: 1,
      thickness: 0,
      color: context.theme.colors.outlineVariant,
    ),
  );

  Widget _divider(BuildContext context) => Container(
    width: 1,
    height: 40,
    color: context.theme.colors.outlineVariant,
  );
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
      style: context.theme.typography.bodySmall.outline.copyWith(
        fontFeatures: const [.tabularFigures()],
      ),
    );
  }
}

class _ProbeButton extends ConsumerStatefulWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onProbed;

  const _ProbeButton({
    required this.icon,
    required this.enabled,
    required this.onProbed,
  });

  @override
  ConsumerState<_ProbeButton> createState() => _ProbeButtonState();
}

class _ProbeButtonState extends ConsumerState<_ProbeButton> {
  bool _busy = false;

  Future<void> _probe() async {
    setState(() => _busy = true);
    try {
      await ref.read(syncControllerProvider.notifier).testConnection();
    } on SyncException {
      // 探测失败不报错，结果由 onProbed 回读连接状态
    } finally {
      if (mounted) setState(() => _busy = false);
      if (mounted) widget.onProbed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    return IconButton(
      tooltip: context.l10n.sync.testConnection,
      onPressed:
          widget.enabled && !_busy && !ref.watch(syncOperationBusyProvider)
          ? _probe
          : null,
      icon: _busy
          ? const SizedBox(
              width: 18,
              height: 18,
              child: RepaintBoundary(
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          : Icon(widget.icon, size: 22, color: scheme.outline),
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
            style: typography.labelSmall.onSurfaceVariant.copyWith(
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: .baseline,
            textBaseline: .alphabetic,
            children: [
              Text(
                local?.toString() ?? '—',
                style: typography.titleLarge.emphasized.onSurface.copyWith(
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
                    style: typography.labelSmall.tertiary.copyWith(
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

class _Pill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _Pill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final typography = context.theme.typography;
    return MInkWell(
      borderRadius: .circular(999),
      onTap: onTap,
      child: Container(
        height: 28,
        padding: const .symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? scheme.surfaceContainerHighest : null,
          border: selected ? null : Border.all(color: scheme.outlineVariant),
          borderRadius: .circular(999),
        ),
        alignment: .center,
        child: Text(
          label,
          style: selected
              ? typography.labelMedium.onSurface
              : typography.labelMedium.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    return Center(
      child: Column(
        mainAxisSize: .min,
        children: [
          Icon(LucideIcons.cloudSync, size: 40, color: scheme.outline),
          const SizedBox(height: 12),
          Text(
            context.l10n.sync.logEmpty,
            textAlign: .center,
            style: context.theme.typography.bodyMedium.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  final DateTime at;
  final IconData icon;
  final Color iconColor;
  final String title;
  final Color? titleColor;
  final String result;
  final Color? resultColor;
  final String elapsed;
  final VoidCallback? onTap;

  const _Line({
    required this.at,
    required this.icon,
    required this.iconColor,
    required this.title,
    this.titleColor,
    this.result = '',
    this.resultColor,
    this.elapsed = '',
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final typography = context.theme.typography;
    return MInkWell(
      borderRadius: .circular(8),
      onTap: onTap,
      child: Container(
        height: 48,
        padding: const .symmetric(horizontal: 8),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: scheme.surfaceContainer, width: 1),
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 58,
              child: Text(
                TimeFormat.timeHms(at),
                style: typography.bodySmall.outline.copyWith(
                  fontFeatures: const [.tabularFigures()],
                ),
              ),
            ),
            Icon(icon, size: 16, color: iconColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: .ellipsis,
                style: typography.bodyMedium.onSurface.copyWith(
                  color: titleColor,
                ),
              ),
            ),
            if (result.isNotEmpty) ...[
              const SizedBox(width: 10),
              Text(
                result,
                style: typography.labelSmall.outline.copyWith(
                  color: resultColor,
                  fontFeatures: const [.tabularFigures()],
                ),
              ),
            ],
            SizedBox(
              width: 48,
              child: Text(
                elapsed,
                textAlign: .end,
                style: typography.labelSmall.outline.copyWith(
                  color: scheme.outline.withValues(alpha: 0.7),
                  fontFeatures: const [.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RunLine extends StatelessWidget {
  final SyncLogRun run;

  const _RunLine({required this.run});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.theme.colors;
    final (result, color) = _outcome(context, run);
    final failed = run.outcome == .failed;
    return _Line(
      at: run.at,
      icon: _runIcon(run),
      iconColor: failed
          ? scheme.error
          : run.hasProblem
          ? scheme.tertiary
          : (run.outcome == .changed || run.open)
          ? scheme.primary
          : scheme.outline,
      title: _runHeadline(l10n, run),
      titleColor: failed ? scheme.error : null,
      result: result,
      resultColor: color,
      elapsed: run.open ? '' : syncElapsedLabel(l10n, run.elapsed),
      onTap: () => _showRunSheet(context),
    );
  }

  void _showRunSheet(BuildContext context) {
    final l10n = context.l10n;
    MSheet.show<void>(
      context,
      builder: (ctx) => MSheetScaffold<void>(
        title: _runHeadline(l10n, run),
        subtitle: [
          TimeFormat.timeHms(run.at),
          if (!run.open) syncElapsedLabel(l10n, run.elapsed),
          _outcome(ctx, run).$1,
        ].where((s) => s.isNotEmpty).join(' · '),
        icon: _runIcon(run),
        actions: [MAction(label: ctx.l10n.common.ok, isPrimary: true)],
        child: Column(
          crossAxisAlignment: .stretch,
          mainAxisSize: .min,
          children: [
            for (final entry in foldSameKind(run.events))
              switch (entry) {
                final SyncEvent e => _EventRow(event: e),
                final List<SyncEvent> group => _FoldTile(events: group),
                _ => const SizedBox.shrink(),
              },
          ],
        ),
      ),
    );
  }
}

(String, Color?) _outcome(BuildContext context, SyncLogRun run) {
  final l10n = context.l10n;
  final scheme = context.theme.colors;
  return switch (run.outcome) {
    null => (l10n.sync.statusRunning, scheme.primary),
    .failed => (l10n.sync.logRunFailed, scheme.error),
    .partial => (
      '${l10n.sync.logRunPartial} · ${run.failedCount}',
      scheme.tertiary,
    ),
    .stopped => (l10n.sync.logRunStopped, scheme.tertiary),
    .upToDate => (l10n.sync.logRunUpToDate, null),
    .changed => (
      [
        if (run.pushedCount > 0) '↑ ${run.pushedCount}',
        if (run.pulledCount > 0) '↓ ${run.pulledCount}',
        if (run.mediaCount > 0) l10n.sync.summaryMedia(count: run.mediaCount),
      ].join(' · '),
      scheme.primary,
    ),
  };
}

String _runHeadline(Translations l10n, SyncLogRun run) {
  final direction = run.neverStarted
      ? _kindLabel(l10n, .lockAcquire)
      : run.bidirectional
      ? l10n.sync.directionSync
      : (_directionLabel(l10n, run.directions.firstOrNull) ??
            _kindLabel(l10n, .syncStart));
  return [direction, ?syncTriggerLabelOf(l10n, run.trigger)].join(' · ');
}

IconData _runIcon(SyncLogRun run) => run.neverStarted
    ? LucideIcons.lock
    : run.bidirectional
    ? LucideIcons.refreshCw
    : switch (run.directions.firstOrNull) {
        'push' => LucideIcons.cloudUpload,
        'pull' || 'restore' => LucideIcons.cloudDownload,
        're-cipher' => LucideIcons.refreshCcw,
        _ => LucideIcons.refreshCw,
      };

class _SingleLine extends StatelessWidget {
  final SyncEvent event;

  const _SingleLine({required this.event});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.theme.colors;
    final color = _levelColor(context, event.level);
    final health = _healthOf(event);
    final hasPayload = event.payload != null && event.payload!.isNotEmpty;
    if (health != null) {
      final bad = health.isBad;
      final tone = bad ? scheme.error : context.theme.success;
      return _Line(
        at: event.at,
        icon: bad ? LucideIcons.cloudOff : LucideIcons.cloud,
        iconColor: tone,
        title: l10n.sync.logHealth,
        titleColor: bad ? scheme.error : null,
        result: syncHealthShort(l10n, health) ?? '',
        resultColor: tone,
        onTap: hasPayload ? () => _showPayloadSheet(context, event) : null,
      );
    }
    return _Line(
      at: event.at,
      icon: _kindIcon(event.kind),
      iconColor: color,
      title: _kindLabel(l10n, event.kind),
      titleColor: event.level == .error ? scheme.error : null,
      result: _reasonLabel(l10n, event.reason) ?? '',
      resultColor: event.level == .info ? null : color,
      onTap: hasPayload ? () => _showPayloadSheet(context, event) : null,
    );
  }

  static SyncHealth? _healthOf(SyncEvent event) {
    final name = event.payload?['health'];
    if (name is! String) return null;
    for (final h in SyncHealth.values) {
      if (h.name == name) return h;
    }
    return null;
  }
}

class _EventRow extends StatelessWidget {
  final SyncEvent event;

  const _EventRow({required this.event});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.theme.colors;
    final typography = context.theme.typography;
    final hasPayload = event.payload != null && event.payload!.isNotEmpty;
    final isError = event.level == .error;
    final line = [
      _kindLabel(l10n, event.kind),
      ?_reasonLabel(l10n, event.reason),
      ?_subjectOf(l10n, event),
    ].where((s) => s.isNotEmpty).join(' · ');
    return MInkWell(
      borderRadius: .circular(8),
      onTap: hasPayload ? () => _showPayloadSheet(context, event) : null,
      child: Padding(
        padding: const .symmetric(horizontal: 4, vertical: 7),
        child: Row(
          children: [
            SizedBox(
              width: 58,
              child: Text(
                TimeFormat.timeHms(event.at),
                style: typography.bodySmall.outline.copyWith(
                  fontFeatures: const [.tabularFigures()],
                ),
              ),
            ),
            Icon(
              _kindIcon(event.kind),
              size: 16,
              color: _levelColor(context, event.level),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                line,
                maxLines: 1,
                overflow: .ellipsis,
                style: isError
                    ? typography.bodyMedium.error
                    : typography.bodyMedium.onSurface,
              ),
            ),
            if (hasPayload)
              Icon(LucideIcons.chevronRight, size: 16, color: scheme.outline),
          ],
        ),
      ),
    );
  }
}

class _FoldTile extends StatefulWidget {
  final List<SyncEvent> events;

  const _FoldTile({required this.events});

  @override
  State<_FoldTile> createState() => _FoldTileState();
}

class _FoldTileState extends State<_FoldTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.theme.colors;
    final typography = context.theme.typography;
    final events = widget.events;
    final kind = events.first.kind;
    final worst = events.fold<SyncEventLevel>(
      .info,
      (acc, e) => e.level.index > acc.index ? e.level : acc,
    );
    final reasons = {for (final e in events) e.reason};
    final line = [
      l10n.sync.logGroupCount(
        kind: _kindLabel(l10n, kind),
        count: events.length,
      ),
      if (reasons.length == 1) ?_reasonLabel(l10n, reasons.single),
    ].join(' · ');
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        MInkWell(
          borderRadius: .circular(8),
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const .symmetric(horizontal: 4, vertical: 7),
            child: Row(
              children: [
                SizedBox(
                  width: 58,
                  child: Text(
                    TimeFormat.timeHms(events.first.at),
                    style: typography.bodySmall.outline.copyWith(
                      fontFeatures: const [.tabularFigures()],
                    ),
                  ),
                ),
                Icon(
                  _kindIcon(kind),
                  size: 16,
                  color: _levelColor(context, worst),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    line,
                    maxLines: 1,
                    overflow: .ellipsis,
                    style: worst == .error
                        ? typography.bodyMedium.error
                        : typography.bodyMedium.onSurface,
                  ),
                ),
                AnimatedRotation(
                  turns: _expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    LucideIcons.chevronDown,
                    size: 16,
                    color: scheme.outline,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_expanded)
          for (final e in events) _EventRow(event: e),
      ],
    );
  }
}

void _showPayloadSheet(BuildContext context, SyncEvent event) {
  final pretty = const JsonEncoder.withIndent('  ').convert({
    'at': event.at.toIso8601String(),
    'level': event.level.name,
    'kind': event.kind.name,
    if (event.reason != null) 'reason': event.reason!.name,
    'payload': ?event.payload,
  });
  MSheet.show<void>(
    context,
    builder: (ctx) => MSheetScaffold<void>(
      title: l10n.sync.logDetail,
      subtitle: event.kind.name,
      icon: LucideIcons.fileJson,
      actions: [
        MAction(
          label: l10n.sync.logCopy,
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: pretty));
            if (!ctx.mounted) return;
            Navigator.of(ctx).pop();
            toast.success(message: l10n.common.copied);
          },
        ),
        MAction(label: ctx.l10n.common.ok, isPrimary: true),
      ],
      child: SelectableText(
        pretty,
        style: context.theme.typography.bodySmall.onSurface.copyWith(
          fontFamily: 'monospace',
        ),
      ),
    ),
  );
}

Color _levelColor(BuildContext context, SyncEventLevel level) {
  final scheme = context.theme.colors;
  return switch (level) {
    .error => scheme.error,
    .warn => scheme.tertiary,
    .info => scheme.onSurfaceVariant,
  };
}

String? _directionLabel(Translations l10n, String? direction) =>
    switch (direction) {
      'pull' => l10n.sync.directionPull,
      'push' => l10n.sync.directionPush,
      'restore' => l10n.sync.directionRestore,
      're-cipher' => l10n.sync.directionReCipher,
      _ => null,
    };

IconData _kindIcon(SyncEventKind kind) => switch (kind) {
  .syncStart => LucideIcons.play,
  .syncEnd => LucideIcons.flag,
  .manifestRead => LucideIcons.list,
  .manifestWrite => LucideIcons.filePenLine,
  .diaryUpload => LucideIcons.upload,
  .diaryDownload => LucideIcons.download,
  .diarySkip => LucideIcons.skipForward,
  .diaryTombstonePush => LucideIcons.eraser,
  .diaryTombstonePull => LucideIcons.trash2,
  .categoryUpload => LucideIcons.upload,
  .tagUpload => LucideIcons.upload,
  .categoryDownload => LucideIcons.download,
  .tagDownload => LucideIcons.download,
  .categorySkip => LucideIcons.skipForward,
  .tagSkip => LucideIcons.skipForward,
  .categoryTombstonePush => LucideIcons.eraser,
  .categoryTombstonePull => LucideIcons.trash2,
  .placeUpload => LucideIcons.upload,
  .placeDownload => LucideIcons.download,
  .placeSkip => LucideIcons.skipForward,
  .placeTombstonePush => LucideIcons.eraser,
  .placeTombstonePull => LucideIcons.trash2,
  .mediaUpload => LucideIcons.cloudUpload,
  .mediaDownload => LucideIcons.cloudDownload,
  .mediaSkip => LucideIcons.skipForward,
  .mediaDelete => LucideIcons.trash2,
  .lockAcquire => LucideIcons.lock,
  .lockRelease => LucideIcons.lockOpen,
  .keyfileUpload => LucideIcons.keyRound,
  .keyConflict => LucideIcons.shieldAlert,
  .reCipher => LucideIcons.refreshCcw,
  .error => LucideIcons.circleAlert,
};

String _kindLabel(Translations l10n, SyncEventKind kind) => switch (kind) {
  .syncStart => l10n.sync.kindSyncStart,
  .syncEnd => l10n.sync.kindSyncEnd,
  .manifestRead => l10n.sync.kindManifestRead,
  .manifestWrite => l10n.sync.kindManifestWrite,
  .diaryUpload => l10n.sync.kindDiaryUpload,
  .diaryDownload => l10n.sync.kindDiaryDownload,
  .diarySkip => l10n.sync.kindDiarySkip,
  .diaryTombstonePush => l10n.sync.kindDiaryTombstonePush,
  .diaryTombstonePull => l10n.sync.kindDiaryTombstonePull,
  .categoryUpload => l10n.sync.kindCategoryUpload,
  .tagUpload => l10n.sync.kindTagUpload,
  .categoryDownload => l10n.sync.kindCategoryDownload,
  .tagDownload => l10n.sync.kindTagDownload,
  .categorySkip => l10n.sync.kindCategorySkip,
  .tagSkip => l10n.sync.kindTagSkip,
  .categoryTombstonePush => l10n.sync.kindCategoryTombstonePush,
  .categoryTombstonePull => l10n.sync.kindCategoryTombstonePull,
  .placeUpload => l10n.sync.kindPlaceUpload,
  .placeDownload => l10n.sync.kindPlaceDownload,
  .placeSkip => l10n.sync.kindPlaceSkip,
  .placeTombstonePush => l10n.sync.kindPlaceTombstonePush,
  .placeTombstonePull => l10n.sync.kindPlaceTombstonePull,
  .mediaUpload => l10n.sync.kindMediaUpload,
  .mediaDownload => l10n.sync.kindMediaDownload,
  .mediaSkip => l10n.sync.kindMediaSkip,
  .mediaDelete => l10n.sync.kindMediaDelete,
  .lockAcquire => l10n.sync.kindLockAcquire,
  .lockRelease => l10n.sync.kindLockRelease,
  .keyfileUpload => l10n.sync.kindKeyfileUpload,
  .keyConflict => l10n.sync.kindKeyConflict,
  .reCipher => l10n.sync.kindReCipher,
  .error => l10n.sync.kindError,
};

String? _subjectOf(Translations l10n, SyncEvent event) {
  final payload = event.payload ?? const {};
  String? str(String key) {
    final v = payload[key];
    return v is String && v.isNotEmpty ? v : null;
  }

  return switch (event.kind) {
    .syncStart || .syncEnd => [
      ?_directionLabel(l10n, str('direction')),
      ?syncTriggerLabelOf(l10n, payload['trigger']),
    ].join(' · '),
    .manifestRead || .manifestWrite =>
      payload['entries'] is int
          ? l10n.sync.logEventCount(count: payload['entries'] as int)
          : null,
    .diaryUpload ||
    .diaryDownload ||
    .diarySkip ||
    .diaryTombstonePush ||
    .diaryTombstonePull => str('title') ?? str('diaryId') ?? str('key'),
    .categoryUpload ||
    .categoryDownload ||
    .categorySkip ||
    .categoryTombstonePush ||
    .categoryTombstonePull => str('categoryId') ?? str('key'),
    .tagUpload || .tagDownload || .tagSkip => str('tagId') ?? str('key'),
    .placeUpload ||
    .placeDownload ||
    .placeSkip ||
    .placeTombstonePush ||
    .placeTombstonePull => str('placeName') ?? str('placeId') ?? str('key'),
    .mediaUpload || .mediaDownload || .mediaSkip => str('filename'),
    .mediaDelete => str('ref') ?? str('filename'),
    .reCipher =>
      str('diaryId') ??
          str('categoryId') ??
          str('tagId') ??
          str('mediaFileName') ??
          str('ref') ??
          str('path'),
    .error => str('key') ?? str('path') ?? str('ref'),
    .keyfileUpload || .keyConflict || .lockAcquire || .lockRelease => null,
  };
}

String? _reasonLabel(Translations l10n, SyncEventReason? reason) {
  if (reason == null) return null;
  return switch (reason) {
    .upToDate => l10n.sync.reasonUpToDate,
    .remoteNewer => l10n.sync.reasonRemoteNewer,
    .localNewer => l10n.sync.reasonLocalNewer,
    .openDiary => l10n.sync.reasonOpenDiary,
    .localMissing => l10n.sync.reasonLocalMissing,
    .probeFailed => l10n.sync.reasonProbeFailed,
    .recovered => l10n.sync.reasonRecovered,
    .remoteExists => l10n.sync.reasonRemoteExists,
    .localExists => l10n.sync.reasonLocalExists,
    .remoteMissing => l10n.sync.reasonRemoteMissing,
    .takeover => l10n.sync.reasonTakeover,
    .expiredLock => l10n.sync.reasonExpiredLock,
    .casVerified => l10n.sync.reasonCasVerified,
    .casUnsupported => l10n.sync.reasonCasUnsupported,
    .renewFailed => l10n.sync.reasonRenewFailed,
    .releaseFailed => l10n.sync.reasonReleaseFailed,
    .decodeFailed => l10n.sync.reasonDecodeFailed,
    .unknownTombstone => l10n.sync.reasonUnknownTombstone,
    .stopped => l10n.sync.reasonStopped,
    .aborted => l10n.sync.reasonAborted,
  };
}
