import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_sync/src/application/sync_controller.dart';
import 'package:moodiary_sync/src/application/sync_log_runs.dart';
import 'package:moodiary_sync/src/application/sync_runner.dart';
import 'package:moodiary_sync/src/data/model/sync_event.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';
import 'package:moodiary_sync/src/presentation/status/sync_labels.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

import 'sync_log_controller.dart';

Future<DateTime?> pickLogDay(
  BuildContext anchorContext,
  SyncLogController controller,
) async {
  final days = await controller.days();
  final today = DateTime.now();

  if (!anchorContext.mounted) return null;
  DateTime? selected;
  for (final day in days) {
    if (controller.sameDay(day, controller.selectedDay)) selected = day;
  }
  return MMenu.show<DateTime>(
    anchorContext,
    selected: selected,
    entries: [
      for (final day in days)
        MMenuEntry(
          value: day,
          label:
              TimeFormat.longDate(day) +
              (controller.sameDay(day, today) ? l10n.sync.logTodaySuffix : ''),
        ),
    ],
  );
}

Future<bool> confirmClearLogs(BuildContext context) => MAlert.confirm(
  context,
  title: l10n.sync.logClear,
  message: l10n.sync.logClearMessage,
  confirmLabel: l10n.diary.recycleClearConfirm,
  isDestructive: true,
);

class SyncProbeButton extends ConsumerStatefulWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onProbed;

  const SyncProbeButton({
    super.key,
    required this.icon,
    required this.enabled,
    required this.onProbed,
  });

  @override
  ConsumerState<SyncProbeButton> createState() => _SyncProbeButtonState();
}

class _SyncProbeButtonState extends ConsumerState<SyncProbeButton> {
  bool _busy = false;

  Future<void> _probe() async {
    setState(() => _busy = true);
    try {
      await ref.read(syncControllerProvider.notifier).testConnection();
    } on SyncException {
      // A failed probe reports nothing; onProbed reads the state back.
    } finally {
      if (mounted) setState(() => _busy = false);
      if (mounted) widget.onProbed();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MIconButton(
      tooltip: context.l10n.sync.testConnection,
      onPressed:
          widget.enabled && !_busy && !ref.watch(syncOperationBusyProvider)
          ? _probe
          : null,
      icon: _busy ? const MSpinner() : Icon(widget.icon),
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
      borderRadius: .circular(MuiRadius.forHeight(48)),
      onTap: onTap,
      child: Container(
        height: 48,
        padding: const .symmetric(horizontal: 8),
        child: Row(
          children: [
            Text(
              TimeFormat.timeHms(at),
              style: typography.bodySmall.textMuted.copyWith(
                fontFeatures: const [.tabularFigures()],
              ),
            ),
            const SizedBox(width: 10),
            Icon(icon, size: 16, color: iconColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: .ellipsis,
                style: typography.bodyMedium.text.copyWith(color: titleColor),
              ),
            ),
            if (result.isNotEmpty) ...[
              const SizedBox(width: 10),
              Text(
                result,
                style: typography.labelSmall.textMuted.copyWith(
                  color: resultColor,
                  fontFeatures: const [.tabularFigures()],
                ),
              ),
            ],
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 54),
              child: Text(
                elapsed,
                textAlign: .end,
                style: typography.labelSmall.textMuted.copyWith(
                  color: scheme.textMuted,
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

class SyncRunLine extends StatelessWidget {
  final SyncLogRun run;

  const SyncRunLine({super.key, required this.run});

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
          ? scheme.danger.text
          : run.hasProblem
          ? scheme.warning.text
          : (run.outcome == .changed || run.open)
          ? scheme.accentText
          : scheme.border,
      title: _runHeadline(l10n, run),
      titleColor: failed ? scheme.danger.text : null,
      result: result,
      resultColor: color,
      elapsed: run.open || run.interrupted
          ? ''
          : syncElapsedLabel(l10n, run.elapsed),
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
          if (!run.open && !run.interrupted)
            syncElapsedLabel(l10n, run.elapsed),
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
  if (run.interrupted) {
    return (l10n.sync.logRunInterrupted, scheme.warning.text);
  }
  return switch (run.outcome) {
    null => (l10n.sync.statusRunning, scheme.accentText),
    .failed => (l10n.sync.logRunFailed, scheme.danger.text),
    .partial => (
      '${l10n.sync.logRunPartial} · ${run.failedCount + run.deferredCount}',
      scheme.warning.text,
    ),
    .stopped || .paused => (l10n.sync.logRunStopped, scheme.warning.text),
    .upToDate => (l10n.sync.logRunUpToDate, null),
    .changed => (
      [
        if (run.pushedCount > 0) '↑ ${run.pushedCount}',
        if (run.pulledCount > 0) '↓ ${run.pulledCount}',
        if (run.mediaCount > 0) l10n.sync.summaryMedia(count: run.mediaCount),
      ].join(' · '),
      scheme.accentText,
    ),
  };
}

String _runHeadline(Translations l10n, SyncLogRun run) {
  return run.neverStarted
      ? _kindLabel(l10n, .lockAcquire)
      : run.bidirectional
      ? l10n.sync.directionSync
      : (_directionLabel(l10n, run.directions.firstOrNull) ??
            _kindLabel(l10n, .syncStart));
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

class SyncSingleLine extends StatelessWidget {
  final SyncEvent event;

  const SyncSingleLine({super.key, required this.event});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.theme.colors;
    final color = _levelColor(context, event.level);
    final health = _healthOf(event);
    final hasPayload = event.payload != null && event.payload!.isNotEmpty;
    if (health != null) {
      final bad = health.isBad;
      final tone = bad ? scheme.danger.text : scheme.success.text;
      return _Line(
        at: event.at,
        icon: bad ? LucideIcons.cloudOff : LucideIcons.cloud,
        iconColor: tone,
        title: l10n.sync.logHealth,
        titleColor: bad ? scheme.danger.text : null,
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
      titleColor: event.level == .error ? scheme.danger.text : null,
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
      borderRadius: .circular(context.theme.radii.sm),
      onTap: hasPayload ? () => _showPayloadSheet(context, event) : null,
      child: Padding(
        padding: const .symmetric(horizontal: 4, vertical: 7),
        child: Row(
          children: [
            SizedBox(
              width: 58,
              child: Text(
                TimeFormat.timeHms(event.at),
                style: typography.bodySmall.textMuted.copyWith(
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
                    ? typography.bodyMedium.dangerText
                    : typography.bodyMedium.text,
              ),
            ),
            if (hasPayload)
              Icon(LucideIcons.chevronRight, size: 16, color: scheme.textMuted),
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
          borderRadius: .circular(context.theme.radii.sm),
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const .symmetric(horizontal: 4, vertical: 7),
            child: Row(
              children: [
                SizedBox(
                  width: 58,
                  child: Text(
                    TimeFormat.timeHms(events.first.at),
                    style: typography.bodySmall.textMuted.copyWith(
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
                        ? typography.bodyMedium.dangerText
                        : typography.bodyMedium.text,
                  ),
                ),
                AnimatedRotation(
                  turns: _expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    LucideIcons.chevronDown,
                    size: 16,
                    color: scheme.textMuted,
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
      child: Text(pretty, style: context.theme.typography.bodySmall.mono.text),
    ),
  );
}

Color _levelColor(BuildContext context, SyncEventLevel level) {
  final scheme = context.theme.colors;
  return switch (level) {
    .error => scheme.danger.text,
    .warn => scheme.warning.text,
    .info => scheme.textMuted,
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
    .syncStart || .syncEnd => _directionLabel(l10n, str('direction')),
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
