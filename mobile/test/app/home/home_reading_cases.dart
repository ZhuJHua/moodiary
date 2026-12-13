part of 'diary_home_page_test.dart';

class _WindowDiaries extends _Diaries {
  final rows = List.generate(
    1000,
    (index) => Diary.empty(type: .tiptap).copyWith(
      id: 'row-$index',
      content: TiptapContent.wrapPlainText('Entry $index'),
      contentText: 'Entry $index',
      time: DateTime.utc(2026, 12, 1 - index, 12),
    ),
  );
  final spots = <String>[];
  Completer<void>? earlierGate;
  Completer<void>? spotGate;
  bool failNextSpot = false;
  int earlierReads = 0;
  int laterReads = 0;
  int firstPageReads = 0;

  List<DiarySummary> _slice(int start, int end) => rows
      .sublist(start.clamp(0, rows.length), end.clamp(0, rows.length))
      .map(diarySummaryFromDiary)
      .toList();

  @override
  Future<List<DiarySummary>> getDiarySummariesByCategory({
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
    int? offset,
    int? limit,
    DiarySort sort = .timeDesc,
  }) async {
    firstPageReads++;
    return _slice(offset!, offset + limit!);
  }

  @override
  Future<DiaryWindowPage> getDiarySummaryWindowAround({
    required String diaryId,
    DateTime? fallbackStamp,
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
    DiarySort sort = .timeDesc,
    int beforeLimit = 15,
    int afterLimit = 30,
  }) async {
    spots.add(diaryId);
    if (spotGate case final gate?) await gate.future;
    if (failNextSpot) {
      failNextSpot = false;
      throw StateError('spot failed');
    }
    final index = rows.indexWhere((row) => row.id == diaryId);
    final start = index - beforeLimit;
    final end = index + afterLimit + 1;
    return DiaryWindowPage(
      items: _slice(start, end),
      hasMoreBefore: start > 0,
      hasMoreAfter: end < rows.length,
      resolvedAnchorId: diaryId,
    );
  }

  @override
  Future<({List<DiarySummary> items, bool hasMore})> getDiarySummariesBefore({
    required DiarySummary boundary,
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
    DiarySort sort = .timeDesc,
    int limit = 30,
  }) async {
    earlierReads++;
    if (earlierGate case final gate?) await gate.future;
    final end = rows.indexWhere((row) => row.id == boundary.id);
    return (items: _slice(end - limit, end), hasMore: end > limit);
  }

  @override
  Future<({List<DiarySummary> items, bool hasMore})> getDiarySummariesAfter({
    required DiarySummary boundary,
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
    DiarySort sort = .timeDesc,
    int limit = 30,
  }) async {
    laterReads++;
    final start = 1 + rows.indexWhere((row) => row.id == boundary.id);
    return (
      items: _slice(start, start + limit),
      hasMore: start + limit < rows.length,
    );
  }
}

void _readingPositionTests() {
  late _WindowDiaries diaries;
  late ValueNotifier<int> signal;
  late MemoryKVStorage store;
  late String original;
  late HomeReadingAnchor anchor;
  final scroll = find.byType(CustomScrollView);
  Finder tile(String id) => find.byKey(ValueKey(id));
  ScrollPosition position(WidgetTester tester) =>
      tester.state<ScrollableState>(find.byType(Scrollable).first).position;
  ProviderContainer container(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(find.byType(DiaryHomePage)),
    listen: false,
  );
  HomeReadingState reading(WidgetTester tester) =>
      container(tester).read(homeReadingStateControllerProvider);
  HomeDiaryListState page(WidgetTester tester) =>
      container(tester).read(homeDiaryControllerProvider()).requireValue;
  double dy(WidgetTester tester, String id) =>
      tester.getTopLeft(tile(id)).dy - tester.getTopLeft(scroll).dy;
  Finder pill() => find.byTooltip(l10n.diary.dismissResumePosition);
  Finder monthHeader([Finder? matching]) {
    final headers = find.byWidgetPredicate(
      (widget) => widget is Semantics && (widget.properties.header ?? false),
    );
    return matching == null
        ? headers
        : find.ancestor(of: matching, matching: headers);
  }

  Future<void> open(
    WidgetTester tester,
    int index,
    ViewModeType mode, {
    bool disableAnimations = false,
  }) async {
    await tester.binding.setSurfaceSize(const Size(400, 530));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    store = MemoryKVStorage();
    KVStore.installForTesting(store);
    addTearDown(KVStore.resetForTesting);
    setupPluralResolvers();
    diaries = _WindowDiaries();
    addTearDown(diaries.events.close);
    signal = ValueNotifier(0);
    addTearDown(signal.dispose);
    anchor = HomeReadingAnchor(
      sort: .timeDesc,
      viewMode: mode.number,
      diaryId: diaries.rows[index].id,
      stampMicros: dbTime(diaries.rows[index].time),
      leadingOffset: -9,
    );
    original = PersistedHomeReadingState(anchor: anchor).encode();
    MoodiaryKVs.homeReadingState.set(original);
    MoodiaryKVs.homeViewMode.set(mode.number);
    await _pumpHome(
      tester,
      diaries: diaries,
      sync: _Sync(),
      backend: _Backend(),
      ready: () async => true,
      home: (context) {
        final page = DiaryHomePage(returnToTopSignal: signal);
        return disableAnimations
            ? MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: page,
              )
            : page;
      },
    );
    await tester.pumpAndSettle();
    expect(position(tester).pixels, 0);
    expect(diaries.spots, isEmpty);
    expect(MoodiaryKVs.homeReadingState.get(), original);
  }

  Future<void> resume(WidgetTester tester) async {
    final date = TimeFormat.anchorDate(dbToTime(anchor.stampMicros));
    await tester.tap(find.text(l10n.diary.resumeReadingPosition(date: date)));
    await tester.pumpAndSettle();
  }

  for (final mode in ViewModeType.values) {
    testWidgets(
      '${mode.name} spot resume anchors both paging directions and live changes',
      (tester) async {
        await open(tester, 918, mode);
        await resume(tester);
        expect(diaries.spots, [anchor.diaryId]);
        expect(pill(), findsNothing);
        final edge = mode == .feed
            ? 0.0
            : tester.getSize(monthHeader().first).height;
        expect(dy(tester, anchor.diaryId), closeTo(edge - 9, .1));
        expect(
          tester.widget<MRefresh>(find.byType(MRefresh)).onRefresh,
          isNull,
        );
        final gate = diaries.earlierGate = Completer<void>();
        final metrics = position(tester);
        metrics.jumpTo(
          metrics.minScrollExtent + metrics.viewportDimension * .65,
        );
        await tester.pump();
        final gesture = await tester.startGesture(tester.getCenter(scroll));
        await gesture.moveBy(const Offset(0, 65));
        await gesture.moveBy(const Offset(0, 20));
        await tester.pump();
        expect(diaries.earlierReads, 1);
        final id = page(tester).items
            .map((item) => item.id)
            .firstWhere(
              (id) =>
                  tile(id).evaluate().isNotEmpty &&
                  dy(tester, id) >= edge &&
                  dy(tester, id) < metrics.viewportDimension,
            );
        final before = dy(tester, id);
        gate.complete();
        await tester.pump();
        await tester.pump();
        expect(dy(tester, id), closeTo(before, .01));
        await gesture.up();
        await tester.pumpAndSettle();
        final liveId = page(tester).items
            .map((item) => item.id)
            .firstWhere(
              (id) =>
                  tile(id).evaluate().isNotEmpty &&
                  dy(tester, id) + tester.getSize(tile(id)).height > edge &&
                  dy(tester, id) < metrics.viewportDimension,
            );
        final liveTop = dy(tester, liveId);
        final index = diaries.rows.indexWhere((row) => row.id == liveId);
        expect(diaries.rows[index].time.month, 6);
        if (mode == .timeline) {
          final header = monthHeader(
            find.text(
              TimeFormat.monthTitle(diaries.rows[index].time.toLocal()),
            ),
          );
          expect(header, findsOneWidget);
          expect(
            tester.getTopLeft(header).dy - tester.getTopLeft(scroll).dy,
            closeTo(0, .1),
          );
        }
        final spotsBeforeEdit = diaries.spots.length;
        diaries.rows[index] = diaries.rows[index].copyWith(mood: .bad);
        diaries.events.add(
          DiaryEvent.updated(diaries.rows[index], fromSync: true),
        );
        await tester.pumpAndSettle();
        expect(diaries.spots.length, spotsBeforeEdit);
        expect(
          page(tester).items.firstWhere((item) => item.id == liveId).mood,
          DiaryMood.bad,
        );
        expect(dy(tester, liveId), closeTo(liveTop, .1));
        final last = page(tester).items.last.id;
        metrics.jumpTo(metrics.maxScrollExtent - 2);
        await tester.pumpAndSettle();
        expect(diaries.laterReads, greaterThan(0));
        expect(page(tester).items.last.id, isNot(last));
        signal.value++;
        await tester.pumpAndSettle();
        expect(page(tester).items.first.id, 'row-0');
        expect(position(tester).pixels, 0);
        expect(reading(tester).anchor, isNull);
        expect(
          tester.widget<MRefresh>(find.byType(MRefresh)).onRefresh,
          isNotNull,
        );
      },
    );
  }

  testWidgets(
    'loaded resume and view changes preserve the visible diary without a spot read',
    (tester) async {
      await open(tester, 20, .feed);
      MoodiaryKVs.homeViewMode.set(ViewModeType.timeline.number);
      await tester.pumpAndSettle();
      expect(MoodiaryKVs.homeReadingState.get(), original);
      await resume(tester);
      expect(diaries.spots, isEmpty);
      expect(diaries.firstPageReads, 1);
      diaries.rows.removeWhere((row) => row.id == anchor.diaryId);
      diaries.events.add(DiaryEvent.deleted(anchor.diaryId));
      await tester.pumpAndSettle();
      expect(tile('row-21'), findsOneWidget);
      expect(tile('row-0'), findsNothing);
      await tester.drag(scroll, const Offset(0, -235));
      await tester.pumpAndSettle();
      final saved = reading(tester).anchor!;
      expect(saved.viewMode, ViewModeType.timeline.number);
      MoodiaryKVs.homeViewMode.set(ViewModeType.feed.number);
      await tester.pumpAndSettle();
      expect(dy(tester, saved.diaryId), closeTo(0, .1));
      expect(reading(tester).anchor, same(saved));
      expect(diaries.spots, isEmpty);
      signal.value++;
      await tester.pumpAndSettle();
      expect(position(tester).pixels, 0);
      expect(reading(tester).anchor, isNull);
    },
  );

  testWidgets('dismissing the cold prompt clears the persisted anchor', (
    tester,
  ) async {
    await open(tester, 950, .feed);
    await tester.tap(pill());
    await tester.pumpAndSettle();
    expect(pill(), findsNothing);
    expect(
      PersistedHomeReadingState.decode(MoodiaryKVs.homeReadingState.get())
          .anchor,
      isNull,
    );
    expect(diaries.firstPageReads, 1);
  });

  testWidgets(
    'a genuine scroll replaces the prompt and scrolling back clears the anchor',
    (tester) async {
      await open(tester, 950, .feed);
      await tester.drag(scroll, const Offset(0, -40));
      await tester.pumpAndSettle();
      await tester.drag(scroll, const Offset(0, 60));
      await tester.pumpAndSettle();
      expect(pill(), findsOneWidget);
      expect(reading(tester).pendingResumeAnchor, anchor);
      await tester.drag(scroll, const Offset(0, -580));
      await tester.pumpAndSettle();
      expect(pill(), findsNothing);
      expect(reading(tester).anchor!.diaryId, isNot(anchor.diaryId));
      await tester.drag(scroll, Offset(0, position(tester).extentBefore + 35));
      await tester.pumpAndSettle();
      expect(reading(tester).anchor, isNull);
    },
  );

  testWidgets('dismissing the pill cancels an in-flight spot resume jump', (
    tester,
  ) async {
    await open(tester, 950, .feed);
    final gate = Completer<void>();
    diaries.spotGate = gate;
    await tester.tap(find.byIcon(LucideIcons.history));
    await tester.pump();
    await tester.tap(pill());
    await tester.pump();
    gate.complete();
    await tester.pumpAndSettle();
    expect(pill(), findsNothing);
    expect(page(tester).items.first.id, 'row-0');
    expect(reading(tester).anchor, isNull);
  });

  testWidgets('a completely visible target has no prompt', (tester) async {
    await open(tester, 1, .feed);
    expect(tile(anchor.diaryId), findsOneWidget);
    expect(pill(), findsNothing);
  });

  testWidgets('backgrounding flushes only a genuine scroll sample', (
    tester,
  ) async {
    await open(tester, 950, .feed);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(MoodiaryKVs.homeReadingState.get(), original);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final gesture = await tester.startGesture(tester.getCenter(scroll));
    await gesture.moveBy(const Offset(0, -40));
    await gesture.moveBy(const Offset(0, -520));
    await tester.pump();
    final previous = reading(tester).anchor!;
    expect(previous.diaryId, isNot(anchor.diaryId));
    await gesture.moveBy(const Offset(0, -270));
    await tester.pump();
    expect(reading(tester).anchor, previous);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(reading(tester).anchor!.diaryId, isNot(previous.diaryId));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('touching the list cancels an outstanding spot jump', (
    tester,
  ) async {
    await open(tester, 950, .feed);
    final gate = diaries.spotGate = Completer<void>();
    await resume(tester);
    final gesture = await tester.startGesture(tester.getCenter(scroll));
    gate.complete();
    await tester.pump();
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(diaries.spots, ['row-950']);
    expect(page(tester).items.first.id, 'row-0');
    expect(position(tester).pixels, 0);
  });

  testWidgets('a failed resume read keeps the list and retry pill', (
    tester,
  ) async {
    await open(tester, 950, .feed);
    diaries.failNextSpot = true;
    await resume(tester);
    expect(page(tester).items.first.id, 'row-0');
    expect(pill(), findsOneWidget);
    await resume(tester);
    expect(pill(), findsNothing);
    expect(tile('row-950'), findsOneWidget);
  });

  for (final mode in ViewModeType.values) {
    testWidgets(
      '${mode.name} reduced-motion resume with negative leadingOffset consumes prompt',
      (tester) async {
        await open(tester, 918, mode, disableAnimations: true);
        expect(pill(), findsOneWidget);
        await resume(tester);
        expect(diaries.spots, [anchor.diaryId]);
        expect(reading(tester).pendingResumeAnchor, isNull);
        expect(pill(), findsNothing);
        final edge = mode == .feed
            ? 0.0
            : tester.getSize(monthHeader().first).height;
        expect(dy(tester, anchor.diaryId), closeTo(edge - 9, .1));
      },
    );
  }
}

void _catalogTests() {
  const savedAnchor = HomeReadingAnchor(
    sort: .timeDesc,
    viewMode: 4,
    diaryId: 'row-950',
    stampMicros: 0,
    leadingOffset: -12,
  );
  for (final tagFilter in [false, true]) {
    final kind = tagFilter ? 'tag' : 'category';
    final filter = tagFilter
        ? const DiaryFilter.tag('Travel')
        : const DiaryFilter.category('work');
    Future<ProviderContainer> open(
      WidgetTester tester, {
      required _Tags tags,
      required AsyncValue<List<Category>> Function(Ref) categories,
      required bool Function(Ref) busy,
      bool active = true,
    }) async {
      setupPluralResolvers();
      final dialogConfig = SmartDialog.config.custom;
      SmartDialog.config.custom = SmartConfigCustom(
        debounceTime: Duration.zero,
      );
      addTearDown(() => SmartDialog.config.custom = dialogConfig);
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      MoodiaryKVs.homeReadingState.set(
        PersistedHomeReadingState(
          filter: filter,
          tagIds: const ['tag'],
          anchor: savedAnchor,
        ).encode(),
      );
      final diaries = _Diaries();
      addTearDown(diaries.events.close);
      await _pumpHome(
        tester,
        diaries: diaries,
        sync: _Sync(),
        backend: _Backend(),
        ready: () async => false,
        tags: tags,
        categories: categories,
        busy: busy,
        builder: FlutterSmartDialog.init(),
        home: (_) => DiaryHomePage(isActiveTab: () => active),
      );
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(
        tester.element(find.byType(DiaryHomePage)),
        listen: false,
      );
    }

    testWidgets(
      'cold missing $kind silently resets after sync releases the catalog',
      (tester) async {
        var busy = true;
        final container = await open(
          tester,
          tags: _Tags(),
          categories: (_) => const AsyncData([]),
          busy: (_) => busy,
        );
        expect(
          container.read(homeReadingStateControllerProvider).filter,
          filter,
        );
        expect(
          container.read(homeReadingStateControllerProvider).filterValidated,
          isFalse,
        );
        expect(find.byTooltip(l10n.diary.dismissResumePosition), findsNothing);
        busy = false;
        container.invalidate(syncOperationBusyProvider);
        await tester.pumpAndSettle();
        expect(container.read(homeDiaryFilterProvider).isAll, isTrue);
        expect(
          container.read(homeReadingStateControllerProvider).anchor,
          isNull,
        );
        expect(
          find.text(
            tagFilter ? l10n.app.tagFilterReset : l10n.app.categoryDeletedReset,
          ),
          findsNothing,
        );
      },
    );

    for (final surface in ['home', 'other tab', 'other route']) {
      testWidgets(
        'runtime $kind deletion on $surface reconciles only after sync',
        (tester) async {
          final category = Category.create(categoryName: 'Work')
              .copyWith(id: 'work');
          List<Category> categories = [category];
          final tags = _Tags()
            ..rows = [Tag.create('Travel').copyWith(id: 'tag')];
          var busy = false;
          final container = await open(
            tester,
            tags: tags,
            categories: (_) => AsyncData(categories),
            busy: (_) => busy,
            active: surface != 'other tab',
          );
          expect(
            container.read(homeReadingStateControllerProvider).filterValidated,
            isTrue,
          );
          if (surface == 'other route') {
            unawaited(
              Navigator.of(
                tester.element(find.byType(DiaryHomePage)),
              ).push<void>(MaterialPageRoute(builder: (_) => const Scaffold())),
            );
            await tester.pumpAndSettle();
          }
          busy = true;
          container.invalidate(syncOperationBusyProvider);
          await tester.pumpAndSettle();
          categories = [];
          tags.rows = [];
          if (tagFilter) {
            container.invalidate(tagsByIdProvider);
          } else {
            container.invalidate(orderedCategoriesProvider);
          }
          await tester.pumpAndSettle();
          expect(container.read(homeDiaryFilterProvider), filter);
          busy = false;
          container.invalidate(syncOperationBusyProvider);
          await tester.pumpAndSettle();
          expect(container.read(homeDiaryFilterProvider).isAll, isTrue);
          expect(
            find.text(
              tagFilter
                  ? l10n.app.tagFilterReset
                  : l10n.app.categoryDeletedReset,
            ),
            surface == 'home' ? findsOneWidget : findsNothing,
          );
          await tester.pump(const Duration(seconds: 3));
          await tester.pumpAndSettle();
        },
      );
    }
  }

  testWidgets(
    'Home follows duplicate tag identities across an offline rename and merge',
    (tester) async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      final diaries = _WindowDiaries();
      addTearDown(diaries.events.close);
      final first = Tag.create('Trip');
      final second = Tag.create('Trip');
      final target = Tag.create('Travel');
      final tags = _Tags()..rows = [first, second, target];
      Future<ProviderContainer> launch() async {
        await _pumpHome(
          tester,
          diaries: diaries,
          tags: tags,
          sync: _Sync(),
          backend: _Backend(),
          ready: () async => false,
        );
        await tester.pumpAndSettle();
        return ProviderScope.containerOf(
          tester.element(find.byType(DiaryHomePage)),
          listen: false,
        );
      }

      final initial = await launch();
      initial.read(homeReadingStateControllerProvider.notifier)
        ..selectFilter(const .tag('Trip'), tagIds: [first.id, second.id])
        ..recordReadingAnchor(savedAnchor);
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      tags.rows = [
        first.copyWith(deleted: true),
        second.copyWith(name: 'Travel'),
        target,
      ];
      final restarted = await launch();
      final restored = restarted.read(homeReadingStateControllerProvider);
      expect(restored.filterValidated, isTrue);
      expect(restored.filter, const DiaryFilter.tag('Travel'));
      expect(restored.tagIds, unorderedEquals([second.id, target.id]));
      expect(restored.pendingResumeAnchor!.diaryId, savedAnchor.diaryId);
      expect(restored.anchor!.leadingOffset, savedAnchor.leadingOffset);
      expect(find.byTooltip(l10n.diary.dismissResumePosition), findsOneWidget);
      expect(diaries.spots, isEmpty);
    },
  );

  testWidgets(
    'shell compose omits an unvalidated category and diary reselect clears the prompt',
    (tester) async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      MoodiaryKVs.homeReadingState.set(
        PersistedHomeReadingState(
          filter: const .category('missing'),
          anchor: savedAnchor,
        ).encode(),
      );
      final diaries = _Diaries();
      addTearDown(diaries.events.close);
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const MobileRootShell()),
          GoRoute(
            path: NewDiaryRoute.path,
            builder: (_, state) =>
                Text('compose ${state.params['category_id']}'),
          ),
        ],
      );
      addTearDown(router.dispose);
      await _pumpHome(
        tester,
        diaries: diaries,
        sync: _Sync(),
        backend: _Backend(),
        ready: () async => false,
        categories: (_) => const AsyncLoading(),
        home: (_) => Router.withConfig(config: router),
      );
      await tester.pumpAndSettle();
      final bar = find.byType(MGlassNavBar);
      final container = ProviderScope.containerOf(
        tester.element(bar),
        listen: false,
      );
      expect(
        container.read(homeReadingStateControllerProvider).filterValidated,
        isFalse,
      );
      await tester.tap(
        find.descendant(of: bar, matching: find.byIcon(LucideIcons.pencilLine)),
      );
      await tester.pumpAndSettle();
      expect(find.text('compose null'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(
        find
            .descendant(
              of: bar,
              matching: find.text(l10n.app.homeNavigatorDiary),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(container.read(homeReadingStateControllerProvider).anchor, isNull);
    },
  );
}
