import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_models/moodiary_models.dart';

List<T> applyListEvent<T>(
  List<T> list,
  DiaryEvent event, {
  required bool Function(Diary) belongs,
  required String Function(T) idOf,
  required T Function(Diary) project,
  required Comparator<T> compare,
  bool mayHaveBefore = false,
  required bool mayHaveMore,
}) {
  switch (event) {
    case DiaryDeleted(:final id):
      if (!list.any((item) => idOf(item) == id)) return list;
      return list.where((item) => idOf(item) != id).toList();
    case DiaryCreated(:final diary) || DiaryUpdated(:final diary):
      final index = list.indexWhere((item) => idOf(item) == diary.id);
      List<T> removeExisting() =>
          index == -1 ? list : (list.toList()..removeAt(index));
      if (!belongs(diary)) return removeExisting();
      final item = project(diary);
      if (index != -1 && list[index] == item) return list;
      if (mayHaveBefore && list.isNotEmpty && compare(item, list.first) < 0) {
        return removeExisting();
      }
      if (mayHaveMore && list.isNotEmpty && compare(item, list.last) > 0) {
        return removeExisting();
      }
      final updated = list.toList();
      if (index == -1) {
        updated.add(item);
      } else {
        updated[index] = item;
      }
      return updated..sort(compare);
  }
}

Future<int> softDeleteDiariesByIds(
  DiaryRepository repository,
  Set<String> ids,
) async {
  var count = 0;
  for (final id in ids) {
    try {
      final diary = await repository.getDiaryByBusinessId(id);
      if (diary == null || !diary.show) continue;
      await repository.setVisibility(diary, show: false);
      count += 1;
    } catch (e, s) {
      logger.e('soft delete failed: $id', error: e, stackTrace: s);
    }
  }
  return count;
}
