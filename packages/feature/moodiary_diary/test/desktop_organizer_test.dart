import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/testing.dart';

void main() {
  late MoodiaryDatabase db;
  late DiaryRepository diaries;
  late TagRepository tags;
  late PlaceRepository places;
  late CategoryRepository categories;
  late OrganizerHost host;
  late String action;
  setUpAll(setupPluralResolvers);
  setUp(() async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    SecureKVStore.installForTesting(MemorySecureKVStorage());
    addTearDown(SecureKVStore.resetForTesting);
    db = MoodiaryDatabase.forTesting(
      NativeDatabase.memory(
        setup: (raw) => raw.execute('PRAGMA foreign_keys = ON'),
      ),
    );
    addTearDown(db.close);
    diaries = DiaryRepository(db);
    tags = TagRepository(db);
    places = PlaceRepository(db, diaries);
    categories = CategoryRepository(db);
    addTearDown(diaries.dispose);
    addTearDown(tags.dispose);
    addTearDown(places.dispose);
    addTearDown(categories.dispose);
    action = '';
    host = (
      showDiaries: () => action = 'view',
      writeDiary: () => action = 'write',
      diaryRow: (diary) => Text(diary.id),
    );
  });

  Future<ProviderContainer> open(
    WidgetTester tester,
    Widget page, {
    Future<({Map<String, int> byCategory, int total})> Function()? counts,
    bool settle = true,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1200, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          diaryRepositoryProvider.overrideWithValue(diaries),
          if (counts != null)
            categoryDiaryCountsProvider.overrideWith((_) => counts()),
          tagRepositoryProvider.overrideWithValue(tags),
          categoryRepositoryProvider.overrideWithValue(categories),
          placeRepositoryProvider.overrideWithValue(places),
        ],
        child: TranslationProvider(
          child: MuiTestApp(
            density: const MuiDensity.pointer(),
            locale: const Locale('zh'),
            navigatorKey: key,
            builder: (_, child) => MToastHost(navigatorKey: key, child: child!),
            home: MScaffold(body: page),
          ),
        ),
      ),
    );
    if (settle) await tester.pumpAndSettle();
    return ProviderScope.containerOf(
      tester.element(find.byType(MuiTestApp)),
      listen: false,
    );
  }

  for (final tag in [true, false]) {
    testWidgets('empty ${tag ? "tags" : "places"} offer one creation action', (
      tester,
    ) async {
      await open(
        tester,
        tag ? DesktopTagPage(host: host) : DesktopPlacePage(host: host),
      );
      final empty = find.text(
        tag ? l10n.diary.tagEmpty : l10n.diary.placeEmpty,
      );
      final label = tag ? l10n.diary.tagNew : l10n.diary.placeNew;
      final button = find.widgetWithText(MButton, label);
      expect(empty, findsOneWidget);
      expect(tester.getCenter(empty).dx, greaterThan(380));
      expect(tester.widget<MButton>(button).variant, MButtonVariant.filled);
      expect(tester.getCenter(button).dx, tester.getCenter(empty).dx);
      await tester.binding.setSurfaceSize(const Size(480, 820));
      await tester.pumpAndSettle();
      expect(empty, findsOneWidget);
      expect(button, findsOneWidget);
      await tester.binding.setSurfaceSize(const Size(1200, 820));
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(
        find.text(tag ? label : l10n.diary.placeCreateTitle),
        tag ? findsNWidgets(2) : findsOneWidget,
      );
    });
  }

  testWidgets('category selection filters entries and uncategorized drafts', (
    tester,
  ) async {
    final c = Category.create(
      categoryName: 'Travel',
      color: null,
      parentId: null,
    );
    await categories.insertACategory(c);
    await diaries.insertADiary(
      Diary.empty(type: .tiptap).copyWith(id: 'trip', categoryId: c.id),
      index: .skip,
    );
    final container = await open(tester, DesktopCategoryPage(host: host));
    expect(find.text('trip'), findsOneWidget);
    await tester.tap(find.text(l10n.desktop.showInDiaries));
    expect(action, 'view');
    expect(container.read(homeDiaryFilterProvider), DiaryFilter.category(c.id));
    await tester.tap(find.text(l10n.desktop.uncategorized));
    await tester.pumpAndSettle();
    expect(find.text('trip'), findsNothing);
    await tester.tap(find.text(l10n.desktop.writeDiary));
    expect(action, 'write');
    expect(
      container.read(homeDiaryFilterProvider),
      const DiaryFilter.uncategorized(),
    );
  });

  testWidgets('category keyboard reorder, rename cancellation and palette', (
    tester,
  ) async {
    for (final name in ['First', 'Second']) {
      await categories.insertACategory(
        Category(
          id: name,
          categoryName: name,
          lastModified: DateTime.utc(2026),
        ),
      );
    }
    await open(tester, DesktopCategoryPage(host: host));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('First').first));
    await tester.pumpAndSettle();
    expect(find.byType(MReorderHandle), findsOneWidget);
    await tester.tap(find.text('First').first, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(MoodiaryKVs.categoryOrder.get(), ['Second', 'First']);
    await tester.tap(find.text('Second'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.f2);
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsNWidgets(2));
    await tester.enterText(find.byType(EditableText).last, 'Changed');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsOneWidget);
    expect((await categories.getAllCategories()).last.categoryName, 'Second');
    await tester.tap(find.text(l10n.diary.edit));
    await tester.pumpAndSettle();
    expect(find.byType(MSwatchGrid), findsOneWidget);
    expect(
      tester.getSize(
        find
            .descendant(
              of: find.byType(MSwatchGrid),
              matching: find.byType(MInkWell),
            )
            .first,
      ),
      const Size.square(44),
    );
  });

  const desktop = TargetPlatformVariant({
    TargetPlatform.macOS,
    TargetPlatform.windows,
  });

  testWidgets('detail rename reveals and focuses a disposed tag row', (
    tester,
  ) async {
    await tags.ensureTags([
      for (var i = 0; i < 120; i++) 'Tag${i.toString().padLeft(3, '0')}',
    ]);
    await open(tester, DesktopTagPage(host: host));
    await tester.tap(find.text('Tag002'));
    await tester.pumpAndSettle();
    expect(find.text('Tag002'), findsNWidgets(2));
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: tester.getCenter(find.text('Tag002').first),
        scrollDelta: const Offset(0, 2200),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tag002'), findsOneWidget);
    await tester.tap(find.text(l10n.diary.rename));
    await tester.pumpAndSettle();
    final field = find.byWidgetPredicate(
      (w) => w is EditableText && w.controller.text == 'Tag002',
    );
    expect(
      tester.widget<EditableText>(field.hitTestable()).focusNode.hasFocus,
      isTrue,
    );
    await tester.enterText(field, 'Changed');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    final names = (await tags.getTagUsage()).map((t) => t.name);
    expect(names, contains('Changed'));
    expect(names, isNot(contains('Tag002')));
  }, variant: desktop);

  testWidgets('unused tags and inline rename confirm a name collision', (
    tester,
  ) async {
    final ids = await tags.ensureTags(['Coast', 'Sea']);
    await diaries.insertADiary(
      Diary.empty(type: .tiptap).copyWith(id: 'trip', tagIds: [ids.first]),
      index: .skip,
    );
    final container = await open(tester, DesktopTagPage(host: host));
    await tester.tap(find.textContaining(l10n.desktop.unusedTags));
    await tester.pumpAndSettle();
    expect(find.text('Coast'), findsNothing);
    await tester.tap(find.textContaining(l10n.diary.categoryAll).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.diary.rename));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).last, 'Sea');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text(l10n.diary.tagMergeTitle), findsOneWidget);
    await tester.tap(find.text(l10n.diary.placeMerge));
    await tester.pumpAndSettle();
    expect((await tags.getTagUsage()).single.name, 'Sea');
    await tester.tap(find.text(l10n.desktop.showInDiaries));
    expect(
      container.read(homeDiaryFilterProvider),
      const DiaryFilter.tag('Sea'),
    );
  });

  testWidgets(
    'place editor validates manual coordinates without a tile source',
    (tester) async {
      await places.insertAPlace(
        Place(
          id: 'a',
          name: 'Home',
          latitude: 36,
          longitude: 120,
          lastModified: DateTime.utc(2026),
        ),
      );
      await open(tester, DesktopPlacePage(host: host));
      await tester.tap(find.text(l10n.desktop.editPlace));
      await tester.pumpAndSettle();
      expect(find.byIcon(LucideIcons.locateFixed), findsNothing);
      await tester.tap(find.text(l10n.desktop.enterCoordinates));
      await tester.pumpAndSettle();
      final input = find.byType(EditableText).last;
      await tester.enterText(input, '999,20');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text(l10n.desktop.invalidCoordinates), findsOneWidget);
      await tester.enterText(input, '35.88, 121.05');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.common.save));
      await tester.pumpAndSettle();
      final saved = await places.getPlaceById('a');
      expect(saved!.latitude, 35.88);
      expect(saved.longitude, 121.05);
    },
    variant: desktop,
  );

  testWidgets(
    'desktop map editor supports positioning without native relocation',
    (tester) async {
      MoodiaryKVs.mapTileSource.set('osm');
      await places.insertAPlace(
        Place(
          id: 'a',
          name: 'Home',
          latitude: 36,
          longitude: 120,
          lastModified: DateTime.utc(2026),
        ),
      );
      await open(tester, DesktopPlacePage(host: host));
      await tester.tap(find.text(l10n.desktop.editPlace));
      await tester.pumpAndSettle();
      expect(find.byIcon(LucideIcons.locateFixed), findsNothing);
      expect(find.text(l10n.desktop.enterCoordinates), findsOneWidget);
      await tester.drag(find.byType(FlutterMap).last, const Offset(66, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.common.save));
      await tester.pumpAndSettle();
      expect((await places.getPlaceById('a'))!.longitude, isNot(120));
      await tester.pumpWidget(const SizedBox());
    },
    variant: desktop,
  );

  testWidgets(
    'place references block deletion and merge requires two candidates',
    (tester) async {
      for (final id in ['a', 'b']) {
        await places.insertAPlace(
          Place(
            id: id,
            name: 'Place $id',
            latitude: 36,
            longitude: 120,
            lastModified: DateTime.utc(2026),
          ),
        );
      }
      await diaries.insertADiary(
        Diary.empty(type: .tiptap).copyWith(id: 'trip', placeId: 'a'),
        index: .skip,
      );
      final container = await open(tester, DesktopPlacePage(host: host));
      expect(find.text('trip'), findsOneWidget);
      final delete = find.widgetWithIcon(MIconButton, LucideIcons.trash2);
      expect(tester.widget<MIconButton>(delete).onPressed, isNull);
      final show = find.widgetWithText(MButton, l10n.desktop.showInDiaries);
      final edit = find.widgetWithText(MButton, l10n.desktop.editPlace);
      final headerMerge = find.widgetWithText(
        MButton,
        '${l10n.diary.placeMerge}…',
      );
      expect(tester.widget<MButton>(show).variant, MButtonVariant.plain);
      expect(tester.widget<MButton>(edit).variant, MButtonVariant.tonal);
      expect(tester.widget<MButton>(headerMerge).variant, MButtonVariant.tonal);
      final xs = [
        show,
        edit,
        headerMerge,
        delete,
      ].map((button) => tester.getCenter(button).dx).toList();
      expect(xs, orderedEquals([...xs]..sort()));
      await tester.tap(show);
      expect(
        container.read(homeDiaryFilterProvider),
        const DiaryFilter.place('a'),
      );
      await tester.tap(find.text('Place b'));
      await tester.pumpAndSettle();
      expect(tester.widget<MIconButton>(delete).onPressed, isNotNull);
      await tester.tap(find.text(l10n.diary.placeMerge));
      await tester.pumpAndSettle();
      final merge = find.widgetWithText(MButton, l10n.diary.placeMerge);
      expect(tester.widget<MButton>(merge).onPressed, isNull);
      await tester.tap(find.text('Place a'));
      await tester.pumpAndSettle();
      await tester.tap(merge);
      await tester.pumpAndSettle();
      expect(find.text(l10n.diary.placeMergeKeepLabel), findsOneWidget);
      await tester.tap(find.text(l10n.diary.placeMerge).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text(l10n.diary.placeMergeConfirmTitle), findsOneWidget);
      await tester.tap(find.text(l10n.diary.placeMerge).last);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(await places.getAllPlaces(), hasLength(1));
      await tester.tap(find.text(l10n.diary.placeUndo));
      await tester.pumpAndSettle();
      expect(await places.getAllPlaces(), hasLength(2));
    },
  );

  testWidgets(
    'category deletion waits for counts and retries a failed recount',
    (tester) async {
      final c = Category.create(
        categoryName: 'Busy',
        color: null,
        parentId: null,
      );
      await categories.insertACategory(c);
      final gate = Completer<({Map<String, int> byCategory, int total})>();
      var attempts = 0;
      await open(
        tester,
        DesktopCategoryPage(host: host),
        counts: () async {
          attempts++;
          if (attempts == 1) return gate.future;
          if (attempts == 2) throw StateError('count failed');
          return diaries.diaryCountByCategory();
        },
        settle: false,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(l10n.common.delete), findsNothing);
      gate.complete((byCategory: <String, int>{}, total: 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.common.delete));
      await tester.pumpAndSettle();
      expect(find.text(l10n.diary.categoryDeleteTitle), findsNothing);
      expect(find.text(l10n.common.loadFailed), findsOneWidget);
      await tester.tap(find.text(l10n.common.retry));
      await tester.pumpAndSettle();
      await diaries.insertADiary(
        Diary.empty(type: .tiptap).copyWith(id: 'late', categoryId: c.id),
        index: .skip,
      );
      await tester.tap(find.text(l10n.common.delete));
      await tester.pumpAndSettle();
      expect(
        find.text(l10n.diary.categoryDeleteMessage(name: 'Busy', count: 1)),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'F2 keeps the scrolled category visible and commits its name',
    (tester) async {
      for (var i = 0; i < 100; i++) {
        final id = i.toString().padLeft(3, '0');
        await categories.insertACategory(
          Category(
            id: id,
            categoryName: 'Folder $id',
            lastModified: DateTime.utc(2026),
          ),
        );
      }
      await open(tester, DesktopCategoryPage(host: host));
      final target = find.text('Folder 081');
      await tester.scrollUntilVisible(
        target,
        420,
        scrollable: find
            .descendant(
              of: find.byType(MReorderableList),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(target, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await tester.pumpAndSettle();
      final field = find.byWidgetPredicate(
        (w) => w is EditableText && w.controller.text == 'Folder 081',
      );
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
      await tester.enterText(field, 'Renamed');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect((await categories.getAllCategories())[81].categoryName, 'Renamed');
      expect(find.text('Renamed').hitTestable(), findsNWidgets(2));
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.windows,
    }),
  );

  testWidgets(
    'restoring a map source shows the place selected under the cover',
    (tester) async {
      for (final (id, lat, lon) in [('a', 36.0, 120.0), ('b', 48.0, 2.0)]) {
        await places.insertAPlace(
          Place(
            id: id,
            name: 'Place $id',
            latitude: lat,
            longitude: lon,
            lastModified: DateTime.utc(2026),
          ),
        );
      }
      MoodiaryKVs.mapTileSource.set('osm');
      await open(tester, DesktopPlacePage(host: host));
      MapCamera camera() => tester
          .widget<FlutterMap>(find.byType(FlutterMap))
          .mapController!
          .camera;
      expect(camera().center.latitude, 36);
      MoodiaryKVs.mapTileSource.set('tianditu');
      await tester.pumpAndSettle();
      expect(find.byType(FlutterMap), findsNothing);
      await tester.tap(find.text('Place b'));
      await tester.pumpAndSettle();
      MoodiaryKVs.mapTileSource.set('osm');
      await tester.pumpAndSettle();
      expect(camera().center.latitude, 48);
      expect(camera().center.longitude, 2);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
