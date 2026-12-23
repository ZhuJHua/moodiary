import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_sync/src/data/lan/lan_sender.dart';
import 'package:moodiary_sync/src/presentation/lan/lan_widgets.dart';

class LanProgressCard extends StatelessWidget {
  final LanSendProgress? progress;

  const LanProgressCard({super.key, required this.progress});

  @override
  Widget build(BuildContext context) {
    final typography = context.theme.typography;
    final phase = progress?.phase ?? .connecting;
    final label = switch (phase) {
      .connecting => context.l10n.sync.lanConnecting,
      .packing => context.l10n.sync.lanPacking,
      .uploading => context.l10n.sync.lanUploading,
      .applying => context.l10n.sync.lanApplying,
    };
    final sent = progress?.sent ?? 0;
    final total = progress?.total;
    return MSurface(
      key: const ValueKey('progress'),
      padding: const .all(16),
      child: Column(
        crossAxisAlignment: .start,
        children: [
          Row(
            children: [
              const MSpinner(size: MSpinner.sm),
              const SizedBox(width: 12),
              Text(label, style: typography.titleSmall.text),
              const Spacer(),
              if (phase == .uploading && total != null && total > 0)
                Text(
                  '${(sent / total * 100).clamp(0, 100).toStringAsFixed(0)}%',
                  style: typography.titleSmall.accentText.copyWith(
                    fontFeatures: const [.tabularFigures()],
                  ),
                ),
            ],
          ),
          if (phase == .uploading) ...[
            const SizedBox(height: 12),
            MProgressBar(
              value: (total != null && total > 0) ? sent / total : null,
              height: MProgressBar.thick,
            ),
            const SizedBox(height: 8),
            Text(
              total != null
                  ? '${lanFmtBytes(sent)} / ${lanFmtBytes(total)}'
                  : lanFmtBytes(sent),
              style: typography.bodySmall.textMuted,
            ),
          ],
        ],
      ),
    );
  }
}

class LanResultCard extends StatelessWidget {
  final String message;
  final bool success;

  const LanResultCard.success(this.message, {super.key}) : success = true;

  const LanResultCard.error(this.message, {super.key}) : success = false;

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final ok = context.theme.status(.success);
    final background = success ? ok.subtle : scheme.danger.subtle;
    final style = success
        ? context.theme.typography.bodyMedium.withColor(ok.onSubtle)
        : context.theme.typography.bodyMedium.onDangerSubtle;
    return MSurface(
      key: ValueKey(success ? 'result' : 'error'),
      color: background,
      padding: const .all(16),
      child: Row(
        crossAxisAlignment: .start,
        children: [
          Icon(
            success ? LucideIcons.circleCheck : LucideIcons.circleAlert,
            color: style.color,
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(message, style: style)),
        ],
      ),
    );
  }
}
