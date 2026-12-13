import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

enum DiaryCitationState { loading, ready, recycled, missing }

class DiaryCitationCard extends StatelessWidget {
  final DiaryCitationState state;
  final DateTime? time;
  final String preview;
  final DiaryMood? mood;
  final String? weatherIcon;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;
  final double? width;
  final Color? color;

  const DiaryCitationCard({
    super.key,
    required this.state,
    this.time,
    this.preview = '',
    this.mood,
    this.weatherIcon,
    this.onTap,
    this.onRemove,
    this.width,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.theme.colors;
    final typography = context.theme.typography;
    final muted = state != .ready;
    final accent = muted
        ? scheme.divider
        : mood?.colorOf(context) ?? scheme.divider;

    final Widget body = switch (state) {
      .loading => Column(
        crossAxisAlignment: .start,
        mainAxisSize: .min,
        children: [
          _bar(scheme, 56),
          const SizedBox(height: 6),
          _bar(scheme, 96),
        ],
      ),
      .missing => Text(
        l10n.diary.linkNotFound,
        maxLines: 1,
        overflow: .ellipsis,
        style: typography.bodySmall.textMuted,
      ),
      .recycled || .ready => Column(
        crossAxisAlignment: .start,
        mainAxisSize: .min,
        children: [
          Row(
            children: [
              if (state == .ready) ...[
                MoodGlyph(mood: mood, size: 14),
                const SizedBox(width: 5),
              ],
              if (time case final t?)
                Text(
                  TimeFormat.monthDay(t),
                  style: typography.labelSmall.textMuted,
                ),
              if (state == .recycled) ...[
                const SizedBox(width: 6),
                Text(
                  l10n.diary.citationRecycled,
                  style: typography.labelSmall.textMuted,
                ),
              ] else if (qweatherIcon(weatherIcon) case final icon?) ...[
                const SizedBox(width: 5),
                Icon(icon, size: 12, color: scheme.textMuted),
              ],
            ],
          ),
          if (preview.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              preview.trim(),
              maxLines: 1,
              overflow: .ellipsis,
              style: muted
                  ? typography.bodySmall.textMuted
                  : typography.bodySmall.text,
            ),
          ],
        ],
      ),
    };

    return SizedBox(
      width: width,
      child: MSurface(
        color: color,
        onTap: state == .ready ? onTap : null,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: .stretch,
            children: [
              ColoredBox(color: accent, child: const SizedBox(width: 3)),
              Expanded(
                child: Padding(
                  padding: const .fromLTRB(10, 8, 10, 8),
                  child: body,
                ),
              ),
              if (onRemove case final remove?)
                MInkWell.fade(
                  onTap: remove,
                  child: Padding(
                    padding: const .symmetric(horizontal: 10),
                    child: Icon(
                      LucideIcons.x,
                      size: 16,
                      color: scheme.textMuted,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static const double _kSkeletonBarHeight = 10;

  Widget _bar(MuiColors scheme, double width) => SizedBox(
    width: width,
    height: _kSkeletonBarHeight,
    child: DecoratedBox(
      decoration: MuiShape.decoration(
        color: scheme.fill,
        borderRadius: BorderRadius.circular(
          MuiRadius.forHeight(_kSkeletonBarHeight),
        ),
      ),
    ),
  );
}
