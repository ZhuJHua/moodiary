import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_sync/src/data/lan/lan_receiver.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/presentation/lan/lan_widgets.dart';

class LanReceiveStatus extends StatelessWidget {
  final LanReceiveState state;

  const LanReceiveStatus({super.key, required this.state});

  static String _summary(SyncReport report) {
    if (report.diaryCount == 0 &&
        report.categoryCount == 0 &&
        report.tagCount == 0 &&
        report.failed == 0 &&
        !report.cancelled) {
      return l10n.sync.lanUpToDate;
    }
    final base = l10n.sync.lanReceived(
      diary: report.diaryCount,
      category: report.categoryCount,
      tag: report.tagCount,
    );
    return report.failed > 0
        ? l10n.sync.lanReceivedFailed(base: base, failed: report.failed)
        : base;
  }

  @override
  Widget build(BuildContext context) {
    final typography = context.theme.typography;
    final child = switch (state) {
      LanReceiveWaiting() => Text(
        context.l10n.sync.lanWaiting,
        key: const ValueKey('waiting'),
        style: typography.titleMedium.text,
      ),
      LanReceiveReceiving(:final received, :final total) => Column(
        key: const ValueKey('receiving'),
        children: [
          Text(
            context.l10n.sync.lanReceiving,
            style: typography.titleMedium.text,
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: 220,
            child: MProgressBar(
              value: (total != null && total > 0) ? received / total : null,
              height: MProgressBar.thick,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            total != null
                ? '${lanFmtBytes(received)} / ${lanFmtBytes(total)}'
                : lanFmtBytes(received),
            style: typography.bodySmall.textMuted,
          ),
        ],
      ),
      LanReceiveImporting() => Text(
        context.l10n.sync.lanSaving,
        key: const ValueKey('importing'),
        style: typography.titleMedium.text,
      ),
      LanReceiveDone(:final report) => Column(
        key: const ValueKey('done'),
        children: [
          Text(context.l10n.sync.lanDone, style: typography.titleMedium.text),
          const SizedBox(height: 6),
          Text(
            [_summary(report), ?report.warning].join('\n'),
            textAlign: .center,
            style: report.failed > 0 || report.cancelled
                ? typography.bodyMedium.dangerText
                : typography.bodyMedium.textMuted,
          ),
          const SizedBox(height: 4),
          Text(
            report.failed > 0 || report.cancelled
                ? context.l10n.sync.lanDonePartialHint
                : context.l10n.sync.lanDoneHint,
            style: report.failed > 0 || report.cancelled
                ? typography.bodySmall.dangerText
                : typography.bodySmall.textMuted,
          ),
        ],
      ),
      LanReceiveFailed(:final message, :final locked, :final incompatible) =>
        Column(
          key: const ValueKey('failed'),
          children: [
            Text(
              context.l10n.sync.lanFailed,
              style: typography.titleMedium.dangerText,
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: .center,
              style: typography.bodySmall.dangerText,
            ),
            if (!locked && !incompatible) ...[
              const SizedBox(height: 4),
              Text(
                context.l10n.sync.lanFailedHint,
                style: typography.bodySmall.textMuted,
              ),
            ],
          ],
        ),
    };
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: child,
    );
  }
}
