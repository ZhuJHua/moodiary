import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_models/moodiary_models.dart';

void main() {
  late MoodiaryDatabase db;
  late TagRepository repo;

  setUp(() {
    db = MoodiaryDatabase.forTesting(
      NativeDatabase.memory(
        setup: (raw) => raw.execute('PRAGMA foreign_keys = ON'),
      ),
    );
    repo = TagRepository(db);
  });
  tearDown(() => db.close());

  test('ensure normalizes and reuses the smallest active id', () async {
    for (final id in ['z', 'a', '0']) {
      await repo.insertATag(
        Tag.legacy('two words').copyWith(id: id, deleted: id == '0'),
      );
    }
    final event = repo.tagEvents.first;
    final ids = await repo.ensureTags([
      ' # two\twords ',
      '#',
      ' #new ',
      'two words',
      'new',
    ]);
    expect(ids, hasLength(2));
    expect(ids.first, 'a');
    expect(ids.last, isNot(Tag.legacyId('new')));
    expect((await event).fromSync, isFalse);
    final created = (await repo.getTagById(ids.last))!;
    expect(created.name, 'new');
    expect(created.deleted, isFalse);
    expect(await repo.ensureTags(['new', 'two words']), ids.reversed);
  });

  test('chip edits match all active ids with the input name', () {
    final legacy = Tag.legacy('two words');
    final created = Tag.create('two words');
    final deleted = created.copyWith(id: 'deleted', deleted: true);
    final other = Tag.create('other');
    final byId = {
      for (final tag in [legacy, created, deleted, other]) tag.id: tag,
    };
    final ids = ['missing', created.id, deleted.id, legacy.id, other.id];
    final matches = tagIdsWithName(ids, byId, Tag.normalize(' #two  words ')!);
    expect(matches, [created.id, legacy.id]);
    expect(ids.where((id) => !matches.contains(id)), [
      'missing',
      deleted.id,
      other.id,
    ]);
  });

  test('legacy adoption preserves renamed and deleted rows', () async {
    final event = repo.tagEvents.first;
    final ids = await repo.adoptLegacyTags(['#Alpha', 'Alpha', 'Beta']);
    expect(ids, [Tag.legacyId('Alpha'), Tag.legacyId('Beta')]);
    expect((await event).fromSync, isTrue);
    final created = (await repo.getTagById(ids.last))!;
    expect(created, Tag.legacy('Beta'));
    expect(created.lastModified.millisecondsSinceEpoch, 0);
    await repo.renameTag('Alpha', 'Renamed');
    await repo.deleteTag('Beta');
    final deleted = await repo.getTagById(ids.last);
    expect(await repo.adoptLegacyTags(['Alpha', 'Beta']), ids);
    final byId = await repo.getTagsByIds([...ids, 'missing']);
    expect(byId[ids.last]!.deleted, isTrue);
    expect(byId[ids.last], deleted);
    expect(byId[ids.first]!.name, 'Renamed');
    expect((await repo.ensureTags(['Alpha'])).single, isNot(ids.first));
    expect(await repo.getAllTags(includeDeleted: true), hasLength(3));
  });

  test(
    'legacy adoption can revive deleted rows and preserve live rows',
    () async {
      final renamed = Tag.legacy('Alpha').copyWith(name: 'Renamed');
      final deleted = Tag.legacy('Beta')
          .copyWith(name: 'Local name', deleted: true);
      await repo.insertATag(renamed);
      await repo.insertATag(deleted);
      final events = <TagEvent>[];
      final subscription = repo.tagEvents.listen(events.add);
      addTearDown(subscription.cancel);

      final ids = await repo.adoptLegacyTags([
        'Alpha',
        ' # Beta ',
      ], restoring: true);

      expect(ids, [renamed.id, deleted.id]);
      expect(await repo.getTagById(renamed.id), renamed);
      final revived = (await repo.getTagById(deleted.id))!;
      expect(revived.deleted, isFalse);
      expect(revived.name, 'Beta');
      expect(revived.lastModified.isAfter(deleted.lastModified), isTrue);
      expect(events.single.fromSync, isTrue);
    },
  );

  test(
    'usage groups equal names and counts distinct visible diaries',
    () async {
      for (final (id, name) in [
        ('a', 'Alpha'),
        ('b', 'Alpha'),
        ('c', 'Beta'),
        ('d', 'Unused'),
      ]) {
        await repo.insertATag(Tag.legacy(name).copyWith(id: id));
      }
      final diaries = DiaryRepository(db);
      for (final (id, ids, time, show) in [
        ('first', ['a', 'b', 'c'], 1, true),
        ('second', ['a'], 3, true),
        ('hidden', ['b', 'd'], 9, false),
      ]) {
        await diaries.insertADiary(
          Diary.empty(type: .tiptap)
              .copyWith(id: id, tagIds: ids, time: dbToTime(time), show: show),
          index: .skip,
        );
      }
      final usage = await repo.getTagUsage();
      expect(usage.map((t) => (t.name, t.count, t.lastUsed)), [
        ('Alpha', 2, dbToTime(3)),
        ('Beta', 1, dbToTime(1)),
        ('Unused', 0, null),
      ]);
      expect(await repo.renameTag('Alpha', ' # Beta '), 2);
      final merged = (await repo.getTagUsage()).first;
      expect((merged.name, merged.count), ('Beta', 2));
      final lookup = await repo.getTagsByIds(['a', 'b', 'c']);
      expect(resolveTagNames(['unknown', 'b', 'a', 'c'], lookup), [
        (id: 'b', name: 'Beta'),
      ]);
      expect(await repo.deleteTag('Beta'), 3);
      expect((await repo.getTagUsage()).single.name, 'Unused');
      expect(resolveTagNames(['b'], await repo.getTagsByIds(['b'])), isEmpty);
    },
  );

  test('tagsByIdProvider includes deleted tags, skips usage, and ignores diary edits', () async {
    final spy = _SpyTagRepository(db);
    addTearDown(spy.dispose);
    final diaries = DiaryRepository(db);
    addTearDown(diaries.dispose);

    final active = Tag.create('Work');
    final deleted = Tag.create('Archived').copyWith(deleted: true);
    await spy.insertATag(active);
    await spy.insertATag(deleted);
    spy.resetCounts();

    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        tagRepositoryProvider.overrideWithValue(spy),
        diaryRepositoryProvider.overrideWithValue(diaries),
      ],
    );
    container.listen(tagsByIdProvider, (_, _) {});
    final initial = await container.read(tagsByIdProvider.future);
    expect(initial, {active.id: active, deleted.id: deleted});
    expect(spy.allTagsCalls, 1);
    expect(spy.usageCalls, 0);

    final entry = Diary.empty(type: .tiptap)
        .copyWith(id: 'd1', tagIds: [active.id]);
    await diaries.insertADiary(entry, index: .skip);
    await diaries.updateADiary(
      newDiary: entry.copyWith(contentText: 'edited'),
      index: .skip,
    );
    await Future<void>.delayed(const Duration(milliseconds: 250));
    expect(spy.allTagsCalls, 1);
    expect(spy.usageCalls, 0);

    final addedIds = await spy.ensureTags(['Fresh']);
    await pumpEventQueue();
    final refreshed = await container.read(tagsByIdProvider.future);
    expect(refreshed[addedIds.single]?.name, 'Fresh');
    expect(spy.allTagsCalls, 2);
    expect(spy.usageCalls, 0);

    container.listen(tagCatalogProvider, (_, _) {});
    final catalog = await container.read(tagCatalogProvider.future);
    expect(catalog.byId, refreshed);
    expect(catalog.usage.map((u) => (u.name, u.count)), [
      ('Work', 1),
      ('Fresh', 0),
    ]);
    expect(spy.allTagsCalls, 2);
    expect(spy.usageCalls, 1);
  });
}

class _SpyTagRepository extends TagRepository {
  _SpyTagRepository(super.db);

  int allTagsCalls = 0;
  int usageCalls = 0;

  void resetCounts() {
    allTagsCalls = 0;
    usageCalls = 0;
  }

  @override
  Future<List<Tag>> getAllTags({bool includeDeleted = false}) {
    allTagsCalls++;
    return super.getAllTags(includeDeleted: includeDeleted);
  }

  @override
  Future<List<TagUsage>> getTagUsage() {
    usageCalls++;
    return super.getTagUsage();
  }
}
