import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mobile/app/home/diary_home_page.dart';
import 'package:moodiary_mobile/app/shell/root_shell.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _Diaries extends Fake implements DiaryRepository {
  final events = StreamController<DiaryEvent>.broadcast(sync: true);
  final Map<String, Diary> stored;
  int categoryCountQueries = 0;
  int setVisibilityCalls = 0;
  Completer<void>? deleteGate;

  _Diaries([Iterable<Diary> initial = const []])
    : stored = {for (final d in initial) d.id: d};

  @override
  Stream<DiaryEvent> get diaryEvents => events.stream;

  @override
  Future<Diary?> getDiaryByBusinessId(String id) async => stored[id];

  @override
  Future<void> setVisibility(Diary diary, {required bool show}) async {
    setVisibilityCalls++;
    if (!show && deleteGate != null) {
      await deleteGate!.future;
    }
    final updated = diary.copyWith(show: show);
    stored[diary.id] = updated;
    events.add(DiaryUpdated(updated));
  }

  @override
  Future<List<DiarySummary>> getDiarySummariesByCategory({
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
    int? offset,
    int? limit,
    DiarySort sort = .timeDesc,
  }) async {
    final visible = [
      for (final d in stored.values)
        if (d.show) diarySummaryFromDiary(d),
    ]..sort(diarySummarySortComparator(sort));
    final start = offset ?? 0;
    if (start >= visible.length) return [];
    final end = limit == null
        ? visible.length
        : (start + limit).clamp(0, visible.length);
    return visible.sublist(start, end);
  }

  @override
  Future<Map<DateTime, int>> diaryCountByMonth({
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
    DiarySort sort = .timeDesc,
  }) async => {};

  @override
  Future<({Map<String, int> byCategory, int total})>
  diaryCountByCategory() async {
    categoryCountQueries++;
    return (byCategory: <String, int>{}, total: 0);
  }
}

class _Categories extends Fake implements CategoryRepository {
  @override
  Stream<CategoryEvent> get categoryEvents => const Stream.empty();
}

class _Tags extends Fake implements TagRepository {
  int allTagsCalls = 0;
  int usageCalls = 0;

  @override
  Stream<TagEvent> get tagEvents => const Stream.empty();

  @override
  Future<List<Tag>> getAllTags({bool includeDeleted = false}) async {
    allTagsCalls++;
    return const [];
  }

  @override
  Future<List<TagUsage>> getTagUsage() async {
    usageCalls++;
    return const [];
  }
}

class _Backend extends Fake implements IRemoteSyncBackend {
  @override
  Future<bool> isReady() async => true;

  @override
  Future<Uint8List?> readObject(String key) async => null;

  @override
  String? get persistentBackendId => null;
}

class _Sync extends SyncController {
  final pending = Completer<SyncOutcome>();
  Completer<void>? beforePrepare;
  int runs = 0;

  @override
  Future<SyncOutcome?> sync({
    Future<bool> Function(SyncOperation, IRemoteSyncBackend)? prepare,
  }) async {
    if (beforePrepare case final gate?) {
      await gate.future;
      return ref
          .read(syncOperationGuardProvider)
          .tryWithOperation<SyncOutcome?>((operation) async {
            final backend = ref.read(activeSyncBackendProvider);
            if (prepare != null && !await prepare(operation, backend)) {
              return null;
            }
            return run(operation, backend, .sync, .manual);
          });
    }
    return super.sync(prepare: prepare);
  }

  @override
  Future<SyncOutcome> run(
    SyncOperation operation,
    IRemoteSyncBackend backend,
    SyncDirection direction,
    SyncTrigger trigger,
  ) {
    runs++;
    return pending.future;
  }
}

Future<void> _pumpHome(
  WidgetTester tester, {
  required _Diaries diaries,
  required _Sync sync,
  required _Backend backend,
  required Future<bool> Function() ready,
  TagRepository? tags,
  bool online = true,
  WidgetBuilder? home,
}) => tester.pumpWidget(
  ProviderScope(
    retry: (_, _) => null,
    overrides: [
      diaryRepositoryProvider.overrideWithValue(diaries),
      dashboardControllerProvider.overrideWithBuild(
        (_, _) => Completer<Never>().future,
      ),
      moodInsightsControllerProvider.overrideWithBuild(
        (_, _) => Completer<Never>().future,
      ),
      orderedCategoriesProvider.overrideWithValue(const AsyncData([])),
      orderedPlacesProvider.overrideWithValue(const AsyncData([])),
      categoryRepositoryProvider.overrideWithValue(_Categories()),
      secretKvProvider(MoodiarySecureKVs.qweatherKey)
          .overrideWith((_) async => null),
      if (tags != null)
        tagRepositoryProvider.overrideWithValue(tags)
      else ...[
        tagsByIdProvider.overrideWithValue(const AsyncData({})),
        tagCatalogProvider.overrideWithValue(
          const AsyncData((byId: {}, usage: [])),
        ),
      ],
      syncBackendReadyProvider.overrideWith((_) => ready()),
      activeSyncBackendProvider.overrideWithValue(backend),
      configuredCloudBackendIdsProvider.overrideWith((_) async => {}),
      syncControllerProvider.overrideWith(() => sync),
      syncOnlineCheckProvider.overrideWithValue(() async => online),
      syncLoggerProvider.overrideWith((ref) {
        final logger = SyncLogger.memory();
        ref.onDispose(() => unawaited(logger.dispose()));
        return logger;
      }),
    ],
    child: TranslationProvider(
      child: MuiTestApp(
        home: home == null ? const DiaryHomePage() : Builder(builder: home),
      ),
    ),
  ),
);

void main() {
  testWidgets('root shell switches tabs and opens the category panel', (
    tester,
  ) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    final diaries = _Diaries();
    addTearDown(diaries.events.close);
    await _pumpHome(
      tester,
      diaries: diaries,
      sync: _Sync(),
      backend: _Backend(),
      ready: () async => false,
      home: (_) => const MobileRootShell(),
    );
    await tester.pump();
    Finder tab(IconData icon) => find.descendant(
      of: find.byType(MGlassNavBar),
      matching: find.byIcon(icon),
    );
    int? index() =>
        tester.widget<MLazyIndexedStack>(find.byType(MLazyIndexedStack)).index;
    await tester.tap(tab(LucideIcons.circleUser).first);
    await tester.pumpAndSettle();
    expect(index(), 2);
    await tester.tap(tab(LucideIcons.bookText).first);
    await tester.pumpAndSettle();
    expect(index(), 0);
    await tester.tap(find.byTooltip(l10n.diary.allCategories));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(MSidePanel),
        matching: find.byType(CategoryDrawer),
      ),
      findsOneWidget,
    );
  });

  testWidgets('all diaries title does not query category counts', (
    tester,
  ) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    final diaries = _Diaries();
    addTearDown(diaries.events.close);
    await _pumpHome(
      tester,
      diaries: diaries,
      sync: _Sync(),
      backend: _Backend(),
      ready: () async => false,
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.common.appName), findsOneWidget);
    expect(diaries.categoryCountQueries, 0);
  });

  testWidgets('home keeps tagsByIdProvider warm without querying tag usage', (
    tester,
  ) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    final diaries = _Diaries();
    addTearDown(diaries.events.close);
    final tags = _Tags();
    await _pumpHome(
      tester,
      diaries: diaries,
      tags: tags,
      sync: _Sync(),
      backend: _Backend(),
      ready: () async => false,
    );
    await tester.pumpAndSettle();

    expect(tags.allTagsCalls, 1);
    expect(tags.usageCalls, 0);
  });

  test('selected tag follows surviving ids and prefers its current name', () {
    final first = Tag.create('Trip');
    final second = Tag.create('Trip');
    final previous = {first.id: first, second.id: second};
    final renamed = second.copyWith(name: 'Travel');
    final deleted = first.copyWith(deleted: true);
    final unrelated = Tag.create('Other');
    String? resolve(List<Tag> current) => resolveSelectedTagName(
      'Trip',
      previous,
      {for (final tag in current) tag.id: tag},
    );

    expect(resolve([first, renamed]), 'Trip');
    expect(resolve([deleted, renamed]), 'Travel');
    expect(resolve([deleted, unrelated]), isNull);
  });

  for (final mode in ViewModeType.values) {
    testWidgets('${mode.name} can sync its first diary and pull again', (
      tester,
    ) async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      MoodiaryKVs.homeViewMode.set(mode.number);
      setupPluralResolvers();
      final diaries = _Diaries();
      addTearDown(diaries.events.close);
      final sync = _Sync();
      var ready = Completer<bool>();
      await _pumpHome(
        tester,
        diaries: diaries,
        sync: sync,
        backend: _Backend(),
        ready: () => ready.future,
      );
      await tester.pumpAndSettle();
      final refresh = find.byType(MRefresh);
      final state = tester.state(refresh);
      final context = tester.element(refresh);
      final container = ProviderScope.containerOf(context, listen: false);
      expect(tester.widget<MRefresh>(refresh).onRefresh, isNull);
      ready.complete(false);
      await tester.pumpAndSettle();
      expect(tester.widget<MRefresh>(refresh).onRefresh, isNull);
      ready = Completer<bool>()..complete(true);
      container.invalidate(syncBackendReadyProvider);
      await tester.pumpAndSettle();
      expect(find.text(l10n.diary.tabViewEmpty), findsOneWidget);
      Future<void> pull() async {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, 160));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump();
      }

      await pull();
      expect(sync.runs, 1);
      expect(tester.widget<MRefresh>(refresh).refreshEnabled, isFalse);
      final diary = Diary.empty(type: .tiptap).copyWith(
        content: TiptapContent.wrapPlainText('First diary'),
        contentText: 'First diary',
      );
      diaries.events.add(DiaryEvent.created(diary, fromSync: true));
      await tester.pump();
      expect(tester.state(refresh), same(state));
      expect(find.byKey(ValueKey(diary.id)), findsOneWidget);
      expect(find.text(l10n.sync.statusRunning), findsOneWidget);
      sync.pending.complete(
        SyncOutcome(
          at: DateTime(2026),
          trigger: .manual,
          direction: .sync,
          kind: .changed,
          elapsed: Duration.zero,
          report: const SyncReport(
            elapsed: Duration.zero,
            pulled: SyncCounts(diaries: 1),
            pushed: SyncCounts(tags: 1),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text(l10n.sync.pullSyncedCount(count: 2)), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 851));
      await tester.pumpAndSettle();
      await pull();
      expect(sync.runs, 2);
      await tester.pump(const Duration(milliseconds: 851));
      await tester.pumpAndSettle();
    });
  }

  testWidgets('offline pull shows unable to connect without starting sync', (
    tester,
  ) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    final diaries = _Diaries();
    addTearDown(diaries.events.close);
    final sync = _Sync();
    await _pumpHome(
      tester,
      diaries: diaries,
      sync: sync,
      backend: _Backend(),
      ready: () async => true,
      online: false,
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(CustomScrollView), const Offset(0, 160));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();

    expect(find.text(l10n.sync.pullUnreachable), findsOneWidget);
    expect(sync.runs, 0);
    await tester.pump(const Duration(milliseconds: 851));
    await tester.pumpAndSettle();
  });

  testWidgets('tab switch before rebuild cancels pending pull-to-sync prompt', (
    tester,
  ) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    final diaries = _Diaries();
    addTearDown(diaries.events.close);
    final gate = Completer<void>();
    final sync = _Sync()..beforePrepare = gate;
    var active = true;
    var tabBuilds = 0;
    await _pumpHome(
      tester,
      diaries: diaries,
      sync: sync,
      backend: _Backend(),
      ready: () async => true,
      home: (_) => StatefulBuilder(
        builder: (context, setState) {
          tabBuilds++;
          return Stack(
            children: [
              DiaryHomePage(isActiveTab: () => active),
              Positioned(
                right: 0,
                bottom: 0,
                child: MButton(
                  variant: .plain,
                  onPressed: () => setState(() => active = false),
                  label: 'Switch tab',
                ),
              ),
            ],
          );
        },
      ),
    );
    await tester.pumpAndSettle();
    final outcome = tester.widget<MRefresh>(find.byType(MRefresh)).onRefresh!();
    var completed = false;
    unawaited(outcome.then((_) => completed = true));
    await tester.pump();
    final buildsBeforeTap = tabBuilds;
    await tester.tap(find.text('Switch tab'));
    gate.complete();
    await tester.idle();
    expect(tabBuilds, buildsBeforeTap);
    expect(completed, isTrue);
    await tester.pumpAndSettle();
    expect(await outcome, isNull);
    expect(sync.runs, 0);
    expect(tabBuilds, greaterThan(buildsBeforeTap));
  });

  testWidgets(
    'home batch delete guards re-entrancy and undo restores tail item without dropping loaded pages',
    (tester) async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      final base = DateTime(2026, 6, 1);
      final seeded = [
        for (var i = 0; i < 61; i++)
          Diary.empty(type: .tiptap).copyWith(
            id: 'd-${i.toString().padLeft(2, '0')}',
            time: base.subtract(Duration(hours: i)),
            content: TiptapContent.wrapPlainText('Entry $i'),
            contentText: 'Entry $i',
          ),
      ];
      final tailId = seeded[59].id;
      final diaries = _Diaries(seeded);
      final gate = Completer<void>();
      diaries.deleteGate = gate;
      addTearDown(diaries.events.close);

      final navigatorKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            diaryRepositoryProvider.overrideWithValue(diaries),
            dashboardControllerProvider.overrideWithBuild(
              (_, _) => Completer<Never>().future,
            ),
            moodInsightsControllerProvider.overrideWithBuild(
              (_, _) => Completer<Never>().future,
            ),
            orderedCategoriesProvider.overrideWithValue(const AsyncData([])),
            orderedPlacesProvider.overrideWithValue(const AsyncData([])),
            categoryRepositoryProvider.overrideWithValue(_Categories()),
            secretKvProvider(MoodiarySecureKVs.qweatherKey)
                .overrideWith((_) async => null),
            tagsByIdProvider.overrideWithValue(const AsyncData({})),
            tagCatalogProvider.overrideWithValue(
              const AsyncData((byId: {}, usage: [])),
            ),
            syncBackendReadyProvider.overrideWith((_) async => false),
            activeSyncBackendProvider.overrideWithValue(_Backend()),
            configuredCloudBackendIdsProvider.overrideWith((_) async => {}),
            syncControllerProvider.overrideWith(_Sync.new),
            syncOnlineCheckProvider.overrideWithValue(() async => true),
            syncLoggerProvider.overrideWith((ref) {
              final logger = SyncLogger.memory();
              ref.onDispose(() => unawaited(logger.dispose()));
              return logger;
            }),
          ],
          child: TranslationProvider(
            child: MuiTestApp(
              navigatorKey: navigatorKey,
              builder: (_, child) =>
                  MToastHost(navigatorKey: navigatorKey, child: child!),
              home: const DiaryHomePage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(DiaryHomePage)),
        listen: false,
      );
      final controllerProvider = diaryControllerProvider();
      await container.read(controllerProvider.notifier).loadMore();
      await tester.pumpAndSettle();
      expect(container.read(controllerProvider).value!.hasMore, isTrue);
      expect(container.read(controllerProvider).value!.items, hasLength(60));
      expect(container.read(controllerProvider).value!.items.last.id, tailId);

      container.read(diarySelectionProvider.notifier).toggle(tailId);
      await tester.pumpAndSettle();

      final deleteFinder = find.ancestor(
        of: find.byTooltip(l10n.common.delete),
        matching: find.byType(MIconButton),
      );
      expect(tester.widget<MIconButton>(deleteFinder).onPressed, isNotNull);

      await tester.tap(deleteFinder);
      await tester.pump();
      expect(tester.widget<MIconButton>(deleteFinder).onPressed, isNull);
      await tester.tap(deleteFinder, warnIfMissed: false);
      await tester.pump();
      expect(diaries.setVisibilityCalls, 1);

      gate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(container.read(diarySelectionProvider), isEmpty);
      expect(
        container
            .read(controllerProvider)
            .value!
            .items
            .any((item) => item.id == tailId),
        isFalse,
      );

      await tester.tap(find.text(l10n.common.undo));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final restoredItems = container.read(controllerProvider).value!.items;
      expect(restoredItems, hasLength(60));
      expect(restoredItems.last.id, tailId);
      expect(find.text(l10n.diary.recycleRestored), findsOneWidget);
      await tester.pumpAndSettle();
    },
  );
}
