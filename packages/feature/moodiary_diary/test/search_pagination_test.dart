import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/application/search_controller.dart';
import 'package:moodiary_models/moodiary_models.dart';

void main() {
  late MoodiaryDatabase db;
  late ProviderContainer container;

  setUp(() async {
    db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await db.customStatement('PRAGMA foreign_keys = ON');
    final repository = DiaryRepository(db);
    final tag = Tag.legacy('Travel');
    await TagRepository(db).insertATag(tag);
    await repository.insertDiaries([
      for (var i = 0; i < 40; i++)
        Diary.create(
          content: TiptapContent.wrapPlainText('今天吃了一个苹果'),
          contentText: '今天吃了一个苹果',
          mood: null,
          imageName: const [],
          audioName: const [],
          videoName: const [],
          tagIds: i < 35 ? [tag.id] : [],
          type: .tiptap,
        ),
    ]);
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [diaryRepositoryProvider.overrideWithValue(repository)],
    );
  });

  test(
    'date and place browsing use the same filters for counts and pages',
    () async {
      final place = Place.create(name: 'Harbour', latitude: 1, longitude: 2);
      final repo = container.read(diaryRepositoryProvider);
      final places = PlaceRepository(db, repo);
      addTearDown(places.dispose);
      await places.insertAPlace(place);
      await repo.insertADiary(
        Diary.empty(type: .tiptap).copyWith(
          placeId: place.id,
          contentText: '苹果',
          content: TiptapContent.wrapPlainText('苹果'),
        ),
      );
      final controller = container.read(diarySearchControllerProvider.notifier);
      await controller.browse(datePreset: .last30Days);
      expect(container.read(diarySearchControllerProvider).totalCount, 41);
      await controller.loadMore();
      expect(
        container.read(diarySearchControllerProvider).results,
        hasLength(41),
      );
      await controller.setPlace(place.id);
      expect(container.read(diarySearchControllerProvider).totalCount, 1);
      await controller.search('苹果');
      expect(
        container
            .read(diarySearchControllerProvider)
            .results
            .single
            .diary
            .placeId,
        place.id,
      );
      await controller.resetFilters();
      expect(container.read(diarySearchControllerProvider).totalCount, 41);
    },
  );

  test('custom same-day searches stop at the next local midnight', () async {
    final repository = container.read(diaryRepositoryProvider);
    final controller = container.read(diarySearchControllerProvider.notifier);
    await controller.search('苹果');
    for (final day in [DateTime(2024, 3, 10), DateTime(2024, 11, 3)]) {
      final next = DateTime(day.year, day.month, day.day + 1);
      for (final instant in [
        day.subtract(const Duration(minutes: 1)),
        day,
        next.subtract(const Duration(minutes: 1)),
        next,
      ]) {
        await repository.insertADiary(
          Diary.empty(type: .tiptap).copyWith(
            time: instant,
            contentText: '苹果',
            content: TiptapContent.wrapPlainText('苹果'),
          ),
        );
      }
      await controller.setCustomRange(day, day);
      final state = container.read(diarySearchControllerProvider);
      expect(
        state.results.map((hit) => hit.diary.time.toLocal()),
        unorderedEquals([day, next.subtract(const Duration(minutes: 1))]),
      );
      expect((state.customStart, state.customEnd), (day, day));
    }
  });

  test('换查询会作废在途的 loadMore，不会把分页卡死', () async {
    final controller = container.read(diarySearchControllerProvider.notifier);
    await controller.search('苹果');
    expect(container.read(diarySearchControllerProvider).totalCount, 40);
    expect(container.read(diarySearchControllerProvider).hasMore, isTrue);

    final pending = controller.loadMore();
    await controller.search('苹果');
    await pending;

    final state = container.read(diarySearchControllerProvider);
    expect(state.isLoadingMore, isFalse, reason: '过期的 loadMore 不清标志');
    expect(state.results, hasLength(30));

    await controller.loadMore();
    expect(
      container.read(diarySearchControllerProvider).results,
      hasLength(40),
    );
  });

  test(
    'tag-only pagination retains the filter and drops stale pages',
    () async {
      final controller = container.read(diarySearchControllerProvider.notifier);
      await controller.setTag('Travel');
      expect(container.read(diarySearchControllerProvider).totalCount, 35);
      expect(
        container.read(diarySearchControllerProvider).results,
        hasLength(30),
      );
      await controller.loadMore();
      final results = container.read(diarySearchControllerProvider).results;
      expect(results, hasLength(35));
      expect(
        results.every(
          (hit) => hit.diary.tagIds.contains(Tag.legacyId('Travel')),
        ),
        isTrue,
      );

      await controller.setTag('Travel');
      final pending = controller.loadMore();
      await controller.setTag(null);
      await pending;
      final state = container.read(diarySearchControllerProvider);
      expect(state.results, isEmpty);
      expect(state.totalCount, 0);
      expect(state.isLoadingMore, isFalse);
    },
  );
}
