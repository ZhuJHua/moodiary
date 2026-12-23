import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

abstract final class MobileViewModeSheet {
  static const List<DiarySort> _timelineSorts = [.timeDesc, .timeAsc];

  static bool get _showModes => ViewModeType.values.length > 1;

  static List<DiarySort> _availableSorts(int mode) =>
      ViewModeType.getType(mode) == .timeline
      ? _timelineSorts
      : DiarySort.values;

  static String _modeLabel(BuildContext context, ViewModeType type) =>
      switch (type) {
        .timeline => context.l10n.diary.viewModeTimeline,
        .feed => context.l10n.diary.viewModeFeed,
      };

  static String _sortLabel(BuildContext context, DiarySort sort) =>
      switch (sort) {
        .timeDesc => context.l10n.diary.sortNewestFirst,
        .timeAsc => context.l10n.diary.sortOldestFirst,
        .lastModifiedDesc => context.l10n.diary.sortModifiedFirst,
      };

  static Future<void> show(BuildContext context) {
    var mode = MoodiaryKVs.homeViewMode.get() ?? ViewModeType.timeline.number;
    var sort = MoodiaryKVs.homeSortMode.get() ?? DiarySort.timeDesc.number;

    bool coerceSort() {
      if (!_availableSorts(mode).any((item) => item.number == sort)) {
        sort = DiarySort.timeDesc.number;
        return true;
      }
      return false;
    }

    if (coerceSort()) {
      MoodiaryKVs.homeSortMode.set(sort);
    }

    return MMenu.showBuilder<void>(
      context,
      alignEnd: true,
      builder: (menuContext, rebuild) {
        final l10n = menuContext.l10n;
        final sorts = _availableSorts(mode);
        return [
          if (_showModes) ...[
            MMenuHeader(l10n.diary.viewModeTitle),
            for (final type in ViewModeType.values)
              MMenuEntry<void>(
                value: null,
                label: _modeLabel(menuContext, type),
                selected: mode == type.number,
                closeOnSelect: false,
                onSelected: () {
                  if (mode == type.number) return;
                  mode = type.number;
                  final coerced = coerceSort();
                  MoodiaryKVs.homeViewMode.set(mode);
                  if (coerced) MoodiaryKVs.homeSortMode.set(sort);
                  rebuild();
                },
              ),
            const MMenuDivider(),
          ],
          MMenuHeader(l10n.diary.sortTitle),
          for (final item in sorts)
            MMenuEntry<void>(
              value: null,
              label: _sortLabel(menuContext, item),
              selected: sort == item.number,
              closeOnSelect: false,
              onSelected: () {
                if (sort == item.number) return;
                sort = item.number;
                MoodiaryKVs.homeSortMode.set(sort);
                rebuild();
              },
            ),
        ];
      },
    );
  }
}
