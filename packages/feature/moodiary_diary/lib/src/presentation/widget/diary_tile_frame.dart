import 'package:flutter/foundation.dart' show internal;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

enum DiaryCardSyncState { none, dirty, syncing }

@internal
DiaryCardSyncState watchDiaryCardSyncState(WidgetRef ref, String id) {
  final syncing = ref.watch(
    syncPendingStateProvider.select(
      (pending) =>
          pending.updateDiaryIds.contains(id) ||
          pending.newDiaryIds.contains(id),
    ),
  );
  if (syncing) return .syncing;
  final dirty = ref.watch(
    syncDirtyDiaryIdsProvider.select((ids) => ids.contains(id)),
  );
  return dirty ? .dirty : .none;
}

@internal
class SyncPendingBanner extends ConsumerWidget {
  const SyncPendingBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (newCount, updateCount) = ref.watch(
      syncPendingStateProvider.select(
        (pending) =>
            (pending.newDiaryIds.length, pending.updateDiaryIds.length),
      ),
    );
    if (newCount == 0 && updateCount == 0) return const SizedBox.shrink();

    return Padding(
      padding: const .fromLTRB(12, 12, 12, 0),
      child: SyncPendingSummaryCard(
        newCount: newCount,
        updateCount: updateCount,
        label: (newCount, updateCount) => context.l10n.sync.pendingSummary(
          parts: [
            if (newCount > 0) context.l10n.sync.pendingNew(count: newCount),
            if (updateCount > 0)
              context.l10n.sync.pendingUpdate(count: updateCount),
          ].join(' · '),
        ),
      ),
    );
  }
}

class DiaryTileFrame extends StatelessWidget {
  final Widget child;

  final EdgeInsetsGeometry padding;

  final EdgeInsetsGeometry margin;

  final bool card;

  final BorderRadius borderRadius;

  final bool selecting;
  final bool selected;

  /// 勾选圈距右上角的距离：带图卡片要整个落进图片圆角里
  final double markInset;
  final bool markOnMedia;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const DiaryTileFrame({
    super.key,
    required this.child,
    this.padding = const .fromLTRB(8, 2, 8, 6),
    this.margin = .zero,
    this.card = false,
    this.borderRadius = AppBorderRadius.mediumBorderRadius,
    this.selecting = false,
    this.selected = false,
    this.markInset = 8,
    this.markOnMedia = false,
    this.onTap,
    this.onLongPress,
  });

  static const double _kMarkSize = 18.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Padding(
      padding: margin,
      child: AnimatedContainer(
        duration: context.theme.motion.fast,
        // A full selected fill is too heavy on a neutral theme; blend 60%.
        decoration: BoxDecoration(
          color: selected
              ? Color.alphaBlend(
                  colors.selected.withValues(alpha: colors.selected.a * 0.6),
                  card ? colors.fillSubtle : colors.background,
                )
              : (card ? colors.fillSubtle : null),
          borderRadius: borderRadius,
        ),
        child: Semantics(
          container: true,
          selected: selecting ? selected : null,
          child: MInkWell(
            borderRadius: borderRadius,
            overlayColor: colors.text.withValues(alpha: 0.06),
            onTap: onTap,
            onLongPress: onLongPress,
            child: Stack(
              children: [
                Padding(padding: padding, child: child),
                if (selecting)
                  Positioned(
                    top: markInset,
                    right: markInset,
                    child: MSelectMark(
                      selected: selected,
                      size: _kMarkSize,
                      onMedia: markOnMedia,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class DiarySyncBadge extends StatelessWidget {
  final DiaryCardSyncState state;

  const DiarySyncBadge({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    if (state == .none) return const SizedBox.shrink();
    final color = context.theme.colors.textMuted;
    return state == .syncing
        ? const MSpinner(size: MSpinner.xs)
        : Icon(LucideIcons.cloudUpload, size: 14, color: color);
  }
}
