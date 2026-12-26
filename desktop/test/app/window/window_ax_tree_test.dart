import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_desktop/app/shell/desktop_shell.dart';
import 'package:moodiary_desktop/app/shell/desktop_workspace.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_local_ai/moodiary_local_ai.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _AxTreeTestBinding extends AutomatedTestWidgetsFlutterBinding {
  final axTree = AxTreeVerifier();

  static _AxTreeTestBinding ensureInitialized() =>
      _instance ??= _AxTreeTestBinding();

  static _AxTreeTestBinding? _instance;

  @override
  ui.SemanticsUpdateBuilder createSemanticsUpdateBuilder() =>
      axTree.wrap(super.createSemanticsUpdateBuilder());
}

class _FakeHttp extends Fake implements IHttpClient {}

class _WorkspaceRepository extends Fake implements DiaryRepository {
  @override
  Stream<DiaryEvent> get diaryEvents => const Stream.empty();

  @override
  Future<List<Diary>> getDiariesByDateRange(
    DateTime start,
    DateTime end, {
    bool visibleOnly = true,
  }) async => const [];

  @override
  Future<Diary?> getDiaryByBusinessId(String id) async => null;

  @override
  Future<List<Diary>> getForwardLinks(String id) async => const [];

  @override
  Future<List<Diary>> getBacklinks(String id) async => const [];
}

class _WorkspaceTombstones extends Fake implements TombstoneRepository {
  @override
  Future<SyncTombstone?> getByKey(String key) async => null;
}

class _PopulatedDiaryList extends DiaryController {
  @override
  DiaryListState build({
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
    String? placeId,
    DiarySort? sortOverride,
  }) => DiaryListState(
    items: [
      DiarySummary(
        id: 'd1',
        heading: 'Morning notes',
        contentPreview: 'Quiet start to the day.',
        time: DateTime(2026, 12, 13, 9, 15),
        lastModified: DateTime(2026, 12, 13, 9, 30),
        mood: .good,
        visualMedia: const [],
        imageCount: 0,
        videoCount: 0,
        audioCount: 0,
        fileCount: 0,
      ),
    ],
    sort: .timeDesc,
    hasMore: false,
  );
}

class _EmptyDiaryList extends DiaryController {
  @override
  DiaryListState build({
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
    String? placeId,
    DiarySort? sortOverride,
  }) => DiaryListState(items: const [], sort: .timeDesc, hasMore: false);
}

class _StubCategories extends CategoryController {
  @override
  List<Category> build() => const [];
}

class _StubPlaces extends PlaceController {
  @override
  List<Place> build() => const [];
}

class _StubDashboard extends DashboardController {
  @override
  Future<DashboardStats> build() async => const DashboardStats(
    journalDays: 1,
    diaryCount: 1,
    wordCount: 120,
    categoryCount: 0,
    streakDays: 1,
    thisMonthCount: 1,
    tagCount: 0,
    byDay: {},
    lastYearCount: 0,
  );
}

class _StubSearch extends DiarySearchController {
  @override
  DiarySearchState build() => const DiarySearchState();

  @override
  Future<void> search(String text) async {}
}

class _StubSync extends SyncController {
  @override
  SyncStatus build() => const SyncStatus();
}

class _StubRecycleBin extends RecycleBinDiaries {
  @override
  List<Diary> build() => const [];
}

void main() {
  final binding = _AxTreeTestBinding.ensureInitialized();

  setUpAll(setupPluralResolvers);

  setUp(() {
    binding.axTree.reset();
    KVStore.installForTesting(MemoryKVStorage());
    SecureKVStore.installForTesting(MemorySecureKVStorage());
    PlatformService.resetForTesting();
    PlatformService.get().applicationSupportPath = '/moodiary';
    addTearDown(PlatformService.resetForTesting);
    addTearDown(KVStore.resetForTesting);
    addTearDown(SecureKVStore.resetForTesting);
  });

  testWidgets(
    'DesktopWorkspace keeps window bar in AXTree across hover, search, focus and resize on Windows',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 800);
      addTearDown(tester.view.reset);

      final semantics = tester.ensureSemantics();
      try {
        final router = GoRouter(
          routes: [
            moodiaryRoute(
              path: DiaryHomeRoute.path,
              builder: (_, _) => const DesktopShell(),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              localModelsProvider.overrideWithValue(null),
              recycleBinDiariesProvider.overrideWith(_StubRecycleBin.new),
              diarySearchControllerProvider.overrideWith(_StubSearch.new),
              tagCatalogProvider.overrideWith(
                (_) async => (byId: <String, Tag>{}, usage: const <TagUsage>[]),
              ),
              placeFootprintsProvider.overrideWith((_) async => const {}),
              diaryControllerProvider().overrideWith(_PopulatedDiaryList.new),
              diaryControllerProvider(uncategorized: true)
                  .overrideWith(_EmptyDiaryList.new),
              diaryRepositoryProvider.overrideWithValue(_WorkspaceRepository()),
              tombstoneRepositoryProvider.overrideWithValue(
                _WorkspaceTombstones(),
              ),
              categoryControllerProvider.overrideWith(_StubCategories.new),
              placeControllerProvider.overrideWith(_StubPlaces.new),
              tagsByIdProvider.overrideWith((_) async => const {}),
              categoryDiaryCountsProvider.overrideWith(
                (_) async => (byCategory: const <String, int>{}, total: 1),
              ),
              filePickerProvider.overrideWithValue(
                NativeFilePicker(onImagesSkipped: (_) {}),
              ),
              httpClientProvider.overrideWithValue(_FakeHttp()),
              secretKvProvider(MoodiarySecureKVs.qweatherKey)
                  .overrideWithValue(const AsyncData(null)),
              dashboardControllerProvider.overrideWith(_StubDashboard.new),
              syncBackendReadyProvider.overrideWith((_) async => false),
              syncControllerProvider.overrideWith(_StubSync.new),
              syncOnlineCheckProvider.overrideWithValue(() async => true),
              syncNetworkConnectedProvider.overrideWith(
                (_) => Stream.value(true),
              ),
              autoSyncNextPollAtProvider.overrideWithValue(null),
            ],
            child: TranslationProvider(
              child: MuiApp.router(
                theme: buildMuiTheme(
                  brightness: .light,
                  density: const MuiDensity.pointer(),
                  platform: TargetPlatform.windows,
                ),
                routerConfig: router,
                builder: (_, child) =>
                    DesktopWorkspace(router: router, child: child!),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Window bar controls must remain exposed in the semantics tree.
        final appMenu = find.byIcon(LucideIcons.menu);
        final sidebar = find.byIcon(LucideIcons.panelLeft);
        final details = find.byIcon(LucideIcons.panelRight);
        final syncButton = find.byType(DesktopSyncStatusButton);
        final searchField = find.byType(DesktopSearchField);
        expect(appMenu, findsOneWidget);
        expect(sidebar, findsOneWidget);
        expect(details, findsOneWidget);
        expect(syncButton, findsOneWidget);
        expect(searchField, findsOneWidget);

        final liveTooltips = {
          for (final node in binding.axTree.liveNodes.values)
            if (node.tooltip.isNotEmpty) node.tooltip,
        };
        final liveLabels = {
          for (final node in binding.axTree.liveNodes.values)
            if (node.label.isNotEmpty) node.label,
        };
        expect(
          liveTooltips.contains(l10n.desktop.appMenuTooltip) ||
              liveLabels.contains(l10n.desktop.appMenuTooltip),
          isTrue,
          reason: 'Window bar app menu button must not be blocked from AXTree',
        );

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);

        for (final target in [appMenu, sidebar, syncButton, details]) {
          await mouse.moveTo(tester.getCenter(target));
          await tester.pump(const Duration(milliseconds: 600));
        }
        await mouse.moveTo(Offset.zero);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();

        // Focus search field to open its OverlayPortal popover, then close it.
        await tester.tap(searchField);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        // Keyboard focus + window resize exercises _FocusRing inside MTooltip.
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        tester.view.physicalSize = const Size(1024, 720);
        await tester.pumpAndSettle();

        expect(binding.axTree.batchCount, greaterThan(0));
        expect(binding.axTree.violations, isEmpty);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      } finally {
        semantics.dispose();
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}
