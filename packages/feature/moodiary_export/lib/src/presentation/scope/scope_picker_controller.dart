import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';

import '../../data/export_scope.dart';

class ScopePickerController extends ChangeNotifier {
  ScopePickerController(ExportScope initial) : kind = initial.kind {
    switch (initial) {
      case CategoryScope(:final categoryIds):
        this.categoryIds.addAll(categoryIds);
      case DateRangeScope(:final from, :final to):
        range = (start: from, end: to);
      case PickedScope(:final diaryIds):
        pickedIds.addAll(diaryIds);
      case AllDiariesScope():
        break;
    }
  }

  ExportScopeKind kind;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  final Set<String?> categoryIds = {};
  MDateRange? range;
  final Set<String> pickedIds = {};

  List<Category> categories = const [];
  List<Diary> diaries = const [];
  bool loading = true;
  Map<String?, int> categoryCounts = const {};

  bool get allSelected =>
      diaries.isNotEmpty && pickedIds.length == diaries.length;

  int count(ExportScope? scope) => switch (scope) {
    AllDiariesScope() => diaries.length,
    CategoryScope(:final categoryIds) => categoryIds.fold<int>(
      0,
      (n, id) => n + (categoryCounts[id] ?? 0),
    ),
    PickedScope(:final diaryIds) => diaryIds.length,
    DateRangeScope() => scope.filter(diaries).length,
    null => 0,
  };

  Future<void> load(
    CategoryRepository repository,
    DiaryRepository diariesRepository, {
    required bool includeEmpty,
  }) async {
    final all = await diariesRepository.getAllDiaries();
    final visible = all.where((d) => d.show).toList()
      ..sort((a, b) => b.time.compareTo(a.time));

    final ids = visible
        .map((d) => d.categoryId)
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet();
    final categories = (await repository.getAllCategories())
        .where(
          (category) =>
              includeEmpty ? category.id.isNotEmpty : ids.contains(category.id),
        )
        .toList();
    categories.sort((a, b) => a.categoryName.compareTo(b.categoryName));

    if (_disposed) return;

    diaries = visible;
    this.categories = categories;
    final counts = <String?, int>{
      for (final category in categories) category.id: 0,
    };
    for (final diary in visible) {
      final id = counts.containsKey(diary.categoryId) ? diary.categoryId : null;
      counts[id] = (counts[id] ?? 0) + 1;
    }
    categoryCounts = counts;
    categoryIds.retainAll(counts.keys);
    pickedIds.retainAll(visible.map((diary) => diary.id));
    loading = false;
    notifyListeners();
  }

  ExportScope? selection(Translations l10n) => switch (kind) {
    .all => const AllDiariesScope(),
    .category =>
      categoryIds.isEmpty
          ? null
          : CategoryScope({...categoryIds}, _categoryLabel(l10n)),
    .dateRange =>
      range == null ? null : DateRangeScope(range!.start, range!.end),
    .picked => pickedIds.isEmpty ? null : PickedScope({...pickedIds}),
  };

  String _categoryLabel(Translations l10n) {
    final names = categoryIds.map((id) {
      if (id == null || id.isEmpty) return l10n.export.uncategorized;
      return categories
              .where((c) => c.id == id)
              .map((c) => c.categoryName)
              .firstOrNull ??
          l10n.export.deletedCategory;
    }).toList();
    return names.length <= 2
        ? names.join(l10n.common.listSep)
        : l10n.common.categoryCount(count: names.length);
  }

  void setRange(MDateRange? value) {
    range = value;
    notifyListeners();
  }

  void pick(String id, bool selected) {
    selected ? pickedIds.add(id) : pickedIds.remove(id);
    notifyListeners();
  }

  void selectAll(bool selected) {
    pickedIds.clear();
    if (selected) pickedIds.addAll(diaries.map((d) => d.id));
    notifyListeners();
  }

  void checkCategory(String? id, bool selected) {
    selected ? categoryIds.add(id) : categoryIds.remove(id);
    notifyListeners();
  }

  void selectKind(ExportScopeKind? value) {
    kind = value!;
    notifyListeners();
  }
}
