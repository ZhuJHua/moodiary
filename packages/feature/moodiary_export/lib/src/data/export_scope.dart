import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_models/moodiary_models.dart';

enum ExportScopeKind { all, category, dateRange, picked }

sealed class ExportScope {
  const ExportScope();

  Future<List<Diary>> resolve(
    DiaryRepository diaries,
    CategoryRepository categories,
  );

  ExportScopeKind get kind;

  String? get detail => null;
}

final class AllDiariesScope extends ExportScope {
  const AllDiariesScope();

  @override
  Future<List<Diary>> resolve(
    DiaryRepository diaries,
    CategoryRepository categories,
  ) async => _visibleSorted(await diaries.getAllDiaries());

  @override
  ExportScopeKind get kind => .all;
}

// categoryIds 里的 null 代表「未分类」
final class CategoryScope extends ExportScope {
  final Set<String?> categoryIds;

  final String names;

  const CategoryScope(this.categoryIds, this.names);

  @override
  Future<List<Diary>> resolve(
    DiaryRepository diaries,
    CategoryRepository categories,
  ) async {
    final all = await diaries.getAllDiaries();
    final active = {
      for (final category in await categories.getAllCategories())
        if (category.id.isNotEmpty) category.id,
    };
    return _visibleSorted(
      all.where((d) {
        return categoryIds.contains(
          active.contains(d.categoryId) ? d.categoryId : null,
        );
      }).toList(),
    );
  }

  @override
  ExportScopeKind get kind => .category;

  @override
  String? get detail => names;
}

final class DateRangeScope extends ExportScope {
  final DateTime from;
  final DateTime to;

  const DateRangeScope(this.from, this.to);

  @override
  Future<List<Diary>> resolve(
    DiaryRepository diaries,
    CategoryRepository categories,
  ) async {
    return _visibleSorted(filter(await diaries.getAllDiaries()).toList());
  }

  Iterable<Diary> filter(Iterable<Diary> diaries) {
    final start = DateTime(from.year, from.month, from.day);
    final end = DateTime(to.year, to.month, to.day, 23, 59, 59, 999);
    return diaries.where((d) {
      final local = d.time.toLocal();
      return !local.isBefore(start) && !local.isAfter(end);
    });
  }

  @override
  ExportScopeKind get kind => .dateRange;

  @override
  String? get detail => '${_d(from)} – ${_d(to)}';

  static String _d(DateTime t) =>
      '${t.year}/${t.month.toString().padLeft(2, '0')}/${t.day.toString().padLeft(2, '0')}';
}

final class PickedScope extends ExportScope {
  final Set<String> diaryIds;

  const PickedScope(this.diaryIds);

  @override
  Future<List<Diary>> resolve(
    DiaryRepository diaries,
    CategoryRepository categories,
  ) async {
    final repo = diaries;
    final picked = <Diary>[];
    for (final id in diaryIds) {
      final d = await repo.getDiaryByBusinessId(id);
      if (d != null) picked.add(d);
    }
    return _visibleSorted(picked);
  }

  @override
  ExportScopeKind get kind => .picked;
}

List<Diary> _visibleSorted(List<Diary> diaries) {
  final visible = diaries.where((d) => d.show).toList();
  visible.sort((a, b) => a.time.compareTo(b.time));
  return visible;
}
