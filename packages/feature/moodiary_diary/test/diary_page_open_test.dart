import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_diary/src/presentation/detail/diary_page.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart' show Override;

import 'support/pump.dart';

class _TrackingRepository implements DiaryRepository {
  _TrackingRepository([Diary? initial]) : stored = initial;

  Diary? stored;
  List<Diary> forwardLinks = const [];
  List<Diary> backlinks = const [];
  int forwardCalls = 0;
  int backlinkCalls = 0;
  final events = StreamController<DiaryEvent>.broadcast();

  @override
  Stream<DiaryEvent> get diaryEvents => events.stream;

  @override
  Future<Diary?> getDiaryByBusinessId(String id) async => stored;

  @override
  Future<List<Diary>> getForwardLinks(String id) async {
    forwardCalls++;
    return forwardLinks;
  }

  @override
  Future<List<Diary>> getBacklinks(String id) async {
    backlinkCalls++;
    return backlinks;
  }

  @override
  Future<void> insertADiary(
    Diary diary, {
    bool fromSync = false,
    IndexMode index = .inline,
  }) async {
    stored = diary;
    events.add(DiaryCreated(diary, fromSync: fromSync));
  }

  @override
  Future<void> updateADiary({
    required Diary newDiary,
    IndexMode index = .inline,
    bool fromSync = false,
  }) async {
    stored = newDiary;
    events.add(DiaryUpdated(newDiary, fromSync: fromSync));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Categories extends CategoryController {
  @override
  FutureOr<List<Category>> build() => [];
}

List<Override> _pageOverrides({
  required DiaryRepository repo,
  required OpenDiaryRegistry registry,
  required Override tagsOverride,
}) => [
  diaryShareHandlerProvider.overrideWithValue((_, _) async {}),
  diaryRepositoryProvider.overrideWithValue(repo),
  openDiaryRegistryProvider.overrideWithValue(registry),
  tagsOverride,
  categoryControllerProvider.overrideWith(_Categories.new),
  orderedPlacesProvider.overrideWithValue(const AsyncData([])),
  secretKvProvider(MoodiarySecureKVs.qweatherKey)
      .overrideWithValue(const AsyncData(null)),
];

void main() {
  setUpAll(setupPluralResolvers);

  setUp(() {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
  });

  testWidgets(
    'new diary mounts EditorBody, registry guard, and opaque word count on frame 1 without link or tag SQL',
    (tester) async {
      final repo = _TrackingRepository();
      addTearDown(repo.events.close);
      final registry = OpenDiaryRegistry();
      addTearDown(registry.dispose);
      var tagsByIdReads = 0;

      await tester.pumpWidget(
        muiTestApp(
          const DiaryPage(startInEdit: true),
          wrapScaffold: false,
          overrides: _pageOverrides(
            repo: repo,
            registry: registry,
            tagsOverride: tagsByIdProvider.overrideWith((_) async {
              tagsByIdReads++;
              return const {};
            }),
          ),
        ),
      );

      expect(find.byType(EditorBody), findsOneWidget);
      expect(registry.snapshot(), hasLength(1));
      expect(registry.editingSnapshot(), equals(registry.snapshot()));
      expect(repo.forwardCalls, 0);
      expect(repo.backlinkCalls, 0);
      expect(tagsByIdReads, 0);

      final countText = find.text(l10n.diary.wordCount(count: 0));
      expect(countText, findsOneWidget);
      final opacity = tester.widget<Opacity>(
        find.ancestor(of: countText, matching: find.byType(Opacity)).first,
      );
      expect(opacity.opacity, 1.0);

      await tester.tap(find.byIcon(LucideIcons.check));
      await tester.pump();
      await tester.pump();
      expect(repo.forwardCalls, 1);
      expect(repo.backlinkCalls, 1);
      expect(registry.editingSnapshot(), isEmpty);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'read mode resolves warm tags on first body frame, skips empty-link setState, and removes duplicate-name tag IDs',
    (tester) async {
      final legacy = Tag.legacy('Trip');
      final created = Tag.create('Trip');
      final keep = Tag.create('Keep');
      final diary = Diary.empty(type: .tiptap).copyWith(
        id: 'd-read',
        content: TiptapContent.wrapPlainText('Hello world'),
        contentText: 'Hello world',
        tagIds: [legacy.id, created.id, keep.id],
      );
      final repo = _TrackingRepository(diary);
      addTearDown(repo.events.close);
      final registry = OpenDiaryRegistry();
      addTearDown(registry.dispose);

      await tester.pumpWidget(
        muiTestApp(
          DiaryPage(diaryId: diary.id),
          wrapScaffold: false,
          overrides: _pageOverrides(
            repo: repo,
            registry: registry,
            tagsOverride: tagsByIdProvider.overrideWithValue(
              AsyncData({
                legacy.id: legacy,
                created.id: created,
                keep.id: keep,
              }),
            ),
          ),
        ),
      );

      await tester.pump();
      final body1 = tester.widget<EditorBody>(find.byType(EditorBody));
      final meta = jsonDecode(body1.metaJson!) as Map<String, dynamic>;
      expect(meta['tags'], ['Trip', 'Keep']);
      expect(body1.statusBar, isNull);
      expect(repo.forwardCalls, 1);
      expect(repo.backlinkCalls, 1);

      await tester.pump();
      expect(
        identical(body1, tester.widget<EditorBody>(find.byType(EditorBody))),
        isTrue,
      );

      repo.events.add(DiaryUpdated(Diary.empty(type: .tiptap)));
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump();
      expect(repo.forwardCalls, 2);
      expect(repo.backlinkCalls, 2);
      expect(
        identical(body1, tester.widget<EditorBody>(find.byType(EditorBody))),
        isTrue,
      );

      await tester.tap(find.byIcon(LucideIcons.squarePen));
      await tester.pump();
      expect(
        find.text(
          l10n.diary.wordCount(
            count: TiptapContent.countCharacters(diary.contentText),
          ),
        ),
        findsOneWidget,
      );

      final editBody = tester.widget<EditorBody>(find.byType(EditorBody));
      editBody.onRemoveTag!(0);
      await tester.pump();
      final body3 = tester.widget<EditorBody>(find.byType(EditorBody));
      final metaAfter = jsonDecode(body3.metaJson!) as Map<String, dynamic>;
      expect(metaAfter['tags'], ['Keep']);

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets(
    'diaryRoutes disables transition snapshotting only on DiaryPage routes',
    (tester) async {
      final diary = Diary.empty(type: .tiptap).copyWith(id: 'd-snap');
      final repo = _TrackingRepository(diary);
      addTearDown(repo.events.close);
      final registry = OpenDiaryRegistry();
      addTearDown(registry.dispose);
      final routes = diaryRoutes().whereType<GoRoute>().toList();
      expect(
        routes.where((r) => r.pageBuilder != null).map((r) => r.path).toSet(),
        {NewDiaryRoute.path, DiaryRoute.path},
      );

      final router = GoRouter(
        initialLocation: CategoryManagerRoute.path,
        routes: routes,
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        muiTestApp(
          Router.withConfig(config: router),
          wrapScaffold: false,
          overrides: _pageOverrides(
            repo: repo,
            registry: registry,
            tagsOverride: tagsByIdProvider.overrideWithValue(
              const AsyncData({}),
            ),
          ),
        ),
      );
      await tester.pump();

      final siblingRoute =
          ModalRoute.of(tester.element(find.byType(Scaffold)))! as PageRoute;
      expect(siblingRoute.allowSnapshotting, isTrue);

      unawaited(
        DiaryRoute(diaryId: diary.id)
            .push<void>(tester.element(find.byType(Scaffold))),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final detailRoute =
          ModalRoute.of(tester.element(find.byType(DiaryPage)))! as PageRoute;
      expect(detailRoute.allowSnapshotting, isFalse);

      router.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      unawaited(
        const NewDiaryRoute().push<void>(tester.element(find.byType(Scaffold))),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final newRoute =
          ModalRoute.of(tester.element(find.byType(DiaryPage)))! as PageRoute;
      expect(newRoute.allowSnapshotting, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
