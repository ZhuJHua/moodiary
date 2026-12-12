import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:mui/mui.dart';

class GraphInfoCard extends StatelessWidget {
  final DiaryGraphNode node;
  final Color accent;
  final int outgoing;
  final int incoming;
  final VoidCallback onOpen;
  final VoidCallback? onCenter;

  final VoidCallback? onClose;

  const GraphInfoCard({
    super.key,
    required this.node,
    required this.accent,
    required this.outgoing,
    required this.incoming,
    required this.onOpen,
    this.onClose,
    this.onCenter,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final cs = theme.colors;
    final l10n = context.l10n;
    final preview = node.preview?.trim() ?? '';
    final date = TimeFormat.longDate(node.time);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - t)),
          child: child,
        ),
      ),
      child: Semantics(
        button: true,
        label: l10n.diary.graphOpenDiary,
        child: MSurface(
          level: .raised,
          onTap: onOpen,
          child: Padding(
            padding: const .fromLTRB(14, 11, 4, 11),
            child: Row(
              children: [
                Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(color: accent, shape: .circle),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: .start,
                    mainAxisSize: .min,
                    children: [
                      Text(
                        preview.isEmpty ? date : preview,
                        maxLines: 1,
                        overflow: .ellipsis,
                        style: theme.typography.titleSmall.emphasized.text,
                      ),
                      if (preview.isNotEmpty ||
                          outgoing > 0 ||
                          incoming > 0) ...[
                        const SizedBox(height: 3),
                        Row(
                          spacing: 6,
                          children: [
                            if (preview.isNotEmpty)
                              Flexible(
                                child: Text(
                                  date,
                                  maxLines: 1,
                                  overflow: .ellipsis,
                                  style: theme.typography.labelSmall.textMuted,
                                ),
                              ),
                            if (outgoing > 0)
                              MTag(
                                icon: LucideIcons.arrowUpRight,
                                iconColor: cs.chartOutgoing,
                                label: '$outgoing',
                              ),
                            if (incoming > 0)
                              MTag(
                                icon: LucideIcons.arrowDownLeft,
                                iconColor: cs.chartIncoming,
                                label: '$incoming',
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                if (onCenter != null)
                  MIconButton(
                    size: .sm,
                    tooltip: l10n.diary.graphSetAsCenter,
                    icon: const Icon(LucideIcons.crosshair, size: 20),
                    onPressed: onCenter,
                  ),
                Icon(LucideIcons.chevronRight, color: cs.textMuted),
                if (onClose != null)
                  MIconButton(
                    size: .sm,
                    tooltip: context.muiL10n.close,
                    icon: const Icon(LucideIcons.x, size: 20),
                    onPressed: onClose,
                  )
                else
                  const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
