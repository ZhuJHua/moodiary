import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_export/src/data/export_scope.dart';
import 'package:moodiary_models/moodiary_models.dart';

void main() {
  test(
    'date export includes both local boundary dates across a clock change',
    () async {
      final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final diaries = DiaryRepository(db);
      for (final instant in [
        DateTime(2024, 11, 2, 23, 59),
        DateTime(2024, 11, 3),
        DateTime(2024, 11, 3, 23, 59),
        DateTime(2024, 11, 4),
      ]) {
        await diaries.insertADiary(
          Diary.empty(type: .markdown).copyWith(time: instant.toUtc()),
        );
      }
      final day = DateTime(2024, 11, 3);
      final result = await DateRangeScope(
        day,
        day,
      ).resolve(diaries, CategoryRepository(db));
      expect(result.map((entry) => entry.time.toLocal()), [
        day,
        DateTime(2024, 11, 3, 23, 59),
      ]);
    },
  );
  test(
    'uncategorized includes every visible diary without an active category',
    () async {
      final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final categories = CategoryRepository(db);
      final diaries = DiaryRepository(db);
      for (final id in ['active', 'deleted']) {
        await categories.insertACategory(
          Category.create(categoryName: id)
              .copyWith(id: id, deleted: id == 'deleted'),
        );
      }
      for (final id in [null, '', 'active', 'deleted', 'missing']) {
        await diaries.insertADiary(
          Diary.empty(type: .tiptap).copyWith(id: 'diary-$id', categoryId: id),
        );
      }
      final uncategorized = await const CategoryScope({
        null,
      }, '').resolve(diaries, categories);
      expect(
        uncategorized.map((d) => d.id),
        unorderedEquals([
          'diary-null',
          'diary-',
          'diary-deleted',
          'diary-missing',
        ]),
      );
      final selected = await const CategoryScope({
        'active',
        'deleted',
      }, '').resolve(diaries, categories);
      expect(selected.map((d) => d.id), ['diary-active']);
    },
  );
}
