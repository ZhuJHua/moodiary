import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';

void main() {
  late MoodiaryDatabase db;
  late DiaryRepository repo;
  setUp(() {
    db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    repo = DiaryRepository(db);
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
  });
  Diary makeDiary(String id, String text, {List<String> tagIds = const []}) =>
      Diary.empty(type: .tiptap).copyWith(
        id: id,
        content: TiptapContent.wrapPlainText(text),
        contentText: text,
        tagIds: tagIds,
      );
  test(
    'a calendar day takes its first cover and first text independently',
    () async {
      final day = DateTime(2026, 7, 10);
      final cover = makeDiary('cover', '').copyWith(
        time: day.add(const Duration(hours: 1)),
        mood: .good,
        videoName: ['morning.mp4'],
        content: TiptapContent.ensureMedia(
          TiptapContent.wrapPlainText(''),
          images: [],
          audios: [],
          videos: ['morning.mp4'],
        ),
      );
      await repo.insertDiaries([
        makeDiary(
          'text',
          'Later\nwords',
        ).copyWith(time: day.add(const Duration(hours: 2)), mood: .bad),
        cover,
        makeDiary('empty', '').copyWith(time: day),
      ]);
      final container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [moodiaryDatabaseProvider.overrideWithValue(db)],
      );
      container.listen(dashboardControllerProvider, (_, _) {});
      final stats = await container.read(dashboardControllerProvider.future);
      final writing = stats.byDay[day]!;
      expect(writing.ids, ['empty', 'cover', 'text']);
      expect(writing.coverName, 'morning.mp4');
      expect(writing.coverIsVideo, isTrue);
      expect(writing.preview, 'Later words');
      expect(writing.mood, DiaryMood.good);
    },
  );

  test('标签列表跟随日记和标签事件更新', () async {
    final tags = TagRepository(db);
    final first = Tag.create('Trip');
    final second = Tag.create('Trip');
    await tags.insertATag(first);
    await tags.insertATag(second);
    final diary = makeDiary('a', '一');
    await repo.insertADiary(diary);
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        diaryRepositoryProvider.overrideWithValue(repo),
        tagRepositoryProvider.overrideWithValue(tags),
      ],
    );
    final provider = diaryControllerProvider(tagName: 'Trip');
    container.listen(provider, (_, _) {});
    expect((await container.read(provider.future)).items, isEmpty);

    Future<List<String>> ids() async {
      await Future<void>.delayed(Duration.zero);
      await container.pump();
      return (await container.read(provider.future)).items
          .map((d) => d.id)
          .toList();
    }

    await repo.updateADiary(newDiary: diary.copyWith(tagIds: [second.id]));
    expect(await ids(), ['a']);
    await repo.updateADiary(newDiary: diary);
    expect(await ids(), isEmpty);
    await repo.updateADiary(newDiary: diary.copyWith(tagIds: [first.id]));
    expect(await ids(), ['a']);
    await tags.renameTag('Trip', 'Travel');
    expect(await ids(), isEmpty);
    await tags.renameTag('Travel', 'Trip');
    expect(await ids(), ['a']);
  });

  test('unrelated tag events preserve loaded diary pages', () async {
    final tags = TagRepository(db);
    final trip = Tag.create('Trip');
    await tags.insertATag(trip);
    await repo.insertDiaries([
      for (var index = 0; index < 31; index++)
        makeDiary('extra-$index', '二', tagIds: [trip.id]),
    ]);
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        diaryRepositoryProvider.overrideWithValue(repo),
        tagRepositoryProvider.overrideWithValue(tags),
      ],
    );
    final provider = diaryControllerProvider(tagName: trip.name);
    container.listen(provider, (_, _) {});
    expect((await container.read(provider.future)).items, hasLength(30));
    await container.read(provider.notifier).loadMore();
    final pages = await container.read(provider.future);
    expect(pages.items, hasLength(31));
    await tags.insertATag(Tag.create('Unrelated'));
    await Future<void>.delayed(Duration.zero);
    await tags.getAllTags();
    await container.pump();
    expect(await container.read(provider.future), same(pages));
  });

  test('batch delete includes selected IDs beyond the visible page', () async {
    await repo.insertDiaries([
      for (var index = 0; index < 32; index++)
        makeDiary('entry-$index', 'text'),
    ]);
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [diaryRepositoryProvider.overrideWithValue(repo)],
    );
    final provider = diaryControllerProvider();
    container.listen(provider, (_, _) {});
    final page = await container.read(provider.future);
    final fullDiary = await repo.getDiaryByBusinessId(page.items.first.id);
    expect(page.items.first, diarySummaryFromDiary(fullDiary!));
    final visible = page.items.map((diary) => diary.id).toSet();
    final outside = {for (var index = 0; index < 32; index++) 'entry-$index'}
        .difference(visible);
    final selected = {visible.first, ...outside};
    final moved = await container
        .read(provider.notifier)
        .softDeleteByIds(selected);
    expect(moved, unorderedEquals(selected));
    expect(
      (await repo.getRecycleBinDiaries()).map((d) => d.id),
      unorderedEquals(selected),
    );
    final restoreResult = await restoreDiariesByIds(repo, moved);
    expect(restoreResult, (
      restored: selected.length,
      alreadyVisible: 0,
      failed: 0,
    ));
    expect(await repo.getRecycleBinDiaries(), isEmpty);

    // Restoring a mix of already-visible and missing IDs reports counts accurately.
    final mixed = await restoreDiariesByIds(repo, [
      selected.first,
      'missing-id',
    ]);
    expect(mixed, (restored: 0, alreadyVisible: 1, failed: 1));
  });

  test(
    'recycle bin clear finishes all deletes after listener leaves',
    () async {
      final firstDeleteStarted = Completer<void>();
      final allowFirstDelete = Completer<void>();
      final deletedIds = <String>[];
      final fakeRepo = _DelayedDeleteRepo(
        entries: [
          makeDiary('r1', 'one').copyWith(show: false),
          makeDiary('r2', 'two').copyWith(show: false),
          makeDiary('r3', 'three').copyWith(show: false),
        ],
        onDelete: (id) async {
          if (id == 'r1') {
            firstDeleteStarted.complete();
            await allowFirstDelete.future;
          }
          deletedIds.add(id);
          return true;
        },
      );
      final container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [diaryRepositoryProvider.overrideWithValue(fakeRepo)],
      );
      final sub = container.listen(recycleBinDiariesProvider, (_, _) {});
      expect(
        await container.read(recycleBinDiariesProvider.future),
        hasLength(3),
      );

      final clearing = container
          .read(recycleBinDiariesProvider.notifier)
          .clear();
      await firstDeleteStarted.future;
      // Simulate leaving the recycle bin route while deletion is in flight.
      sub.close();
      await container.pump();
      allowFirstDelete.complete();

      expect(await clearing, 3);
      expect(deletedIds, ['r1', 'r2', 'r3']);
    },
  );

  test('intervening tail-excluded restore invalidates hidden-window bypass to keep pagination contiguous', () async {
    final base = DateTime(2026, 6, 1);
    final intervening = makeDiary(
      'd-between',
      'Between',
    ).copyWith(time: base.subtract(const Duration(hours: 57)), show: false);
    await repo.insertDiaries([
      for (var i = 0; i < 35; i++)
        makeDiary(
          'd-$i',
          'Entry $i',
        ).copyWith(time: base.subtract(Duration(hours: i * 2))),
      intervening,
    ]);

    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [diaryRepositoryProvider.overrideWithValue(repo)],
    );
    final provider = diaryControllerProvider();
    container.listen(provider, (_, _) {});
    final initial = await container.read(provider.future);
    expect(initial.hasMore, isTrue);
    expect(initial.items, hasLength(30));
    expect(initial.items.last.id, 'd-29');

    // Hide tail item d-29.
    final moved = await container.read(provider.notifier).softDeleteByIds({
      'd-29',
    });
    await container.pump();
    expect(moved, ['d-29']);
    expect(container.read(provider).value!.items, hasLength(29));

    // Restore the intervening diary (excluded by tail guard) before restoring d-29.
    await restoreDiariesByIds(repo, ['d-between']);
    await restoreDiariesByIds(repo, ['d-29']);
    await container.pump();

    // Neither should jump over each other; loading next page must be contiguous
    // without skipping d-between or duplicating d-29.
    await container.read(provider.notifier).loadMore();
    final ids = [
      for (final item in container.read(provider).value!.items) item.id,
    ];
    expect(ids.toSet(), hasLength(ids.length));
    expect(ids.indexOf('d-between'), greaterThan(ids.indexOf('d-28')));
    expect(ids.indexOf('d-29'), greaterThan(ids.indexOf('d-between')));
  });

  test('recycle bin clear skips a diary restored concurrently before deletion reaches it', () async {
    await repo.insertDiaries([
      makeDiary('r1', 'one').copyWith(show: false),
      makeDiary('r2', 'two').copyWith(show: false),
    ]);
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [diaryRepositoryProvider.overrideWithValue(repo)],
    );
    container.listen(recycleBinDiariesProvider, (_, _) {});
    expect(
      await container.read(recycleBinDiariesProvider.future),
      hasLength(2),
    );

    // Restore r2 before deleteADiary(..., onlyHidden: true) deletes it.
    final r2 = (await repo.getDiaryByBusinessId('r2'))!;
    await repo.setVisibility(r2, show: true);

    expect(await repo.deleteADiary('r2', onlyHidden: true), isFalse);
    expect(await repo.getDiaryByBusinessId('r2'), isNotNull);
    expect(await repo.deleteADiary('r1', onlyHidden: true), isTrue);
    expect(await repo.getDiaryByBusinessId('r1'), isNull);
  });

  test('restoring a hidden diary whose sort key moved past the window does not bypass tail guard', () async {
    final base = DateTime(2026, 6, 1);
    await repo.insertDiaries([
      for (var i = 0; i < 35; i++)
        makeDiary(
          'd-$i',
          'Entry $i',
        ).copyWith(time: base.subtract(Duration(hours: i * 2))),
    ]);
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [diaryRepositoryProvider.overrideWithValue(repo)],
    );
    final provider = diaryControllerProvider();
    container.listen(provider, (_, _) {});
    final initial = await container.read(provider.future);
    expect(initial.items, hasLength(30));

    // Hide d-10, then simulate another device moving d-10's time older than
    // page tail (d-29) before restoring it.
    await container.read(provider.notifier).softDeleteByIds({'d-10'});
    await container.pump();
    final hidden = (await repo.getDiaryByBusinessId('d-10'))!;
    await repo.updateADiary(
      newDiary: hidden.copyWith(
        show: true,
        time: base.subtract(const Duration(hours: 200)),
      ),
      index: .skip,
    );
    await container.pump();

    // Tail guard must keep d-10 out of the first page until loadMore fetches it.
    expect(
      container.read(provider).value!.items.any((d) => d.id == 'd-10'),
      isFalse,
    );
    await container.read(provider.notifier).loadMore();
    final ids = [
      for (final item in container.read(provider).value!.items) item.id,
    ];
    expect(ids.toSet(), hasLength(ids.length));
    expect(ids.last, 'd-10');
  });
}

class _DelayedDeleteRepo extends Fake implements DiaryRepository {
  _DelayedDeleteRepo({required this.entries, required this.onDelete});

  final List<Diary> entries;
  final Future<bool> Function(String id) onDelete;

  @override
  Stream<DiaryEvent> get diaryEvents => const Stream.empty();

  @override
  Future<List<Diary>> getRecycleBinDiaries() async => entries;

  @override
  Future<bool> deleteADiary(String id, {bool onlyHidden = false}) =>
      onDelete(id);
}
