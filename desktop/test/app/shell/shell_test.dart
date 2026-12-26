import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_desktop/app/settings/desktop_settings_view.dart';
import 'package:moodiary_desktop/app/shell/commands.dart';
import 'package:moodiary_desktop/app/shell/desktop_scope.dart';
import 'package:moodiary_desktop/app/shell/desktop_shell.dart';
import 'package:moodiary_desktop/app/shell/desktop_workspace.dart';
import 'package:moodiary_desktop/app/shell/navigation.dart';
import 'package:moodiary_desktop/app/window/desktop_tray.dart';
import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:moodiary_desktop/app/window/exit_barrier.dart';
import 'package:moodiary_desktop/app/window/window_bar.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_export/moodiary_export.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_local_ai/moodiary_local_ai.dart';
import 'package:moodiary_lock/moodiary_lock.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_native/moodiary_native.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:mui/testing.dart';
import 'package:window_manager/window_manager.dart'
    show MaximizeButtonArea, WindowCaptionButton;

class _WorkspaceTrayBackend implements DesktopTrayBackend {
  int mounts = 0;
  int updates = 0;
  int disposes = 0;
  bool active = false;
  List<DesktopTrayEntry> entries = const [];

  @override
  bool mount({
    required String tooltip,
    required List<DesktopTrayEntry> entries,
    required VoidCallback onActivate,
    required ValueChanged<DesktopTrayAction> onAction,
  }) {
    mounts++;
    active = true;
    this.entries = entries;
    return true;
  }

  @override
  void update({
    required String tooltip,
    required List<DesktopTrayEntry> entries,
  }) {
    updates++;
    this.entries = entries;
  }

  @override
  void dispose() {
    disposes++;
    active = false;
  }
}

class _PaneSession extends Fake implements DiaryEditSession {
  _PaneSession(this.editor, this.diary, {this.sessionSavedAt});
  @override
  final Diary diary;
  @override
  final MoodiaryEditorController editor;
  @override
  final DateTime? sessionSavedAt;
  @override
  DateTime? get lastSavedAt => sessionSavedAt;
  @override
  bool get editing => true;
  @override
  DiarySaveStatus get saveStatus => .idle;
  @override
  final elapsed = ValueNotifier(0);
}

class _PaneMetadata extends DiaryMetadataController {
  _PaneMetadata(super.session);
  DiaryMood? picked;
  String? weatherCode;
  int fetchedWeather = 0;
  int fetchedPosition = 0;
  @override
  void changeMood(DiaryMood? mood) => picked = mood;
  @override
  void changeWeather(DiaryWeather? weather) => weatherCode = weather?.icon;
  @override
  Future<WeatherResult?> fetchWeather(Locale locale) async {
    fetchedWeather++;
    return null;
  }

  @override
  Future<PlaceResult?> fetchPosition(Locale locale) async {
    fetchedPosition++;
    return null;
  }

  @override
  Future<void> locateForPlaces() async {}
}

DesktopEditorPane _testPane(
  _PaneMetadata metadata, {
  Key? key,
  VoidCallback? onAddTag,
  required Widget child,
  int incoming = 0,
  int outgoing = 0,
}) => DesktopEditorPane(
  key: key,
  session: metadata.session,
  metadata: metadata,
  characterCount: ValueNotifier<int?>(null),
  links: ValueNotifier((incoming: incoming, outgoing: outgoing)),
  qweatherReady: true,
  onAddTag: onAddTag,
  child: child,
);

class _FixedLocation extends LocationApi {
  _FixedLocation(this.read);
  final LocationFix Function() read;
  @override
  Future<bool> isServiceEnabled() async => true;
  @override
  Future<LocationAuthorization> requestPermission() async => .granted;
  @override
  Future<LocationFix?> lastKnown() async => read();
  @override
  Future<LocationFix?> current(bool precise, int timeoutMillis) async => read();
}

class _FakeHttp extends Fake implements IHttpClient {}

class _PausedExportSource extends Fake implements File {
  final resume = Completer<void>();
  bool paused = false;
  bool closed = false;

  @override
  Stream<List<int>> openRead([int? start, int? end]) async* {
    try {
      yield [1, 2, 3];
      paused = true;
      await resume.future;
      yield [4];
    } finally {
      closed = true;
    }
  }
}

class _DelayedExport extends ExportService {
  _DelayedExport(super.diaries, super.categories, super.tags, super.places);
  final pending = Completer<ExportOutcome>();
  bool started = false;

  @override
  Future<ExportOutcome> run({
    required ExportFormat format,
    required ExportScope scope,
    required ExportSettings settings,
    required String videoLabel,
    required String audioLabel,
    required String attachmentLabel,
    void Function(ExportProgress)? onProgress,
    Object? cancel,
    required MoodPalette palette,
    Object? imageStyle,
  }) {
    started = true;
    return pending.future;
  }
}

class _PausedDiaries extends DiaryRepository {
  _PausedDiaries(super.db);

  Future<void> Function()? beforeRead, beforeLookup, beforeWrite;

  @override
  Future<Diary?> getDiaryByBusinessId(String id) async {
    await beforeRead?.call();
    return super.getDiaryByBusinessId(id);
  }

  @override
  Future<List<Diary>> getDiariesByIds(List<String> ids) async {
    await beforeLookup?.call();
    return super.getDiariesByIds(ids);
  }

  @override
  Future<void> updateADiary({
    required Diary newDiary,
    IndexMode index = .inline,
    bool fromSync = false,
  }) async {
    await beforeWrite?.call();
    await super.updateADiary(
      newDiary: newDiary,
      index: index,
      fromSync: fromSync,
    );
  }
}

class _RefillDiaries extends DiaryRepository {
  _RefillDiaries(super.db);
  bool fail = false;

  @override
  Future<List<DiarySummary>> getDiarySummariesByCategory({
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
    String? placeId,
    int? offset,
    int? limit,
    DiarySort sort = .timeDesc,
  }) async {
    if (fail && categoryId == 'Travel') {
      throw StateError('Cannot load next page');
    }
    return super.getDiarySummariesByCategory(
      categoryId: categoryId,
      uncategorized: uncategorized,
      tagName: tagName,
      placeId: placeId,
      offset: offset,
      limit: limit,
      sort: sort,
    );
  }
}

class _UsageTags extends TagRepository {
  _UsageTags(super.db);
  bool fail = false;
  @override
  Future<List<TagUsage>> getTagUsage() async {
    if (fail) throw StateError('Tag usage unavailable');
    return super.getTagUsage();
  }
}

class _DelayedTags extends TagRepository {
  _DelayedTags(super.db);
  final pending = Completer<void>();
  bool started = false;
  @override
  Future<List<String>> ensureTags(List<String> names) async {
    started = true;
    await pending.future;
    return super.ensureTags(names);
  }
}

class _RestorePicker extends NativeFilePicker {
  _RestorePicker() : super(onImagesSkipped: (_) {});
  @override
  Future<XFile?> pickFile({List<String>? allowedExtensions}) async =>
      XFile('restore.zip');
}

class _CancelledImagePicker extends NativeFilePicker {
  _CancelledImagePicker() : super(onImagesSkipped: (_) {});
  @override
  Future<List<XFile>> pickImages(
    BuildContext context, {
    int maxAssets = 9,
  }) async => const [];
}

class _RestoreArchive extends Fake implements IBackupArchive {
  late final DiaryRepository repository;
  String? before;
  @override
  Future<BackupImportResult> import(String zipPath) async {
    final current = (await repository.getDiaryByBusinessId('Outside'))!;
    before = current.contentText;
    await repository.insertADiary(
      _entry('Restored').copyWith(
        id: current.id,
        lastModified: current.lastModified.add(const Duration(seconds: 1)),
      ),
    );
    return const BackupImportResult(
      diaryCount: 1,
      categoryCount: 0,
      tagCount: 0,
      mediaCount: 0,
      failed: 0,
    );
  }
}

class _TestSync extends SyncController {
  @override
  SyncStatus build() => const SyncStatus();

  int attempts = 0;

  @override
  Future<SyncOutcome?> sync({
    Future<bool> Function(SyncOperation, IRemoteSyncBackend)? prepare,
  }) async {
    attempts++;
    return null;
  }

  void update(SyncStatus next) => state = next;

  @override
  void stop() => state = state.copyWith(stopping: true);
}

class _WorkspaceRepository extends Fake implements DiaryRepository {
  @override
  Future<List<Diary>> getDiariesByDateRange(
    DateTime start,
    DateTime end, {
    bool visibleOnly = true,
  }) async => [
    _entry('Calendar entry').copyWith(
      id: 'd1',
      time: DateTime(start.year, start.month, DateTime.now().day == 1 ? 2 : 1),
    ),
  ];
  @override
  Stream<DiaryEvent> get diaryEvents => const Stream.empty();
  @override
  Future<Diary?> getDiaryByBusinessId(String id) async =>
      Diary.empty(type: .tiptap).copyWith(
        id: id,
        contentText: 'Sample',
        content: '{"type":"doc","content":[{"type":"paragraph","content":[{"type":"text","text":"Sample"}]}]}',
      );
  @override
  Future<List<Diary>> getForwardLinks(String id) async => [
    if (id == 'd1')
      Diary.empty(type: .tiptap)
          .copyWith(id: 'd2', contentText: 'Linked entry'),
  ];
  @override
  Future<List<Diary>> getBacklinks(String id) async => [];
}

class _WorkspaceTombstones extends Fake implements TombstoneRepository {
  @override
  Future<SyncTombstone?> getByKey(String key) async => null;
}

class _Bin extends RecycleBinDiaries {
  _Bin([this.pendingRestore]);
  final Future<bool>? pendingRestore;

  @override
  List<Diary> build() => [
    for (var i = 1; i <= 3; i++) _entry('Trash $i').copyWith(show: false),
  ];
  @override
  Future<bool> permanentDelete(String id) async {
    state = AsyncData(state.requireValue.where((d) => d.id != id).toList());
    return true;
  }

  @override
  Future<bool> restore(Diary diary) async {
    if (diary.id == 'Trash 2' &&
        pendingRestore != null &&
        !await pendingRestore!) {
      return false;
    }
    return permanentDelete(diary.id);
  }
}

Diary _entry(String text) => Diary.empty(type: .tiptap).copyWith(
  id: text,
  contentText: text,
  content:
      '{"type":"doc","content":[{"type":"paragraph","content":[{"type":"text","text":"$text"}]}]}',
);

class _Semantic extends Fake implements SemanticSearch {
  final ready = Completer<void>();
  int calls = 0;
  @override
  RelatedRun related(DiarySearchQuery query) {
    calls++;
    return (result: _find(query), cancel: () {});
  }

  Future<List<DiarySearchHit>> _find(DiarySearchQuery query) async {
    await ready.future;
    return [
      for (final diary in await query.diaries.getDiariesByIds(['similar']))
        DiarySearchHit(
          diary: diary,
          excerpt: 'Apple trees in bloom',
          keyword: false,
        ),
    ];
  }
}

class _Search extends DiarySearchController {
  @override
  DiarySearchState build() => const DiarySearchState();
  @override
  Future<void> search(String text) async {
    state = state.copyWith(
      query: text,
      totalCount: 2,
      results: [
        DiarySearchHit(diary: _entry(text), excerpt: text),
        DiarySearchHit(diary: _entry('Another $text'), excerpt: text),
      ],
    );
  }

  @override
  Future<void> setDatePreset(DateRangePreset preset) async {
    state = state.copyWith(datePreset: preset, totalCount: 0, results: []);
    if (preset == .all) await search(state.query);
  }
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
        heading: '雨天咖啡馆',
        contentPreview: '下午在巷口坐了很久。',
        time: DateTime(2026, 12, 13, 15, 20),
        lastModified: DateTime(2026, 12, 13, 15, 42),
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
    journalDays: 3,
    diaryCount: 1,
    wordCount: 420,
    categoryCount: 0,
    streakDays: 3,
    thisMonthCount: 4,
    tagCount: 0,
    byDay: {},
    lastYearCount: 0,
  );
}

void main() {
  setUpAll(setupPluralResolvers);
  setUp(() {
    KVStore.installForTesting(MemoryKVStorage());
    SecureKVStore.installForTesting(MemorySecureKVStorage());
    PlatformService.resetForTesting();
    PlatformService.get().applicationSupportPath = '/moodiary';
    addTearDown(PlatformService.resetForTesting);
    addTearDown(KVStore.resetForTesting);
    addTearDown(SecureKVStore.resetForTesting);
  });

  void installTestPinCrypto() {
    final prevHasher = AppLockPin.hasher;
    final prevVerifier = AppLockPin.verifier;
    AppLockPin.hasher = (pin) async => '\$argon2id\$test\$$pin';
    AppLockPin.verifier = (hash, pin) async => hash == '\$argon2id\$test\$$pin';
    addTearDown(() async {
      await AppLockPin.clear();
      AppLockPin.hasher = prevHasher;
      AppLockPin.verifier = prevVerifier;
    });
  }

  Future<void> mount(
    WidgetTester tester,
    Widget child, {
    TargetPlatform platform = TargetPlatform.macOS,
    Brightness brightness = Brightness.light,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [localModelsProvider.overrideWithValue(null)],
        child: TranslationProvider(
          child: MuiTestApp(
            density: const MuiDensity.pointer(),
            platform: platform,
            brightness: brightness,
            home: child,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('sidebar keeps live section state, counts, and rail collapse', (
    tester,
  ) async {
    var settingsOpened = 0;
    final nav = DesktopNavigation();
    addTearDown(nav.dispose);
    await mount(
      tester,
      ListenableBuilder(
        listenable: nav,
        builder: (_, _) => SectionDeck(
          selected: nav.section,
          collapsed: nav.collapsed,
          select: nav.select,
          onOpenSettings: () => settingsOpened++,
          counts: const {
            DesktopSection.categories: 3,
            DesktopSection.tags: 12,
            DesktopSection.places: 5,
            DesktopSection.recycle: 99,
          },
          builder: (item) => item == DesktopSection.diaries
              ? const Center(child: MField())
              : Center(child: Text(item.name)),
        ),
      ),
    );
    expect(find.text(l10n.desktop.organize), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('99'), findsNothing);
    expect(find.text(l10n.app.recycle), findsOneWidget);
    expect(find.text(l10n.app.settingsTitle), findsOneWidget);

    await tester.enterText(find.byType(EditableText), 'retained');
    await tester.tap(find.text(l10n.app.meCalendar));
    await tester.pumpAndSettle();
    expect(find.text('calendar'), findsOneWidget);
    await tester.tap(find.text(l10n.app.settingsTitle));
    await tester.pumpAndSettle();
    expect(settingsOpened, 1);
    expect(nav.section, DesktopSection.calendar);
    await tester.tap(find.text(l10n.diary.diaries));
    await tester.pumpAndSettle();
    nav.toggleSidebar();
    await tester.pumpAndSettle();
    expect(find.byType(MNavRail), findsOneWidget);
    expect(find.text('retained'), findsOneWidget);
  });

  testWidgets(
    'selection waits for flush, arrow keys select, MDockedPane resizes and collapses',
    (tester) async {
      final saved = Completer<bool>();
      var calls = 0;
      await mount(
        tester,
        DesktopDiaryPanes(
          rows: [
            DiaryListRow(
              id: 'a',
              title: 'Alpha',
              excerpt: 'First excerpt',
              time: DateTime(2026, 3, 10),
              mood: .great,
            ),
            DiaryListRow(
              id: 'b',
              title: 'Beta',
              excerpt: 'Second excerpt',
              time: DateTime(2026, 2, 14),
              mood: .good,
            ),
          ],
          newDiary: 0,
          thisMonthCount: 2,
          streakDays: 3,
          flush: () {
            calls++;
            return saved.future;
          },
          delete: (_) async => true,
          detail: (id, _) => DesktopMetadataSplit(
            metadata: Text('metadata $id'),
            child: Text('reader $id'),
          ),
        ),
      );

      expect(find.byType(DesktopNoSelectionView), findsOneWidget);
      expect(find.byType(MDockedPane), findsNothing);

      await tester.tap(find.text('Alpha'));
      await tester.pumpAndSettle();
      expect(find.text('reader a'), findsOneWidget);
      expect(find.text('metadata a'), findsOneWidget);
      expect(find.byType(MDockedPane), findsOneWidget);
      expect(find.byType(MSplitter), findsNWidgets(2));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(calls, 1);
      expect(find.text('reader a'), findsOneWidget);
      saved.complete(true);
      await tester.pumpAndSettle();
      expect(find.text('reader b'), findsOneWidget);

      final split = tester
          .widgetList<MSplitter>(find.byType(MSplitter))
          .toList();
      for (final splitter in split) {
        splitter.onDelta(-12);
      }
      await tester.pumpAndSettle();
      expect(MoodiaryKVs.desktopListWidth.get(), 288);
      expect(MoodiaryKVs.desktopMetadataWidth.get(), 272);

      MoodiaryKVs.desktopMetadataVisible.set(false);
      await tester.pumpAndSettle();
      expect(find.text('metadata b'), findsNothing);
      expect(find.byType(MSplitter), findsOneWidget);

      tester.view.physicalSize = const Size(610, 600);
      await tester.pumpAndSettle();
      expect(find.text('reader b'), findsOneWidget);
      expect(find.text('Beta'), findsNothing);
      await tester.tap(find.byIcon(LucideIcons.arrowLeft));
      await tester.pumpAndSettle();
      expect(find.text('Beta'), findsOneWidget);
    },
  );

  testWidgets('category filtering keeps a matching editor while results load', (
    tester,
  ) async {
    final row = DiaryListRow(
      id: 'a',
      title: 'Alpha',
      time: DateTime(2026, 12, 13),
    );
    late StateSetter rebuild;
    String? filter;
    var loading = false;
    await mount(
      tester,
      StatefulBuilder(
        builder: (_, setState) {
          rebuild = setState;
          return DesktopDiaryPanes(
            rows: [if (!loading && filter != 'Empty') row],
            newDiary: 0,
            loading: loading,
            filter: filter == null
                ? const DiaryFilter.all()
                : DiaryFilter.category(filter!),
            filterName: filter,
            flush: () async => true,
            delete: (_) async => true,
            detail: (id, _) => Text('reader $id'),
          );
        },
      ),
    );
    await tester.tap(find.text('Alpha'));
    await tester.pumpAndSettle();
    rebuild(() {
      filter = 'Travel';
      loading = true;
    });
    await tester.pump();
    expect(find.text('reader a'), findsOneWidget);
    rebuild(() => loading = false);
    await tester.pumpAndSettle();
    expect(find.text('reader a'), findsOneWidget);
    rebuild(() => filter = 'Empty');
    await tester.pumpAndSettle();
    expect(find.byType(DesktopNoSelectionView), findsOneWidget);
    expect(find.text(l10n.diary.managerEmpty), findsOneWidget);
  });

  testWidgets('a failed flush keeps the current editor mounted', (
    tester,
  ) async {
    await mount(
      tester,
      DesktopDiaryPanes(
        rows: [
          DiaryListRow(id: 'a', title: 'Alpha', time: DateTime(2026, 3, 1)),
          DiaryListRow(id: 'b', title: 'Beta', time: DateTime(2026, 2, 1)),
        ],
        newDiary: 0,
        flush: () async => false,
        delete: (_) async => true,
        detail: (id, _) => Text('reader $id'),
      ),
    );
    await tester.tap(find.text('Alpha'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beta'));
    await tester.pumpAndSettle();
    expect(find.text('reader a'), findsOneWidget);
    expect(find.text('reader b'), findsNothing);
  });

  testWidgets('empty state wires new diary and all four import flows', (
    tester,
  ) async {
    final tapped = <String>[];
    await mount(
      tester,
      DesktopEmptyState(
        onNewDiary: () => tapped.add('new'),
        onSyncCloud: () => tapped.add('cloud'),
        onLanReceive: () => tapped.add('lan'),
        onRestoreBackup: () => tapped.add('restore'),
        onImportMarkdown: () => tapped.add('markdown'),
      ),
    );
    expect(find.text(l10n.diary.welcomeTitle), findsOneWidget);
    expect(find.text(l10n.diary.welcomeSubtitle), findsOneWidget);
    expect(find.text(l10n.diary.welcomeAlreadyHaveDiaries), findsOneWidget);

    await tester.tap(find.text(l10n.diary.writeFirstDiary));
    await tester.tap(find.text(l10n.diary.welcomeSyncCloud));
    await tester.tap(find.text(l10n.diary.welcomeLanReceive));
    await tester.tap(find.text(l10n.diary.welcomeRestoreBackup));
    await tester.tap(find.text(l10n.diary.welcomeImportMarkdown));
    await tester.pump();
    expect(tapped, ['new', 'cloud', 'lan', 'restore', 'markdown']);
  });

  testWidgets('diary context targets the clicked entry', (tester) async {
    final events = <String>[];
    await mount(
      tester,
      DesktopDiaryPanes(
        rows: [
          DiaryListRow(id: 'a', title: 'Alpha', time: DateTime(2026, 12, 13)),
        ],
        newDiary: 0,
        flush: () async => true,
        delete: (id) async {
          events.add('delete:$id');
          return true;
        },
        onSelect: (id) => events.add('multi:$id'),
        onExportDiary: (_, id) => events.add('export:$id'),
        detail: (id, _) => Text('reader $id'),
      ),
    );

    Future<void> openMenu() async {
      await tester.tap(find.text('Alpha'), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
    }

    await openMenu();
    expect(find.text(l10n.diary.copyLink), findsOneWidget);
    expect(find.text(l10n.diary.moveCategory), findsOneWidget);
    expect(find.text(l10n.diary.multiSelect), findsOneWidget);
    expect(find.text(l10n.diary.recycleDiary), findsOneWidget);
    expect(find.byType(DesktopNoSelectionView), findsOneWidget);
    await tester.tap(find.text(l10n.diary.exportDiary));
    await tester.pumpAndSettle();

    await openMenu();
    await tester.tap(find.text(l10n.diary.recycleDiary));
    await tester.pumpAndSettle();

    await openMenu();
    await tester.tap(find.text(l10n.diary.multiSelect));
    await tester.pumpAndSettle();
    expect(find.byType(MSelectMark), findsOneWidget);
    expect(events, ['export:a', 'delete:a', 'multi:a']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets(
    'diary multiselect limits Select All to loaded rows and exits with Escape',
    (tester) async {
      final rows = [
        for (var i = 0; i < 5; i++)
          DiaryListRow(
            id: '$i',
            title: 'Row $i',
            time: DateTime(2026, 1, i + 1),
            words: 10,
            audioCount: 1,
            imageCount: 2,
          ),
      ];
      var picked = <String>{};
      await mount(
        tester,
        StatefulBuilder(
          builder: (context, update) => DesktopDiaryPanes(
            rows: rows.take(4).toList(),
            newDiary: 0,
            flush: () async => true,
            delete: (_) async => true,
            detail: (id, _) => Text('reader $id'),
            more: true,
            loadSelected: (ids) async =>
                rows.where((row) => ids.contains(row.id)).toList(),
            selection: picked,
            onSelect: (id) => update(() {
              picked = {...picked};
              if (!picked.remove(id)) picked.add(id);
            }),
            replaceSelection: (ids) => update(() => picked = ids.toSet()),
            clearSelection: () => update(() => picked = {}),
          ),
        ),
      );
      await tester.tap(find.byIcon(LucideIcons.listChecks));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Row 2'));
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.tap(find.text('Row 0'));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(picked, {'0', '1', '2'});
      expect(find.text(l10n.diary.selectedEntries(count: 3)), findsOneWidget);
      expect(
        find.text(
          [
            l10n.diary.wordCount(count: 30),
            l10n.media.imageCount(count: 6),
            l10n.media.audioCount(count: 3),
          ].join(' · '),
        ),
        findsOneWidget,
      );
      expect(find.text(l10n.diary.moveBatch), findsOneWidget);
      expect(find.text(l10n.diary.batchTags), findsOneWidget);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
      expect(picked, {'0', '1', '2', '3'});
      expect(find.text('Row 4'), findsNothing);
      expect(find.text(l10n.diary.exportBatch(count: 4)), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(picked, isEmpty);
      expect(find.byType(MSelectMark), findsNothing);
    },
  );

  testWidgets(
    'draft stays selected above existing entries and opens the editor',
    (tester) async {
      await mount(
        tester,
        DesktopDiaryPanes(
          rows: [
            DiaryListRow(
              id: 'a',
              title: 'Alpha',
              time: DateTime.now(),
              mood: .great,
            ),
          ],
          newDiary: 1,
          flush: () async => true,
          delete: (_) async => true,
          detail: (id, _) => Text('editor $id'),
        ),
      );
      expect(find.text('editor null'), findsOneWidget);
      expect(find.text(l10n.diary.draftWaiting), findsOneWidget);
      expect(find.byType(MoodGlyph), findsOneWidget);
      expect(
        tester.getTopLeft(find.text(l10n.diary.draftTitle)).dy,
        lessThan(tester.getTopLeft(find.text('Alpha')).dy),
      );
      await tester.tap(find.text('Alpha'));
      await tester.pumpAndSettle();
      expect(find.text(l10n.diary.draftTitle), findsNothing);
      expect(find.text('editor a'), findsOneWidget);
    },
  );

  testWidgets(
    'empty filter keeps the list and today prompt with a clear action',
    (tester) async {
      var cleared = false;
      await mount(
        tester,
        DesktopDiaryPanes(
          rows: const [],
          filterName: 'Travel',
          clearFilter: () => cleared = true,
          newDiary: 0,
          flush: () async => true,
          delete: (_) async => true,
          detail: (_, _) => const SizedBox(),
        ),
      );
      expect(tester.widget<MChip>(find.byType(MChip)).selected, isTrue);
      expect(find.text(l10n.diary.managerEmpty), findsOneWidget);
      expect(find.byType(DesktopNoSelectionView), findsOneWidget);
      await tester.tap(find.text(l10n.diary.graphClearFilter));
      expect(cleared, isTrue);
    },
  );

  testWidgets('editor commands follow the newest mounted pane', (tester) async {
    final nav = DesktopNavigation();
    addTearDown(nav.dispose);
    final host = DesktopDiaryHost(nav, onOpenSettings: (_, {params}) {});
    final calls = <String>[];

    DesktopEditorPane pane(String id) => _testPane(
      _PaneMetadata(
        _PaneSession(MoodiaryEditorController(), Diary.empty(type: .tiptap)),
      ),
      key: ValueKey(id),
      onAddTag: () => calls.add(id),
      child: Text(id),
    );
    final first = pane('first');
    final second = pane('second');
    final panes = ValueNotifier([first]);
    addTearDown(panes.dispose);
    await mount(
      tester,
      ProviderScope(
        overrides: [
          categoryControllerProvider.overrideWith(_StubCategories.new),
          placeControllerProvider.overrideWith(_StubPlaces.new),
          tagsByIdProvider.overrideWith((_) async => const {}),
        ],
        child: DesktopScope(
          host: host,
          child: ValueListenableBuilder(
            valueListenable: panes,
            builder: (_, children, _) =>
                Stack(fit: StackFit.expand, children: children),
          ),
        ),
      ),
    );
    panes.value = [first, second];
    await tester.pumpAndSettle();
    host.editor.current!.execute(.tags);
    panes.value = [first];
    await tester.pumpAndSettle();
    host.editor.current!.execute(.tags);
    panes.value = [pane('replacement')];
    await tester.pumpAndSettle();
    host.editor.current!.execute(.tags);
    expect(calls, ['second', 'first', 'replacement']);
    await tester.pumpWidget(const SizedBox());
    expect(host.editor.current, isNull);
  });

  testWidgets('desktop editor insert, mood, links and status', (tester) async {
    final controller = MoodiaryEditorController();
    InsertItem? inserted;
    controller.insertItem = (item) => inserted = item;
    final diary = Diary.empty(type: .tiptap).copyWith(
      mood: .good,
      weather: const DiaryWeather(icon: '100', text: 'Sunny', temp: '18'),
    );
    final metadata = _PaneMetadata(
      _PaneSession(
        controller,
        diary,
        sessionSavedAt: DateTime(2026, 12, 13, 15, 42),
      ),
    );

    await mount(
      tester,
      ProviderScope(
        overrides: [
          categoryControllerProvider.overrideWith(_StubCategories.new),
          placeControllerProvider.overrideWith(_StubPlaces.new),
          tagsByIdProvider.overrideWith((_) async => const {}),
        ],
        child: _testPane(
          metadata,
          incoming: 2,
          outgoing: 1,
          child: const Text('Body'),
        ),
      ),
    );
    expect(find.byType(MDockedPane), findsOneWidget);
    expect(find.text(l10n.editor.savedAt(time: '15:42')), findsOneWidget);
    expect(find.text(l10n.diary.relatedDiaries), findsOneWidget);
    expect(find.text('Sunny 18°C'), findsOneWidget);
    expect(find.byType(DesktopWritingStats), findsNothing);
    expect(find.text(l10n.diary.wordCount(count: 0)), findsOneWidget);
    await tester.tap(find.text('Sunny 18°C'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.diary.weatherAuto));
    await tester.pumpAndSettle();
    expect(metadata.fetchedWeather, 1);
    await tester.tap(find.text(l10n.diary.addPlace));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.diary.positionAuto));
    await tester.pumpAndSettle();
    expect(metadata.fetchedPosition, 1);
    await tester.tap(find.text('Sunny 18°C'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.text(
        ManualWeather.heavyRain.label(
          tester.element(find.byType(DesktopEditorPane)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(metadata.weatherCode, '307');
    await tester.tap(find.byType(MoodGlyph));
    await tester.pumpAndSettle();
    expect(find.byType(MoodGlyph), findsNWidgets(6));
    expect(find.text(l10n.diary.clearMood), findsOneWidget);
    await tester.tap(find.text(l10n.common.moodGreat));
    await tester.pumpAndSettle();
    expect(metadata.picked, DiaryMood.great);
    await tester.tap(find.text(l10n.editor.toolbar.insert));
    await tester.pumpAndSettle();
    expect(find.text(l10n.editor.toolbar.mediaAndFiles), findsOneWidget);
    await tester.tap(find.text(l10n.editor.toolbar.table));
    await tester.pumpAndSettle();
    expect(inserted, InsertItem.table);
  });

  testWidgets(
    'inline code exclusions and non-conflicting editor hints on macOS',
    (tester) async {
      DesktopToolbarPrefs.save(const [
        ...DesktopToolbarPrefs.textTools,
        ToolbarTool.quote,
        ToolbarTool.codeBlock,
        ToolbarTool.orderedList,
        ToolbarTool.bulletList,
        ToolbarTool.task,
        ToolbarTool.image,
      ]);
      final controller = MoodiaryEditorController();
      final pastedImages = <String>[];
      await mount(
        tester,
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            categoryControllerProvider.overrideWith(_StubCategories.new),
            placeControllerProvider.overrideWith(_StubPlaces.new),
            tagsByIdProvider.overrideWith((_) async => const {}),
          ],
          child: _testPane(
            _PaneMetadata(
              _PaneSession(
                controller,
                Diary.empty(type: .tiptap),
                sessionSavedAt: DateTime(2026),
              ),
            ),
            child: MoodiaryEditor(
              controller: controller,
              onSaveImage: (uri, _) async {
                pastedImages.add(uri);
                return 'image-shot.png';
              },
            ),
          ),
        ),
      );
      await controller.focus();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      MTooltip tip(ToolbarTool tool) =>
          tester.widget(find.byKey(ValueKey(tool)));
      bool enabled(ToolbarTool tool) => (tip(tool).child as MInkWell).enabled;
      void hint(
        MTooltip tooltip,
        LogicalKeyboardKey key, {
        bool shift = false,
        bool alt = false,
      }) {
        final shortcut = tooltip.shortcut! as SingleActivator;
        expect(shortcut.trigger, key);
        expect(shortcut.control, isFalse);
        expect(shortcut.meta, isTrue);
        expect(shortcut.shift, shift);
        expect(shortcut.alt, alt);
      }

      expect(tip(.link).shortcut, isNull);
      expect(tip(.quote).shortcut, isNull);
      hint(tip(.bold), LogicalKeyboardKey.keyB);
      hint(tip(.italic), LogicalKeyboardKey.keyI);
      hint(tip(.underline), LogicalKeyboardKey.keyU);
      hint(tip(.strike), LogicalKeyboardKey.keyS, shift: true);
      hint(tip(.highlight), LogicalKeyboardKey.keyH, shift: true);
      hint(tip(.inlineCode), LogicalKeyboardKey.keyE);
      hint(tip(.orderedList), LogicalKeyboardKey.digit7, shift: true);
      hint(tip(.bulletList), LogicalKeyboardKey.digit8, shift: true);
      hint(tip(.task), LogicalKeyboardKey.digit9, shift: true);
      hint(tip(.image), LogicalKeyboardKey.keyP, shift: true);
      hint(tip(.codeBlock), LogicalKeyboardKey.keyC, alt: true);
      MTooltip byLabel(String label) => tester
          .widgetList<MTooltip>(find.byType(MTooltip))
          .singleWhere((t) => t.message == label);
      hint(byLabel(l10n.editor.toolbar.undo), LogicalKeyboardKey.keyZ);
      hint(
        byLabel(l10n.editor.toolbar.redo),
        LogicalKeyboardKey.keyZ,
        shift: true,
      );
      hint(byLabel(l10n.editor.toolbar.find), LogicalKeyboardKey.keyF);
      await controller.exec(.toggleCode);
      await tester.pump();
      expect(controller.state.value.has(.code), isTrue);
      for (final tool in DesktopToolbarPrefs.textTools) {
        expect(
          enabled(tool),
          tool == ToolbarTool.inlineCode || tool == ToolbarTool.clearFormat,
          reason: tool.name,
        );
      }
      await controller.exec(.toggleCode);
      await tester.pump();
      expect(enabled(.bold), isTrue);
      final input = tester.testTextInput;
      final before = TextEditingValue.fromJSON(input.editingState!);
      final at = before.selection.start;
      input.updateEditingValue(
        TextEditingValue(
          text: before.text.replaceRange(at, at, 'abc'),
          selection: TextSelection(baseOffset: at, extentOffset: at + 3),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(controller.state.value.textSelected, isTrue);
      hint(tip(.link), LogicalKeyboardKey.keyK);
      await controller.exec(.toggleCode);
      await tester.pump();
      expect(controller.state.value.textSelected, isTrue);
      expect(controller.state.value.has(.code), isTrue);
      expect(enabled(.link), isFalse);
      expect(tip(.link).shortcut, isNull);
      await controller.exec(.toggleCode);
      await tester.pump();
      hint(tip(.link), LogicalKeyboardKey.keyK);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      final insert = tester.getCenter(find.text(l10n.editor.toolbar.insert));
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(insert);
      await tester.pump();
      await mouse.down(insert);
      await mouse.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(l10n.editor.toolbar.codeBlock), findsOneWidget);
      String label(ToolbarTool tool) =>
          MKeys.label(tip(tool).shortcut!, platform: TargetPlatform.macOS);
      expect(find.text(label(.image)), findsOneWidget);
      expect(find.text(label(.codeBlock)), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // A dismissed menu must not restore the old range on the next command.
      await tester.tap(find.text(l10n.editor.toolbar.paragraph));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(l10n.editor.heading1), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(controller.state.value.textSelected, isFalse);
      await controller.exec(.toggleBold);
      expect(controller.state.value.textSelected, isFalse);
      const shot = 'data:image/png;base64,AQID';
      const html = BasicMessageChannel<Object?>(
        'dev.flutter.pigeon.moodiary_native.HtmlClipboardApi.read',
        HtmlClipboardApi.pigeonChannelCodec,
      );
      tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler(
        html,
        (_) async => [null],
      );
      const images = BasicMessageChannel<Object?>(
        'dev.flutter.pigeon.moodiary_native.ImageTransferApi.readClipboardImages',
        ImageTransferApi.pigeonChannelCodec,
      );
      tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler(
        images,
        (_) async => [
          [
            TransferredImage(
              bytes: Uint8List.fromList([1, 2, 3]),
              mime: 'image/png',
              name: 'shot.png',
            ),
          ],
        ],
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();
      expect(pastedImages, [shot]);
      await controller.flush();
      await controller.blur();
      await tester.pumpWidget(const SizedBox());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'editor toolbar switches block styles, syncs prefs live and preserves focus across menus',
    (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      Future<void> step() async {
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
      }

      final controller = MoodiaryEditorController();
      final diary = Diary.empty(type: .tiptap);
      await mount(
        tester,
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            categoryControllerProvider.overrideWith(_StubCategories.new),
            placeControllerProvider.overrideWith(_StubPlaces.new),
            tagsByIdProvider.overrideWith((_) async => const {}),
            filePickerProvider.overrideWithValue(_CancelledImagePicker()),
          ],
          child: _testPane(
            _PaneMetadata(
              _PaneSession(controller, diary, sessionSavedAt: DateTime(2026)),
            ),
            child: EditorBody(
              type: .tiptap,
              initialContent: diary.content,
              editorController: controller,
              onChanged: (_, _) {},
              showBottomToolbar: false,
              compactHeader: true,
            ),
          ),
        ),
      );
      await controller.focus();
      await step();
      expect(controller.focusTarget.value, EditorFocusTarget.editor);

      await tester.tap(find.text(l10n.editor.toolbar.paragraph));
      await step();
      await tester.tap(find.text(l10n.editor.heading1));
      await step();
      expect(controller.state.value.block.headingLevel, 1);
      expect(find.text('H1'), findsOneWidget);

      await tester.tap(find.text('H1'));
      await step();
      await tester.tap(find.text(l10n.editor.heading1));
      await step();
      expect(controller.state.value.block.headingLevel, 1);

      await tester.tap(find.text('H1'));
      await step();
      await tester.tap(find.text(l10n.editor.heading3));
      await step();
      expect(controller.state.value.block.headingLevel, 3);
      expect(find.text('H3'), findsOneWidget);

      await tester.tap(find.text('H3'));
      await step();
      await tester.tap(find.text(l10n.editor.toolbar.paragraph));
      await step();
      expect(controller.state.value.block.headingLevel, isNull);

      expect(find.byIcon(LucideIcons.squareCode), findsNothing);
      DesktopToolbarPrefs.save(const [ToolbarTool.codeBlock]);
      await step();
      expect(find.byIcon(LucideIcons.squareCode), findsOneWidget);
      expect(find.text('B'), findsNothing);

      await tester.tap(find.text(l10n.editor.toolbar.insert));
      await step();
      await tester.tap(find.text(l10n.editor.toolbar.image));
      await step();
      expect(controller.focusTarget.value, EditorFocusTarget.editor);

      await controller.blur();
      await step();
      expect(controller.focusTarget.value, EditorFocusTarget.none);
      await tester.tap(find.text(l10n.editor.toolbar.insert));
      await step();
      await tester.tap(find.text(l10n.editor.toolbar.image));
      await step();
      expect(controller.focusTarget.value, EditorFocusTarget.none);

      DesktopToolbarPrefs.save(DesktopToolbarPrefs.allTools);
      tester.view.physicalSize = const Size(760, 800);
      await step();
      await controller.focus();
      await step();
      expect(controller.focusTarget.value, EditorFocusTarget.editor);
      expect(find.text(l10n.diary.wordCount(count: 0)), findsOneWidget);

      await tester.tap(find.byIcon(LucideIcons.ellipsis));
      await step();
      expect(find.text(l10n.diary.wordCount(count: 0)), findsOneWidget);
      await tester.tap(find.text(l10n.editor.toolbar.find));
      await step();
      expect(controller.searchOpen.value, isTrue);
      await controller.closeSearch();
      await step();
      expect(controller.focusTarget.value, EditorFocusTarget.editor);

      await controller.flush();
      await controller.blur();
      await step();
    },
  );

  testWidgets(
    'settings has independent routes and flat privacy lock controls',
    (tester) async {
      installTestPinCrypto();
      await AppLockPin.set('1234');
      await mount(tester, const DesktopSettingsView());
      expect(find.text(l10n.app.appLanguage), findsOneWidget);
      await tester.tap(find.text(l10n.app.settingsAppearance));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.app.accentTitle));
      await tester.pumpAndSettle();
      expect(find.byType(DesktopAccentSettingsPage), findsOneWidget);

      await tester.tap(find.text(l10n.app.settingsDiaryAndEditor));
      await tester.pumpAndSettle();
      expect(find.byType(DesktopDiarySettingsPage), findsOneWidget);
      expect(find.byType(DesktopAccentSettingsPage), findsNothing);

      await tester.tap(find.text(l10n.app.settingsPrivacyAndLock));
      await tester.pumpAndSettle();
      expect(find.text(l10n.lock.sectionAppLock), findsOneWidget);
      expect(find.text(l10n.lock.enableTitle), findsOneWidget);
      expect(find.text(l10n.lock.idleLock), findsOneWidget);
      expect(find.text(l10n.lock.onSleepTitle), findsOneWidget);

      await tester.tap(find.text(l10n.lock.idleMinutes(count: 5)));
      await tester.pumpAndSettle();
      expect(find.text(l10n.lock.idleMinutes(count: 1)), findsOneWidget);
      expect(find.text(l10n.lock.idleMinutes(count: 15)), findsOneWidget);
      expect(find.text(l10n.lock.idleMinutes(count: 30)), findsOneWidget);
      await tester.tap(find.text(l10n.lock.idleMinutes(count: 15)));
      await tester.pumpAndSettle();
      expect(MoodiaryKVs.desktopLockMinutes.get(), 15);

      expect(MoodiaryKVs.desktopLockOnSleep.get(), isTrue);
      await tester.tap(find.text(l10n.lock.onSleepTitle));
      await tester.pumpAndSettle();
      expect(MoodiaryKVs.desktopLockOnSleep.get(), isFalse);
    },
  );

  testWidgets(
    'DesktopLockView gates Touch ID on live availability, rejects wrong PIN and unlocks',
    (tester) async {
      installTestPinCrypto();
      await AppLockPin.set('1234');
      MoodiaryKVs.supportBiometrics.set(true);
      final bioTitle = l10n.lock.touchIdTitle;
      var unlocked = false;
      var bioCalled = false;
      await mount(
        tester,
        DesktopLockView(
          reason: l10n.lock.reasonIdle(minutes: 5),
          canCheckBiometrics: () async => false,
          onBiometric: () async {
            bioCalled = true;
            return true;
          },
          onVerified: () => unlocked = true,
        ),
      );
      expect(find.text(bioTitle), findsNothing);
      expect(bioCalled, isFalse);

      await mount(
        tester,
        DesktopLockView(
          reason: l10n.lock.reasonIdle(minutes: 5),
          biometricAvailable: true,
          autoPromptBiometric: false,
          onBiometric: () async {
            bioCalled = true;
            return false;
          },
          onVerified: () => unlocked = true,
        ),
      );

      expect(find.text(l10n.lock.lockedTitle), findsOneWidget);
      expect(find.text(l10n.lock.reasonIdle(minutes: 5)), findsOneWidget);
      expect(find.byType(MPinField), findsOneWidget);
      expect(find.text(bioTitle), findsOneWidget);

      await tester.tap(find.text(bioTitle));
      await tester.pump();
      expect(bioCalled, isTrue);

      await tester.enterText(find.byType(EditableText), '0000');
      await tester.pumpAndSettle();
      expect(unlocked, isFalse);
      expect(find.text(l10n.lock.attemptsLeft(count: 4)), findsOneWidget);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        isEmpty,
      );

      await tester.enterText(find.byType(EditableText), '1234');
      await tester.pumpAndSettle();
      expect(unlocked, isTrue);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'Touch ID ignores repeat taps and a result arriving during lockout',
    (tester) async {
      installTestPinCrypto();
      await AppLockPin.set('1234');
      MoodiaryKVs.supportBiometrics.set(true);
      for (var i = 1; i < AppLockPin.maxAttempts; i++) {
        await AppLockPin.attempt('0000');
      }
      final prompt = Completer<bool>();
      var calls = 0, unlocks = 0;
      await mount(
        tester,
        DesktopLockView(
          reason: 'idle',
          biometricAvailable: true,
          autoPromptBiometric: false,
          onBiometric: () {
            calls++;
            return prompt.future;
          },
          onVerified: () => unlocks++,
        ),
      );
      final button = find.text(l10n.lock.touchIdTitle);
      await tester.tap(button);
      await tester.tap(button);
      await tester.pump();
      expect(calls, 1);
      await tester.enterText(find.byType(EditableText), '0000');
      await tester.pumpAndSettle();
      expect(button, findsNothing);
      prompt.complete(true);
      await tester.pump();
      expect(unlocks, 0);
      expect(AppLockPin.lockoutLeft(), greaterThan(Duration.zero));
      await tester.pumpWidget(const SizedBox());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'idle lock honors pre-existing external lock, resets on input and ignores window focus changes',
    (tester) async {
      final locked = ValueNotifier<bool>(false);
      addTearDown(locked.dispose);
      Duration? timeout;
      late StateSetter update;
      await mount(
        tester,
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return DesktopIdleLock(
              timeout: timeout,
              lockedNotifier: locked,
              onLockedChanged: (value) => locked.value = value,
              child: const Center(child: Text('private')),
            );
          },
        ),
      );
      expect(find.text('private'), findsOneWidget);
      locked.value = true;
      update(() => timeout = const Duration(minutes: 5));
      await tester.pump();
      expect(find.text('private'), findsNothing);
      expect(find.byType(DesktopLockView), findsOneWidget);

      tester.widget<DesktopLockView>(find.byType(DesktopLockView)).onVerified();
      await tester.pump();
      expect(find.text('private'), findsOneWidget);

      await tester.pump(const Duration(minutes: 4));
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(minutes: 2));
      expect(find.text('private'), findsOneWidget);

      await tester.tapAt(const Offset(30, 30));
      await tester.pump(const Duration(minutes: 4));
      expect(find.byType(DesktopLockView), findsNothing);
      await tester.pump(const Duration(minutes: 1));
      expect(find.text('private'), findsNothing);
      expect(find.byType(DesktopLockView), findsOneWidget);
      expect(find.byType(MPinField), findsOneWidget);
      tester.widget<DesktopLockView>(find.byType(DesktopLockView)).onVerified();
      await tester.pump();
      expect(find.text('private'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('empty workspace hides window search and details toggle', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(tester.view.reset);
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
          diaryControllerProvider().overrideWith(_EmptyDiaryList.new),
          categoryControllerProvider.overrideWith(_StubCategories.new),
          placeControllerProvider.overrideWith(_StubPlaces.new),
          tagsByIdProvider.overrideWith((_) async => const {}),
          dashboardControllerProvider.overrideWith(_StubDashboard.new),
          categoryDiaryCountsProvider.overrideWith(
            (_) async => (byCategory: const <String, int>{}, total: 0),
          ),
          syncBackendReadyProvider.overrideWith((_) async => false),
        ],
        child: TranslationProvider(
          child: MuiTestApp.router(
            routerConfig: router,
            builder: (_, child) => MuiTheme(
              data: buildMuiTheme(
                brightness: .light,
                density: const MuiDensity.pointer(),
              ),
              child: DesktopWorkspace(router: router, child: child!),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DesktopEmptyState), findsOneWidget);
    expect(find.byType(DesktopSyncStatusButton), findsOneWidget);
    expect(find.byType(MField), findsNothing);
    expect(find.byIcon(LucideIcons.panelRight), findsNothing);
    expect(find.widgetWithIcon(MIconButton, LucideIcons.plus), findsNothing);
    expect(find.text(l10n.app.homePageAddDiaryButton), findsOneWidget);
    expect(find.text(l10n.export.dropHint), findsOneWidget);
    final welcome = find.byType(DesktopEmptyState);
    expect(
      find.descendant(of: welcome, matching: find.byType(MListDivider)),
      findsNWidgets(3),
    );
    dispatchFileDrop(tester.getCenter(welcome), ['diaries.zip']);
    await tester.pumpAndSettle();
    expect(find.text(l10n.export.restoreConfirmMessage), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    dispatchFileDrop(tester.getCenter(welcome), ['entry.md']);
    await tester.pumpAndSettle();
    expect(find.byType(DesktopSettingsView), findsOneWidget);
    expect(find.text(l10n.export.dropMarkdown), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(DesktopSettingsView), findsOneWidget);
    expect(find.text(l10n.export.importMarkdown), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('native drops reach only exposed targets', (tester) async {
    final files = <String>[];
    await mount(
      tester,
      FileDropRegion(onFiles: files.addAll, child: const SizedBox.expand()),
    );
    desktopWindow.filesDropped(100, 100, ['first']);
    final context = tester.element(find.byType(FileDropRegion));
    unawaited(
      MSheet.show<void>(context, builder: (_) => const SizedBox(height: 100)),
    );
    await tester.pumpAndSettle();
    desktopWindow.filesDropped(100, 100, ['covered']);
    expect(files, ['first']);
  });

  Future<void> mountWorkspace(
    WidgetTester tester, {
    Brightness brightness = .light,
    double contrast = 0,
    bool configured = false,
    bool online = true,
    Future<bool>? readiness,
    DateTime? nextPoll,
    Tag? sampleTag,
    MoodiaryDatabase? database,
    SemanticSearch? semantic,
    DiaryRepository? diaryRepository,
    TagRepository? delayedTags,
    Future<bool>? pendingRestore,
    ExportService? exportService,
    IBackupArchive? restore,
    DiaryShareHandler? share,
    DesktopTrayBackend? trayBackend,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(tester.view.reset);
    installTestPinCrypto();
    await AppLockPin.set('1234');
    addTearDown(() => desktopWindow.setLocked(false));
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
          recycleBinDiariesProvider.overrideWith(() => _Bin(pendingRestore)),
          if (semantic == null)
            diarySearchControllerProvider.overrideWith(_Search.new)
          else
            semanticSearchProvider.overrideWithValue(semantic),
          if (database != null)
            moodiaryDatabaseProvider.overrideWithValue(database)
          else ...[
            tagCatalogProvider.overrideWith(
              (_) async => (
                byId: <String, Tag>{},
                usage: <TagUsage>[(name: 'Sample', count: 3, lastUsed: null)],
              ),
            ),
            placeFootprintsProvider.overrideWith((_) async => const {}),
            diaryControllerProvider().overrideWith(_PopulatedDiaryList.new),
            if (sampleTag != null) ...[
              diaryControllerProvider(
                tagName: sampleTag.name,
                sortOverride: .timeDesc,
              ).overrideWith(_PopulatedDiaryList.new),
              diaryControllerProvider(tagName: sampleTag.name)
                  .overrideWith(_PopulatedDiaryList.new),
            ],
            diaryControllerProvider(uncategorized: true)
                .overrideWith(_EmptyDiaryList.new),
            diaryRepositoryProvider.overrideWithValue(_WorkspaceRepository()),
            tombstoneRepositoryProvider.overrideWithValue(
              _WorkspaceTombstones(),
            ),
            categoryControllerProvider.overrideWith(_StubCategories.new),
            placeControllerProvider.overrideWith(_StubPlaces.new),
            tagsByIdProvider.overrideWith(
              (_) async =>
                  sampleTag == null ? const {} : {sampleTag.id: sampleTag},
            ),
            categoryDiaryCountsProvider.overrideWith(
              (_) async => (byCategory: const <String, int>{}, total: 1),
            ),
          ],
          if (exportService != null)
            exportServiceProvider.overrideWithValue(exportService),
          if (diaryRepository != null)
            diaryRepositoryProvider.overrideWithValue(diaryRepository),
          if (delayedTags != null)
            tagRepositoryProvider.overrideWithValue(delayedTags),
          if (share != null) diaryShareHandlerProvider.overrideWithValue(share),
          if (restore != null) backupArchiveProvider.overrideWithValue(restore),
          filePickerProvider.overrideWithValue(
            restore == null
                ? NativeFilePicker(onImagesSkipped: (_) {})
                : _RestorePicker(),
          ),
          httpClientProvider.overrideWithValue(_FakeHttp()),
          secretKvProvider(MoodiarySecureKVs.qweatherKey)
              .overrideWithValue(const AsyncData(null)),
          dashboardControllerProvider.overrideWith(_StubDashboard.new),
          syncBackendReadyProvider.overrideWith(
            (_) => readiness ?? Future.value(configured),
          ),
          syncControllerProvider.overrideWith(_TestSync.new),
          syncOnlineCheckProvider.overrideWithValue(() async => true),
          syncNetworkConnectedProvider.overrideWith(
            (_) => Stream.value(online),
          ),
          autoSyncNextPollAtProvider.overrideWithValue(nextPoll),
        ],
        child: TranslationProvider(
          child: MuiApp.router(
            theme: buildMuiTheme(
              brightness: brightness,
              contrastLevel: contrast,
              density: const MuiDensity.pointer(),
            ),
            routerConfig: router,
            builder: (_, child) => DesktopWorkspace(
              router: router,
              trayBackend: trayBackend,
              child: child!,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DesktopSyncStatusButton), findsOneWidget);
    expect(find.byType(DesktopDiaryPanes), findsOneWidget);
    expect(find.byType(DesktopNoSelectionView), findsOneWidget);

    final detailsButton = tester.widget<MIconButton>(
      find.ancestor(
        of: find.byIcon(LucideIcons.panelRight),
        matching: find.byType(MIconButton),
      ),
    );
    expect(detailsButton.tone, MIconButtonTone.plain);
  }

  testWidgets('narrow drawers preserve list, selection and dock preferences', (
    tester,
  ) async {
    await mountWorkspace(tester);
    tester.view.physicalSize = const Size(880, 600);
    await tester.pumpAndSettle();
    Future<void> toggle(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
    }

    expect(
      tester
          .widget<MWindowBarStatusButton>(find.byType(MWindowBarStatusButton))
          .iconOnly,
      isTrue,
    );
    await tester.tap(find.byIcon(LucideIcons.panelLeft));
    await tester.pumpAndSettle();
    expect(find.text(l10n.desktop.organize), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text(l10n.desktop.organize), findsNothing);
    await toggle(LogicalKeyboardKey.keyB);
    expect(find.text(l10n.desktop.organize), findsOneWidget);
    await tester.tap(find.text(l10n.diary.diaries).hitTestable());
    await tester.pumpAndSettle();
    expect(find.text(l10n.desktop.organize), findsNothing);
    await tester.tap(find.byType(DesktopDiaryTile).first);
    await tester.pumpAndSettle();
    final editor = find.byType(DesktopEditorPane);
    expect(find.text(l10n.common.details), findsWidgets);
    final before = tester.getRect(editor);
    await toggle(LogicalKeyboardKey.keyI);
    final inspector = find.descendant(
      of: editor,
      matching: find.byIcon(LucideIcons.x),
    );
    expect(inspector, findsOneWidget);
    expect(find.text(l10n.diary.relatedDiaries), findsNWidgets(2));
    expect(tester.getRect(editor), before);
    expect(find.byType(DesktopDiaryTile), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(inspector, findsNothing);
    expect(MoodiaryKVs.desktopMetadataVisible.get(), isTrue);
    await tester.tap(find.text(l10n.common.details));
    await tester.pumpAndSettle();
    expect(inspector, findsOneWidget);
    await tester.tapAt(const Offset(390, 300));
    await tester.pumpAndSettle();
    expect(inspector, findsNothing);
    await tester.tap(find.byIcon(LucideIcons.panelLeftClose));
    await tester.pumpAndSettle();
    expect(find.byType(DesktopDiaryTile), findsNothing);
    await tester.tap(
      find
          .descendant(
            of: editor,
            matching: find.byIcon(LucideIcons.panelLeftOpen),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.byType(DesktopDiaryTile), findsOneWidget);
    tester.view.physicalSize = const Size(1440, 900);
    await tester.pumpAndSettle();
    expect(find.text(l10n.diary.relatedDiaries), findsNWidgets(2));
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets(
    'native hover changes targets and import works over an open editor',
    (tester) async {
      await mountWorkspace(tester);
      await tester.tap(find.byType(DesktopDiaryTile).first);
      await tester.pumpAndSettle();
      final at = tester.getCenter(find.byType(DesktopEditorPane));
      const media = ['photo.HEIC', 'sound.m4a', 'notes.pdf'];
      desktopWindow.dragEntered(at.dx, at.dy, media);
      await tester.pump();
      expect(find.text(l10n.editor.dropInsert(count: 3)), findsOneWidget);
      expect(find.text('notes.pdf'), findsOneWidget);
      desktopWindow.dragUpdated(150, 150, media);
      await tester.pump();
      expect(find.text(l10n.export.dropToEditor), findsOneWidget);
      expect(find.byType(MDropZone), findsNothing);
      desktopWindow.dragExited();
      final controller = tester
          .widget<DesktopEditorPane>(find.byType(DesktopEditorPane))
          .controller;
      final insert = controller.insertFile;
      final inserted = <(InsertItem, String)>[];
      controller.insertFile = (kind, path) async {
        inserted.add((kind, path));
        return true;
      };
      desktopWindow.filesDropped(at.dx, at.dy, [
        'one.M4A',
        'two.MOV',
        'three.pdf',
      ]);
      await tester.pump();
      expect(inserted, [
        (InsertItem.audio, 'one.M4A'),
        (InsertItem.video, 'two.MOV'),
        (InsertItem.attachment, 'three.pdf'),
      ]);
      controller.insertFile = insert;
      const md = ['one.md', 'two.MD'];
      desktopWindow.dragEntered(at.dx, at.dy, md);
      await tester.pump();
      expect(
        find.text(l10n.export.dropMarkdownCount(count: 2)),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      desktopWindow.dragUpdated(at.dx, at.dy, md);
      await tester.pump();
      expect(find.byType(MDropZone), findsNothing);
      desktopWindow.dragExited();
      desktopWindow.dragEntered(at.dx, at.dy, ['backup.zip']);
      await tester.pump();
      expect(find.text(l10n.export.dropRestore), findsOneWidget);
      // Settling a blinking editor caret advances the fake clock to idle lock.
      Future<void> animate() async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump();
      }

      desktopWindow.filesDropped(at.dx, at.dy, ['backup.zip']);
      await animate();
      expect(find.text(l10n.export.restoreConfirmMessage), findsOneWidget);
      expect(find.byType(MDropZone), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await animate();
      expect(find.text(l10n.export.restoreConfirmMessage), findsNothing);
      desktopWindow.filesDropped(at.dx, at.dy, md);
      await animate();
      expect(
        tester
            .widget<DesktopSettingsView>(find.byType(DesktopSettingsView))
            .params,
        const ImportMarkdownRoute(filePaths: md).params,
      );
    },
  );

  group('organizer workspace', () {
    final platforms = TargetPlatformVariant.only(TargetPlatform.macOS);
    late MoodiaryDatabase db;
    late DiaryRepository repo;
    late PlaceRepository places;
    late TagRepository tags;
    late DesktopNavigation nav;
    late ProviderContainer container;
    setUp(() async {
      db = MoodiaryDatabase.forTesting(
        NativeDatabase.memory(
          setup: (raw) => raw.execute('PRAGMA foreign_keys = ON'),
        ),
      );
      addTearDown(db.close);
      repo = DiaryRepository(db);
      places = PlaceRepository(db, repo);
      tags = TagRepository(db);
      addTearDown(repo.dispose);
      addTearDown(places.dispose);
      addTearDown(tags.dispose);
      await repo.insertADiary(_entry('Outside'), index: .skip);
    });
    testWidgets(
      'semantic results join the preview and carry over to the page',
      (tester) async {
        final semantic = _Semantic();
        await repo.insertDiaries([
          _entry('Orchard keyword'),
          Diary.empty(type: .tiptap).copyWith(
            id: 'similar',
            content: TiptapContent.wrapPlainText(
              'Opening line\nApple trees in bloom',
            ),
          ),
        ]);
        await mountWorkspace(tester, database: db, semantic: semantic);
        await tester.tap(find.byType(MField));
        await tester.enterText(find.byType(EditableText), 'Orchard');
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump();
        expect(find.text(l10n.diary.semanticMatches), findsOneWidget);
        final keyword = tester.getRect(find.text(l10n.diary.keywordMatches));
        semantic.ready.complete();
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(MPopover),
            matching: find.text('Apple trees in bloom', findRichText: true),
          ),
          findsOneWidget,
        );
        expect(tester.getRect(find.text(l10n.diary.keywordMatches)), keyword);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();
        final tile = find.descendant(
          of: find.byType(DesktopSearchPage),
          matching: find.byType(DesktopDiaryTile),
        );
        expect(tile, findsNWidgets(2));
        expect(semantic.calls, 1);
        expect(
          tester.getRect(find.text(l10n.diary.semanticMatches)).top,
          inExclusiveRange(
            tester.getRect(tile.first).top,
            tester.getRect(tile.last).top,
          ),
        );
        await tester.pumpWidget(const SizedBox());
      },
    );

    Future<void> addPlace(String id, [String? name]) => places.insertAPlace(
      Place(
        id: id,
        name: name ?? id,
        latitude: 36,
        longitude: 120,
        lastModified: DateTime.utc(2026),
      ),
    );
    Future<void> start(WidgetTester tester) async {
      await mountWorkspace(tester, database: db);
      final context = tester.element(find.byType(DesktopShell));
      nav = DesktopScope.of(context);
      container = ProviderScope.containerOf(context, listen: false);
    }

    Future<void> section(WidgetTester tester, DesktopSection value) async {
      nav.select(value);
      await tester.pumpAndSettle();
    }

    Future<void> showPlace(WidgetTester tester) async {
      await tester.tap(find.text(l10n.diary.showInDiaries));
      await tester.pumpAndSettle();
    }

    void type(WidgetTester tester, String text) {
      tester
          .widget<MoodiaryEditor>(find.byType(MoodiaryEditor))
          .onChangedWithText!(_entry(text).content, text);
    }

    Map<Object?, Object?> Function(int, String) captureMenus(
      WidgetTester tester,
    ) {
      final messenger = tester.binding.defaultBinaryMessenger;
      List<dynamic> menus = [];
      messenger.setMockMethodCallHandler(SystemChannels.menu, (call) async {
        if (call.method == 'Menu.setMenus') {
          menus = (call.arguments as Map)['0'] as List;
        }
        return null;
      });
      return (index, label) => ((menus[index] as Map)['children'] as List)
          .cast<Map<Object?, Object?>>()
          .singleWhere((item) => item['label'] == label);
    }

    Future<void> chord(
      WidgetTester tester,
      LogicalKeyboardKey key, {
      bool shift = false,
    }) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(key);
      if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
    }

    testWidgets('cancel and quit waits for a paused diary export to clean up', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('diary-quit');
      addTearDown(() => dir.deleteSync(recursive: true));
      final target = File.fromUri(dir.uri.resolve('prior.png'))
        ..writeAsStringSync('original');
      const panel = BasicMessageChannel<Object?>(
        'dev.flutter.pigeon.moodiary_native.FileStagingApi.showSavePanel',
        FileStagingApi.pigeonChannelCodec,
      );
      tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler(
        panel,
        (_) async => [target.path],
      );
      const mac = BasicMessageChannel<Object?>(
        'dev.flutter.pigeon.moodiary_native.FileStagingApi.replacementDirectory',
        FileStagingApi.pigeonChannelCodec,
      );
      tester.binding.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            mac,
            (_) async => [dir.createTempSync().path],
          );
      final categories = CategoryRepository(db);
      addTearDown(categories.dispose);
      final service = _DelayedExport(repo, categories, tags, places);
      await mountWorkspace(tester, database: db, exportService: service);
      final context = tester.element(find.byType(DesktopDiaryPanes));
      final barrier = desktopWindow.exitBarrier;
      final oldKey = barrier.navigatorKey;
      barrier.navigatorKey =
          Navigator.of(context, rootNavigator: true).widget.key!
              as GlobalKey<NavigatorState>;
      addTearDown(() {
        barrier.navigatorKey = oldKey;
        barrier.blocked.value = false;
      });
      final source = _PausedExportSource();
      unawaited(
        exportDesktopDiaries(
          context,
          {'Outside'},
          registry: (tester.element(
            find.byType(DesktopDiaryPanes),
          ) as WidgetRef).read(openDiaryRegistryProvider),
          canDeliver: desktopWindow.canDeliver,
          saveFile: (_, name, guard) =>
              saveDiaryExport(source, name, canDeliver: guard),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(MPinField),
          matching: find.byType(EditableText),
        ),
        '1234',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.export.saveFile));
      service.pending.complete(
        const ExportOutcome(path: 'entry.png', diaryCount: 1),
      );
      Future<void> waitFor(bool Function() ready) async {
        for (var i = 0; i < 100 && !ready(); i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(ready(), isTrue);
      }

      await waitFor(() => source.paused);
      expect(
        dir
            .listSync()
            .whereType<Directory>()
            .single
            .listSync()
            .whereType<File>()
            .single
            .lengthSync(),
        3,
      );
      ExitDecision? decision;
      unawaited(
        barrier.request().then((value) {
          decision = value;
        }),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text(l10n.desktop.cancelQuit));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(barrier.blocked.value, isTrue);
      expect(decision, isNull);
      source.resume.complete();
      await waitFor(() => decision != null);
      expect(decision, ExitDecision.discard);
      expect(source.closed, isTrue);
      expect(target.readAsStringSync(), 'original');
      expect(dir.listSync(), hasLength(1));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
      'locking while the diary save panel is open cancels publication',
      (tester) async {
        final dir = Directory.systemTemp.createTempSync('diary-panel');
        addTearDown(() => dir.deleteSync(recursive: true));
        final source = File.fromUri(dir.uri.resolve('entry.png'))
          ..writeAsStringSync('private');
        final target = File.fromUri(dir.uri.resolve('prior.png'))
          ..writeAsStringSync('original');
        const panel = BasicMessageChannel<Object?>(
          'dev.flutter.pigeon.moodiary_native.FileStagingApi.showSavePanel',
          FileStagingApi.pigeonChannelCodec,
        );
        final result = Completer<String?>();
        Object? suggestion;
        tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler(
          panel,
          (msg) async {
            suggestion = msg;
            return [await result.future];
          },
        );
        final categories = CategoryRepository(db);
        addTearDown(categories.dispose);
        final service = _DelayedExport(repo, categories, tags, places);
        await mountWorkspace(tester, database: db, exportService: service);
        unawaited(
          exportDesktopDiaries(
            tester.element(find.byType(DesktopDiaryPanes)),
            {'Outside'},
            registry: (tester.element(
              find.byType(DesktopDiaryPanes),
            ) as WidgetRef).read(openDiaryRegistryProvider),
            canDeliver: desktopWindow.canDeliver,
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.descendant(
            of: find.byType(MPinField),
            matching: find.byType(EditableText),
          ),
          '1234',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(l10n.export.saveFile));
        service.pending.complete(
          ExportOutcome(path: source.path, diaryCount: 1),
        );
        await tester.pump();
        expect(suggestion, ['entry.png']);
        desktopWindow.setLocked(true, fromSleep: true);
        await tester.pump();
        expect(find.byType(DesktopLockView), findsOneWidget);
        result.complete(target.path);
        await tester.pump();
        desktopWindow.setLocked(false);
        await tester.pumpAndSettle();
        expect(target.readAsStringSync(), 'original');
        expect(dir.listSync(), hasLength(2));
        expect(find.text(l10n.diary.saved), findsNothing);
        await tester.pumpWidget(const SizedBox());
      },
    );

    for (final copy in [true, false]) {
      testWidgets(
        'completed export cannot deliver through the lock screen, copy $copy',
        (tester) async {
          final categories = CategoryRepository(db);
          addTearDown(categories.dispose);
          final service = _DelayedExport(repo, categories, tags, places);
          await mountWorkspace(tester, database: db, exportService: service);
          var delivered = false;
          const channel = BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.moodiary_native.ImageTransferApi.writeClipboardImage',
            ImageTransferApi.pigeonChannelCodec,
          );
          tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler(
            channel,
            (_) async => [delivered = true],
          );
          unawaited(
            exportDesktopDiaries(
              tester.element(find.byType(DesktopDiaryPanes)),
              {'Outside'},
              registry: (tester.element(
                find.byType(DesktopDiaryPanes),
              ) as WidgetRef).read(openDiaryRegistryProvider),
              canDeliver: desktopWindow.canDeliver,
              saveFile: (_, _, _) async => delivered = true,
            ),
          );
          await tester.pumpAndSettle();
          await tester.enterText(
            find.descendant(
              of: find.byType(MPinField),
              matching: find.byType(EditableText),
            ),
            '1234',
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.text(copy ? l10n.media.copyImage : l10n.export.saveFile),
          );
          await tester.pump();
          expect(service.started, isTrue);
          final sheet = tester.element(find.byType(DesktopDiaryExportSheet));
          if (copy) {
            desktopWindow.setLocked(true, fromSleep: true);
          } else {
            final timeout = tester
                .widget<DesktopIdleLock>(find.byType(DesktopIdleLock))
                .timeout!;
            await tester.pump(timeout);
          }
          await tester.pump();
          expect(desktopWindow.locked.value, isTrue);
          expect(find.byType(DesktopLockView), findsOneWidget);
          expect(sheet.mounted, isTrue);
          service.pending.complete(
            const ExportOutcome(path: 'private.png', diaryCount: 1),
          );
          await tester.pump();
          desktopWindow.setLocked(false);
          await tester.pumpAndSettle();
          expect(find.byType(DesktopDiaryExportSheet), findsOneWidget);
          expect(delivered, isFalse);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }

    testWidgets(
      'editor deletion chord edits text without recycling the diary',
      (tester) async {
        final menuItem = captureMenus(tester);
        await start(tester);
        nav.open('Outside');
        await tester.pumpAndSettle();
        final editor = tester
            .widget<EditorBody>(find.byType(EditorBody))
            .editorController!;
        await editor.focus();
        await tester.pump();
        final recycle = menuItem(4, l10n.diary.recycleDiary);
        expect(recycle['enabled'], isTrue);
        expect(recycle['shortcutTrigger'], isNull);
        expect(recycle['shortcutCharacter'], isNull);
        await chord(tester, LogicalKeyboardKey.arrowDown);
        await chord(tester, LogicalKeyboardKey.backspace);
        expect(find.byType(EditorBody), findsOneWidget);
        expect(
          await container.read(openDiaryRegistryProvider).flushPendingEdits(),
          isTrue,
        );
        final saved = (await repo.getDiaryByBusinessId('Outside'))!;
        expect(saved.show, isTrue);
        expect(saved.contentText, isEmpty);
        await tester.pumpWidget(const SizedBox());
      },
      variant: platforms,
    );

    testWidgets(
      'settings confirmation isolates keyboard and native menu commands',
      (tester) async {
        final menuItem = captureMenus(tester);
        await start(tester);
        DesktopScope.hostOf(tester.element(find.byType(DesktopShell)))
            .settings(PrivacyRoute.path);
        await tester.pumpAndSettle();
        final settings = find.byType(DesktopSettingsView);
        String? path() =>
            tester.widget<DesktopSettingsView>(settings).request?.path;
        final confirmation = MAlert.confirm(
          tester.element(settings),
          title: 'Confirm change',
        );
        await tester.pumpAndSettle();
        await chord(tester, LogicalKeyboardKey.keyE, shift: true);
        expect(path(), PrivacyRoute.path);
        final item = menuItem(1, l10n.export.pageTitle);
        expect(item['shortcutTrigger'], LogicalKeyboardKey.keyE.keyId);
        await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          SystemChannels.menu.name,
          SystemChannels.menu.codec.encodeMethodCall(
            MethodCall('Menu.selectedCallback', item['id']),
          ),
          null,
        );
        await tester.pumpAndSettle();
        expect(path(), PrivacyRoute.path);
        expect(find.text('Confirm change'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(await confirmation, isFalse);
        await chord(tester, LogicalKeyboardKey.keyE, shift: true);
        expect(path(), ExportRoute.path);
        await tester.pumpWidget(const SizedBox());
      },
      variant: platforms,
    );

    for (final duringFlush in [true, false]) {
      testWidgets(
        'editor copy stops on sleep lock during ${duringFlush ? "flush" : "read"}',
        (tester) async {
          final paused = _PausedDiaries(db);
          addTearDown(paused.dispose);
          await mountWorkspace(tester, database: db, diaryRepository: paused);
          final context = tester.element(find.byType(DesktopShell));
          final navigation = DesktopScope.of(context);
          final scope = ProviderScope.containerOf(context, listen: false);
          navigation.open('Outside');
          await tester.pumpAndSettle();
          final calls = <String>[];
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            (call) async {
              if (call.method == 'Clipboard.setData') {
                calls.add((call.arguments as Map)['text'] as String);
              }
              return null;
            },
          );
          DesktopScope.hostOf(context).editor.current!.execute(.copy);
          await tester.pump();
          expect(calls.single.trim(), 'Outside');
          calls.clear();
          final pause = Completer<void>();
          var reads = 0;
          var flushes = 0;
          paused.beforeRead = () async {
            reads++;
            if (!duringFlush) await pause.future;
          };
          final unregister = scope
              .read(openDiaryRegistryProvider)
              .registerFlush(() async {
                flushes++;
                if (duringFlush) await pause.future;
                return true;
              });
          DesktopScope.hostOf(context).editor.current!.execute(.copy);
          await tester.pump();
          expect(flushes, 1);
          expect(reads, duringFlush ? 0 : 1);
          desktopWindow.setLocked(true, fromSleep: true);
          await tester.pump();
          expect(find.byType(DesktopLockView), findsOneWidget);
          pause.complete();
          await tester.pump();
          expect(reads, duringFlush ? 0 : 1);
          expect(calls, isEmpty);
          unregister();
          await tester.pumpWidget(const SizedBox());
        },
      );
    }

    Future<_PausedDiaries> selectForRecycle(WidgetTester tester) async {
      final paused = _PausedDiaries(db);
      addTearDown(paused.dispose);
      await repo.insertADiary(_entry('Second'), index: .skip);
      await mountWorkspace(tester, database: db, diaryRepository: paused);
      await tester.tap(find.byIcon(LucideIcons.listChecks));
      await tester.pumpAndSettle();
      await chord(tester, LogicalKeyboardKey.keyA);
      await tester.pumpAndSettle();
      return paused;
    }

    testWidgets(
      'quit waits for keyboard recycling to finish the second visibility update',
      (tester) async {
        final paused = await selectForRecycle(tester);
        final pause = Completer<void>();
        var writes = 0;
        paused.beforeWrite = () async {
          if (++writes == 2) await pause.future;
        };
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pump();
        expect(writes, 2);
        final barrier = desktopWindow.exitBarrier;
        addTearDown(() => barrier.blocked.value = false);
        ExitDecision? decision;
        unawaited(
          barrier.request().then((value) {
            decision = value;
          }),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(decision, isNull);
        pause.complete();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(decision, ExitDecision.saved);
        for (final id in ['Outside', 'Second']) {
          expect((await repo.getDiaryByBusinessId(id))!.show, isFalse);
        }
        await tester.pumpWidget(const SizedBox());
      },
      variant: platforms,
    );

    testWidgets('quit waits for undo from the recycle snackbar', (
      tester,
    ) async {
      final paused = await selectForRecycle(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final pause = Completer<void>();
      var writes = 0;
      paused.beforeWrite = () async {
        if (++writes == 2) await pause.future;
      };
      await chord(tester, LogicalKeyboardKey.keyZ);
      await tester.pump();
      expect(writes, 2);
      final barrier = desktopWindow.exitBarrier;
      addTearDown(() => barrier.blocked.value = false);
      ExitDecision? decision;
      unawaited(
        barrier.request().then((value) {
          decision = value;
        }),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(decision, isNull);
      pause.complete();
      await tester.pump();
      expect(decision, ExitDecision.saved);
      for (final id in ['Outside', 'Second']) {
        expect((await repo.getDiaryByBusinessId(id))!.show, isTrue);
      }
      await tester.pumpWidget(const SizedBox());
    }, variant: platforms);

    testWidgets(
      'quit prompts on a failed batch write and keeps the failed entry selected',
      (tester) async {
        final paused = await selectForRecycle(tester);
        final context = tester.element(find.byType(DesktopDiaryPanes));
        final scope = ProviderScope.containerOf(context, listen: false);
        final barrier = desktopWindow.exitBarrier;
        final key = barrier.navigatorKey;
        barrier.navigatorKey =
            Navigator.of(context, rootNavigator: true).widget.key!
                as GlobalKey<NavigatorState>;
        addTearDown(() {
          barrier.navigatorKey = key;
          barrier.blocked.value = false;
        });
        final pause = Completer<void>();
        var writes = 0;
        paused.beforeWrite = () async {
          if (++writes == 2) {
            await pause.future;
            throw StateError('cannot recycle');
          }
        };
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pump();
        expect(writes, 2);
        final quit = barrier.request();
        pause.complete();
        await tester.pumpAndSettle();
        expect(find.text(l10n.desktop.unsavedEdits), findsOneWidget);
        await tester.tap(find.text(l10n.common.cancel));
        await tester.pumpAndSettle();
        expect(await quit, ExitDecision.cancel);
        final remaining = scope.read(diarySelectionProvider);
        expect(remaining, hasLength(1));
        expect(
          (await repo.getDiaryByBusinessId(remaining.single))!.show,
          isTrue,
        );
        expect(
          tester
              .widget<MButton>(
                find.widgetWithText(MButton, l10n.diary.recycleDiary),
              )
              .onPressed,
          isNotNull,
        );
        await tester.pumpWidget(const SizedBox());
      },
      variant: platforms,
    );

    testWidgets('quit waits for the delayed second batch tag save', (
      tester,
    ) async {
      final paused = _PausedDiaries(db);
      addTearDown(paused.dispose);
      final ids = await tags.ensureTags(['Garden']);
      await repo.insertADiary(_entry('Second'), index: .skip);
      await mountWorkspace(tester, database: db, diaryRepository: paused);
      final pause = Completer<void>();
      var writes = 0;
      paused.beforeWrite = () async {
        if (++writes == 2) await pause.future;
      };
      await tester.tap(find.byIcon(LucideIcons.listChecks));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.common.selectAll));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.diary.batchTags));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Garden'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.picker.done).last);
      await tester.pumpAndSettle();
      expect(writes, 2);
      final barrier = desktopWindow.exitBarrier;
      addTearDown(() => barrier.blocked.value = false);
      ExitDecision? decision;
      unawaited(
        barrier.request().then((value) {
          decision = value;
        }),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(decision, isNull);
      expect(barrier.blocked.value, isTrue);
      pause.complete();
      await tester.pumpAndSettle();
      expect(decision, ExitDecision.saved);
      for (final id in ['Outside', 'Second']) {
        expect((await repo.getDiaryByBusinessId(id))!.tagIds, ids);
      }
      await tester.pumpWidget(const SizedBox());
    });

    for (final fail in [true, false]) {
      testWidgets(
        'keyboard recycle rejects loading and ${fail ? "failed" : "incomplete"} summaries',
        (tester) async {
          final paused = _PausedDiaries(db);
          addTearDown(paused.dispose);
          await repo.insertADiary(_entry('Second'), index: .skip);
          await mountWorkspace(tester, database: db, diaryRepository: paused);
          await tester.tap(find.byIcon(LucideIcons.listChecks));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Outside'));
          await tester.pumpAndSettle();
          final pause = Completer<void>();
          var lookups = 0;
          paused.beforeLookup = () async {
            lookups++;
            await pause.future;
            if (fail) throw StateError('lookup failed');
          };
          await chord(tester, LogicalKeyboardKey.keyA);
          expect(lookups, 1);
          const key = LogicalKeyboardKey.backspace;
          await tester.sendKeyEvent(key);
          await tester.pump();
          expect((await repo.getDiaryByBusinessId('Outside'))!.show, isTrue);
          if (!fail) {
            await repo.setVisibility(
              (await repo.getDiaryByBusinessId('Second'))!,
              show: false,
            );
          }
          pause.complete();
          await tester.pumpAndSettle();
          expect(find.text(l10n.common.loadFailed), findsOneWidget);
          expect(
            tester
                .widget<MButton>(
                  find.widgetWithText(MButton, l10n.diary.recycleDiary),
                )
                .onPressed,
            isNull,
          );
          await tester.sendKeyEvent(key);
          await tester.pumpAndSettle();
          expect(lookups, 1);
          expect((await repo.getDiaryByBusinessId('Outside'))!.show, isTrue);
          await tester.pumpWidget(const SizedBox());
        },
        variant: platforms,
      );
    }

    testWidgets('batch recycle rechecks availability after a valid summary', (
      tester,
    ) async {
      await repo.insertADiary(_entry('Second'), index: .skip);
      await start(tester);
      await tester.tap(find.byIcon(LucideIcons.listChecks));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.common.selectAll));
      await tester.pumpAndSettle();
      final recycle = find.widgetWithText(MButton, l10n.diary.recycleDiary);
      expect(tester.widget<MButton>(recycle).onPressed, isNotNull);
      await repo.setVisibility(
        (await repo.getDiaryByBusinessId('Second'))!,
        show: false,
      );
      await tester.tap(recycle);
      await tester.pumpAndSettle();
      expect(find.text(l10n.common.loadFailed), findsOneWidget);
      expect((await repo.getDiaryByBusinessId('Outside'))!.show, isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
      'copy diary text strips named media and ignores media-only entries',
      (tester) async {
        const media =
            '{"type":"image","attrs":{"src":"missing.png","name":"Sunset"}}';
        const paragraph =
            '{"type":"paragraph","content":[{"type":"text","text":"Body"}]}';
        for (final text in [true, false]) {
          await repo.insertADiary(
            _entry(text ? 'With' : 'Only').copyWith(
              content:
                  '{"type":"doc","content":[${text ? '$paragraph,' : ''}$media]}',
            ),
            index: .skip,
          );
        }
        await start(tester);
        final writes = <String>[];
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (
          call,
        ) async {
          if (call.method == 'Clipboard.setData') {
            writes.add((call.arguments as Map)['text'] as String);
          }
          return null;
        });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        for (final id in ['With', 'Only']) {
          final stored = (await repo.getDiaryByBusinessId(id))!.contentText;
          expect(MediaMarkup.hasMarkup(stored), isTrue);
          await copyDiaryText(
            tester.element(find.byType(DesktopShell)),
            tester.element(find.byType(DesktopShell)) as WidgetRef,
            id,
          );
          await tester.pump();
        }
        expect(writes.single.trim(), 'Body');
        expect(MediaMarkup.hasMarkup(writes.single), isFalse);
        await tester.pumpWidget(const SizedBox());
      },
    );

    for (final fail in [false, true]) {
      testWidgets(
        'batch tag picker preserves its targets while ensureTags waits, failure $fail',
        (tester) async {
          final delayed = _DelayedTags(db);
          addTearDown(delayed.dispose);
          final ids = await tags.ensureTags(['Garden']);
          await repo.insertADiary(_entry('Second'), index: .skip);
          await mountWorkspace(tester, database: db, delayedTags: delayed);
          final scope = ProviderScope.containerOf(
            tester.element(find.byType(DesktopDiaryPanes)),
            listen: false,
          );
          await tester.tap(find.byIcon(LucideIcons.listChecks));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Outside'));
          await tester.pumpAndSettle();
          await tester.tap(find.text(l10n.diary.batchTags));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Garden'));
          await tester.pumpAndSettle();
          await tester.tap(find.text(l10n.picker.done).last);
          await tester.pumpAndSettle();
          expect(delayed.started, isTrue);
          await tester.tap(find.text('Second'), warnIfMissed: false);
          await tester.pump();
          expect(scope.read(diarySelectionProvider), {'Outside'});
          if (fail) {
            delayed.pending.completeError(StateError('cannot save tag'));
          } else {
            scope.read(diarySelectionProvider.notifier).enter('Second');
            await tester.pumpAndSettle();
            final barrier = desktopWindow.exitBarrier;
            addTearDown(() => barrier.blocked.value = false);
            ExitDecision? decision;
            unawaited(
              barrier.request().then((value) {
                decision = value;
              }),
            );
            await tester.pump(const Duration(milliseconds: 100));
            expect(decision, isNull);
            delayed.pending.complete();
            await tester.pumpAndSettle();
            expect(decision, ExitDecision.saved);
          }
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            (await repo.getDiaryByBusinessId('Outside'))!.tagIds,
            fail ? isEmpty : equals(ids),
          );
          expect((await repo.getDiaryByBusinessId('Second'))!.tagIds, isEmpty);
          if (fail) expect(scope.read(diarySelectionProvider), {'Outside'});
          await tester.pumpWidget(const SizedBox());
        },
      );
    }

    Future<void> paged(WidgetTester tester) async {
      await repo.insertDiaries([
        for (var i = 0; i < 34; i++)
          _entry('Item $i').copyWith(time: DateTime(2025, 1, i + 1)),
      ], index: .skip);
      await start(tester);
      await tester.tap(find.byIcon(LucideIcons.listChecks));
      await tester.pumpAndSettle();
    }

    testWidgets('Select All excludes the next repository page', (tester) async {
      await paged(tester);
      final panes = tester.widget<DesktopDiaryPanes>(
        find.byType(DesktopDiaryPanes),
      );
      expect(panes.more, isTrue);
      final loaded = panes.rows.map((r) => r.id).toSet();
      await chord(tester, LogicalKeyboardKey.keyA);
      expect(container.read(diarySelectionProvider), loaded);
      await tester.tap(find.text(l10n.common.selectAll));
      await tester.pumpAndSettle();
      expect(container.read(diarySelectionProvider), loaded);
      await tester.pumpWidget(const SizedBox());
    }, variant: platforms);

    testWidgets(
      'keyboard range crosses a page, shrinks and recycles with undo',
      (tester) async {
        await paged(tester);
        DesktopDiaryPanes panes() =>
            tester.widget<DesktopDiaryPanes>(find.byType(DesktopDiaryPanes));
        final count = panes().rows.length;
        expect(panes().more, isTrue);
        for (var i = 0; i < count; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pumpAndSettle();
        }
        expect(panes().rows.length, greaterThan(count));
        final pair = panes().rows
            .skip(count - 1)
            .take(2)
            .map((r) => r.id)
            .toSet();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        for (final k in [
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.arrowUp,
        ]) {
          await tester.sendKeyEvent(k);
          await tester.pumpAndSettle();
        }
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        expect(container.read(diarySelectionProvider), pair);
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        for (final id in pair) {
          expect((await repo.getDiaryByBusinessId(id))!.show, isFalse);
        }
        await chord(tester, LogicalKeyboardKey.keyZ);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        for (final id in pair) {
          expect((await repo.getDiaryByBusinessId(id))!.show, isTrue);
        }
        await tester.pumpWidget(const SizedBox());
      },
      variant: platforms,
    );

    for (final fail in [false, true]) {
      testWidgets(
        'settings restore flushes and refreshes the live editor, save failure $fail',
        (tester) async {
          final archive = _RestoreArchive();
          await mountWorkspace(tester, database: db, restore: archive);
          final context = tester.element(find.byType(DesktopShell));
          final navigation = DesktopScope.of(context);
          final scope = ProviderScope.containerOf(context, listen: false);
          archive.repository = scope.read(diaryRepositoryProvider);
          navigation.open('Outside');
          await tester.pumpAndSettle();
          if (fail) {
            await db.customStatement(
              "CREATE TRIGGER deny_save BEFORE UPDATE OF content ON diaries BEGIN SELECT RAISE(ABORT, 'save failed'); END",
            );
          }
          type(tester, 'Pending');
          DesktopScope.hostOf(context).settings(ExportRoute.path);
          await tester.pumpAndSettle();
          await tester.tap(
            find.widgetWithText(MButton, l10n.export.importPickFile),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text(l10n.export.restoreConfirmLabel));
          await tester.pumpAndSettle();
          expect(archive.before, fail ? isNull : 'Pending');
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          if (fail) {
            await db.customStatement('DROP TRIGGER deny_save');
            expect(
              await scope.read(openDiaryRegistryProvider).flushPendingEdits(),
              isTrue,
            );
            expect(
              (await repo.getDiaryByBusinessId('Outside'))!.contentText,
              'Pending',
            );
          } else {
            await tester
                .widget<EditorBody>(find.byType(EditorBody))
                .editorController!
                .focus();
            await tester.pump();
            final input = tester.testTextInput;
            final value = TextEditingValue.fromJSON(input.editingState!);
            final start = value.selection.start;
            input.updateEditingValue(
              TextEditingValue(
                text: value.text.replaceRange(start, value.selection.end, '!'),
                selection: TextSelection.collapsed(offset: start + 1),
              ),
            );
            await tester.pump();
            await tester.pump(const Duration(seconds: 1));
            await tester.pump(const Duration(seconds: 3));
            await tester.pumpAndSettle();
            final text = (await repo.getDiaryByBusinessId('Outside'))!
                .contentText;
            expect(text, contains('!'));
            expect(text.replaceAll('!', ''), 'Restored');
          }
          await tester.pumpWidget(const SizedBox());
        },
        variant: platforms,
      );
      testWidgets('recycle with pending edit, save failure $fail', (
        tester,
      ) async {
        await addPlace('Home');
        await repo.insertADiary(
          _entry('Before').copyWith(placeId: 'Home'),
          index: .skip,
        );
        await start(tester);
        nav.open('Before');
        await tester.pumpAndSettle();
        if (fail) {
          await db.customStatement(
            "CREATE TRIGGER deny_save BEFORE UPDATE OF content ON diaries BEGIN SELECT RAISE(ABORT, 'save failed'); END",
          );
        }
        type(tester, 'After');
        await section(tester, .places);
        expect(
          (await repo.getDiaryByBusinessId('Before'))!.contentText,
          'Before',
        );
        await tester.tap(
          find.byType(DesktopDiaryTile),
          buttons: kSecondaryMouseButton,
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(l10n.diary.recycleDiary));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 3));
        final saved = (await repo.getDiaryByBusinessId('Before'))!;
        expect(saved.show, fail);
        expect(saved.contentText, fail ? 'Before' : 'After');
        await section(tester, .diaries);
        expect(
          find.byType(DesktopDiaryPage),
          fail ? findsOneWidget : findsNothing,
        );
        if (fail) {
          await db.customStatement('DROP TRIGGER deny_save');
          expect(
            await container.read(openDiaryRegistryProvider).flushPendingEdits(),
            isTrue,
          );
        }
        await tester.pumpWidget(const SizedBox());
      }, variant: platforms);
    }
    Future<void> createDraft(WidgetTester tester) async {
      nav.create();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
    }

    Future<void> organizerAction(WidgetTester tester, String label) async {
      await tester.tap(
        find.byType(DesktopDiaryTile).first,
        buttons: kSecondaryMouseButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    Future<void> travel() async {
      final categories = CategoryRepository(db);
      addTearDown(categories.dispose);
      await categories.insertACategory(
        Category(
          id: 'Travel',
          categoryName: 'Travel',
          lastModified: DateTime.utc(2026),
        ),
      );
    }

    testWidgets(
      'consecutive organizer recycling keeps only the remaining selection',
      (tester) async {
        await addPlace('Home');
        for (final id in ['One', 'Two']) {
          await repo.insertADiary(
            _entry(id).copyWith(placeId: 'Home'),
            index: .skip,
          );
        }
        await start(tester);
        await tester.tap(find.byIcon(LucideIcons.listChecks));
        await tester.pumpAndSettle();
        await tester.tap(find.text(l10n.common.selectAll));
        await tester.pumpAndSettle();
        expect(container.read(diarySelectionProvider), {
          'Outside',
          'One',
          'Two',
        });
        await section(tester, .places);
        for (final count in [2, 1]) {
          expect(find.byType(DesktopDiaryTile), findsNWidgets(count));
          await organizerAction(tester, l10n.diary.recycleDiary);
          expect(container.read(diarySelectionProvider), hasLength(count));
        }
        await section(tester, .diaries);
        expect(container.read(diarySelectionProvider), {'Outside'});
        expect(find.text(l10n.diary.selectedEntries(count: 1)), findsOneWidget);
        expect(
          tester
              .widget<MButton>(
                find.widgetWithText(MButton, l10n.diary.batchTags),
              )
              .onPressed,
          isNotNull,
        );
        await tester.pumpWidget(const SizedBox());
      },
      variant: platforms,
    );

    Future<void> writeFromTag(WidgetTester tester) async {
      await section(tester, .tags);
      await tester.tap(find.text(l10n.diary.writeDiary));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
    }

    testWidgets(
      'batch mode retains the blank organizer draft and its metadata',
      (tester) async {
        await addPlace('Home');
        final ids = await tags.ensureTags(['Nature']);
        await repo.insertADiary(
          _entry('Previous').copyWith(tagIds: ids),
          index: .skip,
        );
        await start(tester);
        await writeFromTag(tester);
        final provider = editControllerProvider(null, defaultType: .tiptap);
        final draft = container.read(provider).requireValue;
        expect(draft.tagIds, ids);
        container.read(provider.notifier).changePlace('Home');
        await tester.pump();
        await tester.tap(find.byIcon(LucideIcons.listChecks));
        await tester.pumpAndSettle();
        expect(find.byType(DesktopDiaryPage), findsNothing);
        expect(container.read(provider.exists), isTrue);
        expect(container.read(provider).requireValue.id, draft.id);
        expect(await repo.getDiaryByBusinessId(draft.id), isNull);
        await tester.tap(find.text(l10n.common.done));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump();
        expect(container.read(provider).requireValue.id, draft.id);
        type(tester, 'Saved after Done');
        expect(
          await container.read(openDiaryRegistryProvider).flushPendingEdits(),
          isTrue,
        );
        final saved = (await repo.getDiaryByBusinessId(draft.id))!;
        expect(saved.tagIds, ids);
        expect(saved.placeId, 'Home');
        await tester.pumpWidget(const SizedBox());
      },
      variant: platforms,
    );

    for (final failure in ['none', 'save', 'usage']) {
      testWidgets('tag deletion recounts first use with failure $failure', (
        tester,
      ) async {
        final ids = await tags.ensureTags(['Nature']);
        final usage = _UsageTags(db);
        addTearDown(usage.dispose);
        await mountWorkspace(tester, database: db, delayedTags: usage);
        final context = tester.element(find.byType(DesktopShell));
        nav = DesktopScope.of(context);
        container = ProviderScope.containerOf(context, listen: false);
        await writeFromTag(tester);
        final draft = container
            .read(editControllerProvider(null, defaultType: .tiptap))
            .requireValue;
        expect(draft.tagIds, ids);
        type(tester, 'First use');
        await section(tester, .tags);
        expect(await repo.getDiaryByBusinessId(draft.id), isNull);
        if (failure == 'save') {
          await db.customStatement(
            "CREATE TRIGGER deny_save BEFORE INSERT ON diaries BEGIN SELECT RAISE(ABORT, 'save failed'); END",
          );
        }
        usage.fail = failure == 'usage';
        await tester.tap(find.text(l10n.common.delete));
        await tester.pumpAndSettle();
        expect(find.text(l10n.diary.tagDeleteUnused), findsNothing);
        if (failure == 'none') {
          expect(
            find.text(l10n.diary.tagDeleteMessage(name: 'Nature', count: 1)),
            findsOneWidget,
          );
        } else {
          expect(find.text(l10n.diary.tagDeleteTitle), findsNothing);
        }
        if (failure == 'save') {
          expect(await repo.getDiaryByBusinessId(draft.id), isNull);
          await db.customStatement('DROP TRIGGER deny_save');
          expect(
            await container.read(openDiaryRegistryProvider).flushPendingEdits(),
            isTrue,
          );
        }
        expect((await repo.getDiaryByBusinessId(draft.id))!.tagIds, ids);
        await tester.pumpWidget(const SizedBox());
      }, variant: platforms);
    }

    for (final before in [true, false]) {
      testWidgets(
        'synced deletion ${before ? "before" : "after"} draft creation clears the place',
        (tester) async {
          await addPlace('Home');
          await start(tester);
          await section(tester, .places);
          await showPlace(tester);
          expect(container.read(homeDiaryFilterProvider).placeId, 'Home');
          final draft = editControllerProvider(null, defaultType: .tiptap);
          if (!before) {
            await createDraft(tester);
            expect(container.read(draft).requireValue.placeId, 'Home');
            type(tester, 'Pending text');
            await section(tester, .places);
            expect(
              await repo.getDiaryByBusinessId(
                container.read(draft).requireValue.id,
              ),
              isNull,
            );
          }
          await container
              .read(placeRepositoryProvider)
              .tombstonePlaceForSync('Home', fromSync: true);
          await tester.pump();
          expect(container.read(homeDiaryFilterProvider).isAll, isTrue);
          if (before) {
            // A stale organizer action can still request this filter after sync.
            container
                .read(homeDiaryFilterProvider.notifier)
                .select(const DiaryFilter.place('Home'));
            await createDraft(tester);
            expect(container.read(homeDiaryFilterProvider).isAll, isTrue);
            type(tester, 'Pending text');
          }
          final entry = container.read(draft).requireValue;
          expect(entry.placeId, isNull);
          expect(
            await container.read(openDiaryRegistryProvider).flushPendingEdits(),
            isTrue,
          );
          final saved = (await repo.getDiaryByBusinessId(entry.id))!;
          expect(saved.placeId, isNull);
          expect(saved.contentText, 'Pending text');
          await tester.pumpWidget(const SizedBox());
        },
      );
    }

    for (final fail in [false, true]) {
      testWidgets(
        'category deletion recounts the pending draft, save failure $fail',
        (tester) async {
          await travel();
          await start(tester);
          await section(tester, .categories);
          await tester.tap(find.text(l10n.diary.writeDiary));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));
          await tester.pump();
          final draft = editControllerProvider(
            null,
            defaultType: .tiptap,
            defaultCategoryId: 'Travel',
          );
          final id = container.read(draft).requireValue.id;
          if (fail) {
            await db.customStatement(
              "CREATE TRIGGER deny_save BEFORE INSERT ON diaries BEGIN SELECT RAISE(ABORT, 'save failed'); END",
            );
          }
          type(tester, 'Unsaved');
          await section(tester, .categories);
          expect(await repo.getDiaryByBusinessId(id), isNull);
          await tester.tap(find.text(l10n.common.delete));
          await tester.pumpAndSettle();
          if (fail) {
            expect(find.text(l10n.diary.categoryDeleteTitle), findsNothing);
            expect(await repo.getDiaryByBusinessId(id), isNull);
            await db.customStatement('DROP TRIGGER deny_save');
            expect(
              await container
                  .read(openDiaryRegistryProvider)
                  .flushPendingEdits(),
              isTrue,
            );
          } else {
            expect(
              find.text(
                l10n.diary.categoryDeleteMessage(name: 'Travel', count: 1),
              ),
              findsOneWidget,
            );
          }
          expect((await repo.getDiaryByBusinessId(id))!.categoryId, 'Travel');
          await tester.pumpWidget(const SizedBox());
        },
      );

      testWidgets('organizer copy reads pending text, save failure $fail', (
        tester,
      ) async {
        await addPlace('Home');
        await repo.insertADiary(
          _entry('Before').copyWith(placeId: 'Home'),
          index: .skip,
        );
        await start(tester);
        nav.open('Before');
        await tester.pumpAndSettle();
        final copied = <String>[];
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (
          call,
        ) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        if (fail) {
          await db.customStatement(
            "CREATE TRIGGER deny_save BEFORE UPDATE OF content ON diaries BEGIN SELECT RAISE(ABORT, 'save failed'); END",
          );
        }
        type(tester, 'After');
        await section(tester, .places);
        expect(
          (await repo.getDiaryByBusinessId('Before'))!.contentText,
          'Before',
        );
        await organizerAction(tester, l10n.diary.copyText);
        expect(copied, fail ? isEmpty : equals(['After']));
        if (fail) {
          await db.customStatement('DROP TRIGGER deny_save');
          expect(
            await container.read(openDiaryRegistryProvider).flushPendingEdits(),
            isTrue,
          );
        }
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets(
        'organizer recycle reconciles retained selection, deletion failure $fail',
        (tester) async {
          await addPlace('Home');
          await repo.insertADiary(
            _entry('Inside').copyWith(placeId: 'Home'),
            index: .skip,
          );
          await start(tester);
          await tester.tap(find.byIcon(LucideIcons.listChecks));
          await tester.pumpAndSettle();
          for (final title in ['Outside', 'Inside']) {
            await tester.tap(find.text(title));
            await tester.pumpAndSettle();
          }
          expect(container.read(diarySelectionProvider), {'Outside', 'Inside'});
          if (fail) {
            await db.customStatement(
              "CREATE TRIGGER deny_delete BEFORE UPDATE OF show ON diaries BEGIN SELECT RAISE(ABORT, 'delete failed'); END",
            );
          }
          await section(tester, .places);
          await organizerAction(tester, l10n.diary.recycleDiary);
          await section(tester, .diaries);
          expect((await repo.getDiaryByBusinessId('Inside'))!.show, fail);
          expect(container.read(diarySelectionProvider), {
            'Outside',
            if (fail) 'Inside',
          });
          expect(
            find.text(l10n.diary.selectedEntries(count: fail ? 2 : 1)),
            findsOneWidget,
          );
          expect(find.text('Inside'), fail ? findsWidgets : findsNothing);
          await tester.pumpWidget(const SizedBox());
        },
      );

      testWidgets(
        'recycling a whole filtered page loads remaining entries, refill failure $fail',
        (tester) async {
          await travel();
          await repo.insertDiaries([
            for (var i = 0; i < 34; i++)
              _entry('Trip $i').copyWith(categoryId: 'Travel'),
          ], index: .skip);
          final pages = _RefillDiaries(db);
          addTearDown(pages.dispose);
          await mountWorkspace(tester, database: db, diaryRepository: pages);
          nav = DesktopScope.of(tester.element(find.byType(DesktopShell)));
          await section(tester, .categories);
          await tester.tap(find.text(l10n.diary.showInDiaries));
          await tester.pumpAndSettle();
          DesktopDiaryPanes panes() =>
              tester.widget<DesktopDiaryPanes>(find.byType(DesktopDiaryPanes));
          expect(panes().rows, hasLength(30));
          await tester.tap(find.byIcon(LucideIcons.listChecks));
          await tester.pumpAndSettle();
          await tester.tap(find.text(l10n.common.selectAll));
          await tester.pumpAndSettle();
          expect(panes().selection, hasLength(30));
          pages.fail = fail;
          await tester.tap(find.text(l10n.diary.recycleDiary));
          await tester.pumpAndSettle();
          if (fail) {
            expect(find.text(l10n.diary.managerEmpty), findsNothing);
            pages.fail = false;
            await tester.tap(find.text(l10n.common.retry));
            await tester.pumpAndSettle();
          }
          expect(panes().rows, hasLength(4));
          expect(panes().more, isFalse);
          expect(find.byType(DesktopDiaryTile), findsNWidgets(4));
          await tester.pumpWidget(const SizedBox());
        },
      );
    }

    for (final operation in [
      'delete',
      'merge',
      'undo',
      'undo after change',
      'undo after typing',
      'undo with another draft',
      'undo failure',
    ]) {
      testWidgets('blank draft follows place removal, $operation', (
        tester,
      ) async {
        final merge = operation != 'delete';
        if (merge) await addPlace('A');
        await addPlace('B');
        await start(tester);
        await section(tester, .places);
        if (merge) {
          await tester.tap(find.text('B'));
          await tester.pumpAndSettle();
        }
        await showPlace(tester);
        nav.create();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump();
        final draft = editControllerProvider(null, defaultType: .tiptap);
        var id = container.read(draft).requireValue.id;
        expect(container.read(draft).requireValue.placeId, 'B');
        expect(await repo.getDiaryByBusinessId(id), isNull);
        await section(tester, .places);
        if (merge) {
          await tester.tap(find.text(l10n.diary.placeMerge));
          await tester.pumpAndSettle();
          await tester.tap(find.text('A'));
          await tester.pumpAndSettle();
          await tester.tap(find.text(l10n.diary.placeMerge));
          await tester.pumpAndSettle();
          await tester.tap(find.text(l10n.diary.placeMerge).last);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
          await tester.tap(find.text(l10n.diary.placeMerge).last);
        } else {
          await tester.tap(
            find.widgetWithIcon(MIconButton, LucideIcons.trash2),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text(l10n.common.delete).last);
        }
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump();
        expect(await places.getPlaceById('B'), isNull);
        String? expected = merge ? 'A' : null;
        if (operation.startsWith('undo')) {
          expect(container.read(draft).requireValue.placeId, 'A');
          expect(container.read(homeDiaryFilterProvider).placeId, 'A');
          if (operation == 'undo after change') {
            container.read(draft.notifier).changePlace(null);
            container.read(homeDiaryFilterProvider.notifier).reset();
            expected = null;
          } else {
            expected = 'B';
          }
          if (operation == 'undo after typing') {
            nav.select(.diaries);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 250));
            type(tester, 'Pending during undo');
          }
          if (operation == 'undo with another draft') {
            await createDraft(tester);
            final next = container.read(draft).requireValue;
            expect(next.id, isNot(id));
            expect(next.placeId, 'A');
            id = next.id;
            expected = 'A';
          }
          if (operation == 'undo failure') {
            await db.customStatement(
              "CREATE TRIGGER deny_undo BEFORE INSERT ON places BEGIN SELECT RAISE(ABORT, 'cannot restore'); END",
            );
            expected = 'A';
          }
          await tester.tap(find.text(l10n.diary.placeUndo));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
          await tester.pump();
          expect(
            await places.getPlaceById('B'),
            operation == 'undo failure' ? isNull : isNotNull,
          );
          if (operation == 'undo after typing') {
            final saved = (await repo.getDiaryByBusinessId(id))!;
            expect(saved.contentText, 'Pending during undo');
            expect(saved.placeId, 'B');
          }
          expect(container.read(homeDiaryFilterProvider).placeId, expected);
          expect(container.read(draft).requireValue.placeId, expected);
        }
        nav.select(.diaries);
        await tester.pump();
        expect(container.read(draft).requireValue.id, id);
        type(tester, 'Now saved');
        expect(
          await container.read(openDiaryRegistryProvider).flushPendingEdits(),
          isTrue,
        );
        expect((await repo.getDiaryByBusinessId(id))!.placeId, expected);
        await tester.pumpWidget(const SizedBox());
      }, variant: platforms);
    }
    testWidgets(
      'place deletion flushes a new entry before checking references',
      (tester) async {
        await addPlace('Home');
        await start(tester);
        await section(tester, .places);
        await showPlace(tester);
        nav.create();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump();
        final id = container
            .read(editControllerProvider(null, defaultType: .tiptap))
            .requireValue
            .id;
        type(tester, 'First visit');
        await section(tester, .places);
        await tester.tap(find.widgetWithIcon(MIconButton, LucideIcons.trash2));
        await tester.pumpAndSettle();
        expect(await repo.getDiaryByBusinessId(id), isNull);
        await tester.tap(find.text(l10n.common.delete).last);
        await tester.pumpAndSettle();
        expect((await repo.getDiaryByBusinessId(id))!.placeId, 'Home');
        expect(await places.getPlaceById('Home'), isNotNull);
        await tester.pumpWidget(const SizedBox());
      },
      variant: platforms,
    );
    testWidgets('same named places validate selection by ID', (tester) async {
      for (final id in ['a', 'b']) {
        await addPlace(id, 'Same');
        await repo.insertADiary(
          _entry('Visit $id').copyWith(placeId: id),
          index: .skip,
        );
      }
      await start(tester);
      await section(tester, .places);
      await showPlace(tester);
      await tester.tap(find.byType(DesktopDiaryTile));
      await tester.pumpAndSettle();
      expect(
        tester.widget<DesktopDiaryPage>(find.byType(DesktopDiaryPage)).diaryId,
        'Visit a',
      );
      await section(tester, .places);
      await tester.tap(find.text('Same').at(1));
      await tester.pumpAndSettle();
      await showPlace(tester);
      expect(
        tester.widget<DesktopDiaryTile>(find.byType(DesktopDiaryTile)).row.id,
        'Visit b',
      );
      expect(find.byType(DesktopNoSelectionView), findsOneWidget);
    }, variant: platforms);
    testWidgets('new desktop drafts auto-fill nearest place across Cmd+N', (
      tester,
    ) async {
      await addPlace('Office');
      await places.insertAPlace(
        Place(
          id: 'Cafe',
          name: 'Cafe',
          latitude: 31.23,
          longitude: 121.47,
          lastModified: DateTime.utc(2026),
        ),
      );
      MoodiaryKVs.autoNearestPlace.set(true);
      var coords = LocationFix(
        latitude: 36.0,
        longitude: 120.0,
        ageMillis: 100,
      );
      LocationService.setApiForTesting(_FixedLocation(() => coords));
      addTearDown(LocationService.setApiForTesting);

      await start(tester);
      await createDraft(tester);
      await tester.pump();
      final draft = editControllerProvider(null, defaultType: .tiptap);
      final firstId = container.read(draft).requireValue.id;
      expect(container.read(draft).requireValue.placeId, 'Office');
      expect(find.text('Office'), findsWidgets);
      type(tester, 'First draft');

      coords = LocationFix(latitude: 31.23, longitude: 121.47, ageMillis: 100);
      await createDraft(tester);
      await tester.pump();
      final second = container.read(draft).requireValue;
      expect(second.id, isNot(firstId));
      expect(second.placeId, 'Cafe');
      expect((await repo.getDiaryByBusinessId(firstId))?.placeId, 'Office');
      await tester.pumpWidget(const SizedBox());
    });
    testWidgets('sidebar badge follows merged names', (tester) async {
      final ids = await tags.ensureTags(['Coast', 'Sea']);
      await repo.insertADiary(
        _entry('Beach').copyWith(tagIds: [ids.first]),
        index: .skip,
      );
      await start(tester);
      await section(tester, .tags);
      String? badge() {
        final sidebar = tester.widget<MSidebar>(find.byType(MSidebar));
        return (sidebar.destinations[DesktopSection.tags.index].badge as Text)
            .data;
      }

      expect(badge(), '2');
      await tester.tap(find.text(l10n.diary.rename));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText).last, 'Sea');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.diary.placeMerge));
      await tester.pumpAndSettle();
      expect((await tags.getAllTags()).length, 2);
      expect((await tags.getTagUsage()).single.name, 'Sea');
      expect(badge(), '1');
    }, variant: platforms);
    for (final place in [false, true]) {
      testWidgets(
        'filtered month totals wait for complete pages, place $place',
        (tester) async {
          final ids = await tags.ensureTags(['Sea']);
          await addPlace('Coast');
          if (!place) {
            MoodiaryKVs.homeSortMode.set(DiarySort.lastModifiedDesc.number);
          }
          for (var i = 0; i < 45; i++) {
            await repo.insertADiary(
              _entry('Visit $i').copyWith(
                tagIds: ids,
                placeId: 'Coast',
                time: DateTime.utc(2026, 1, 12, 10, i),
                lastModified: DateTime.utc(2026, 2, 12, 10, i),
              ),
              index: .skip,
            );
          }
          await start(tester);
          await section(tester, place ? .places : .tags);
          if (place) {
            await showPlace(tester);
          } else {
            await tester.tap(find.text(l10n.diary.showInDiaries));
            await tester.pumpAndSettle();
          }
          DesktopDiaryPanes panes() =>
              tester.widget<DesktopDiaryPanes>(find.byType(DesktopDiaryPanes));
          final month = find.text(
            formatDesktopMonthGroup(
              tester.element(find.byType(DesktopDiaryPanes)),
              DateTime(2026, 1),
            ),
          );
          final header = find
              .ancestor(of: month, matching: find.byType(Row))
              .first;
          expect(month, findsOneWidget);
          expect(panes().more, isTrue);
          expect(panes().rows, hasLength(30));
          expect(
            find.text(l10n.diary.timelineMonthCount(count: 30)),
            findsNothing,
          );
          panes().loadMore!();
          await tester.pumpAndSettle();
          expect(panes().more, isFalse);
          expect(
            find.descendant(
              of: header,
              matching: find.text(l10n.diary.timelineMonthCount(count: 45)),
            ),
            findsOneWidget,
          );
        },
        variant: platforms,
      );
    }
  });
  testWidgets(
    'tag organizer opens entries, applies its filter and seeds drafts',
    (tester) async {
      final tag = Tag.create('Sample');
      await mountWorkspace(tester, sampleTag: tag);
      final nav = DesktopScope.of(tester.element(find.byType(DesktopShell)));
      nav.select(.tags);
      await tester.pumpAndSettle();
      final organizer = find.byType(DesktopTagPage);
      expect(organizer, findsOneWidget);
      final primary =
          MKeys.primary(
            LogicalKeyboardKey.keyF,
            platform: tester.element(organizer).theme.platform,
          ).meta
          ? LogicalKeyboardKey.metaLeft
          : LogicalKeyboardKey.controlLeft;
      await tester.sendKeyDownEvent(primary);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(primary);
      await tester.pumpAndSettle();
      final search = find.descendant(
        of: organizer,
        matching: find.byType(EditableText),
      );
      expect(tester.widget<EditableText>(search).focusNode.hasFocus, isTrue);
      await tester.tap(find.byType(DesktopDiaryTile));
      await tester.pumpAndSettle();
      expect(
        tester.widget<DesktopDiaryPage>(find.byType(DesktopDiaryPage)).diaryId,
        'd1',
      );
      nav.select(.tags);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.diary.showInDiaries));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<DesktopDiaryPanes>(find.byType(DesktopDiaryPanes))
            .filterName,
        '#Sample',
      );
      nav.select(.tags);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.diary.writeDiary));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(DesktopDiaryPage)),
      );
      expect(
        container
            .read(editControllerProvider(null, defaultType: .tiptap))
            .requireValue
            .tagIds,
        [tag.id],
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'calendar switches year and month days, opens entries and dates a new draft',
    (tester) async {
      await mountWorkspace(tester, brightness: .dark);
      await tester.tap(find.text(l10n.app.meCalendar));
      await tester.pumpAndSettle();
      expect(find.text(l10n.diary.noDiaryToday), findsOneWidget);

      final now = DateTime.now();
      await tester.tap(find.text(l10n.insights.year));
      await tester.pumpAndSettle();
      final yearDay = DateTime(now.year, now.month, 1);
      await tester.tap(find.byKey(ValueKey(yearDay)));
      await tester.pumpAndSettle();
      final cell = find.byKey(ValueKey(yearDay));
      expect(cell, findsOneWidget);
      final title = formatDesktopMonthDayWeekday(tester.element(cell), yearDay);
      expect(
        find.byWidgetPredicate(
          (w) => w is DesktopPaneHeader && w.title == title,
        ),
        findsOneWidget,
      );

      final other = DateTime(now.year, now.month, now.day == 1 ? 2 : 1);
      await tester.tap(find.byKey(ValueKey(other)));
      await tester.pumpAndSettle();
      expect(find.text('Calendar entry'), findsNWidgets(2));
      await tester.tap(find.text('Calendar entry').last);
      await tester.pumpAndSettle();
      expect(
        tester.widget<DesktopDiaryPage>(find.byType(DesktopDiaryPage)).diaryId,
        'd1',
      );

      await tester.tap(find.text(l10n.app.meCalendar));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(ValueKey(other)),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.diary.writeOnDay));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(DesktopDiaryPage)),
      );
      final draft = container
          .read(editControllerProvider(null, defaultType: .tiptap))
          .requireValue;
      expect(draft.time.toLocal().day, other.day);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'quick search preserves calendar and opens a read-only filtered result',
    (tester) async {
      MoodiaryKVs.searchHistory.set(['Coast']);
      await mountWorkspace(tester, brightness: .dark);
      await tester.tap(find.text(l10n.app.meCalendar));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(MField));
      await tester.pumpAndSettle();
      expect(find.text(l10n.diary.recentSearches), findsOneWidget);
      expect(find.text('Coast'), findsOneWidget);
      expect(find.text('#Sample'), findsOneWidget);
      await tester.tap(find.text('Coast'));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Another Coast', findRichText: true),
        findsOneWidget,
      );
      expect(
        tester.getCenter(find.byType(MPopover)).dx,
        closeTo(tester.getCenter(find.byType(MField)).dx, 1),
      );
      await tester.enterText(find.byType(EditableText), 'Sample');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(find.text(l10n.diary.noDiaryToday), findsOneWidget);
      expect(find.textContaining('Sample', findRichText: true), findsWidgets);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(
        tester.widget<EditorBody>(find.byType(EditorBody)).editable,
        isFalse,
      );
      expect(MoodiaryKVs.searchHistory.get()!.first, 'Sample');
      expect(
        find.text(l10n.editor.toolbar.matchCount(current: 1, total: 1)),
        findsOneWidget,
      );
      await tester.tap(find.text(l10n.diary.rangeAll));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.diary.rangeLast30));
      await tester.pumpAndSettle();
      expect(find.text(l10n.diary.searchNoResult), findsOneWidget);
      await tester.tap(find.text(l10n.diary.searchAllTime));
      await tester.pumpAndSettle();
      expect(find.text(l10n.diary.openInDiaries), findsOneWidget);
      await tester.tap(find.byIcon(LucideIcons.arrowLeft));
      await tester.pumpAndSettle();
      expect(find.text(l10n.diary.noDiaryToday), findsOneWidget);
    },
  );

  testWidgets('search keyboard navigation opens the highlighted entry', (
    tester,
  ) async {
    await mountWorkspace(tester);
    await tester.tap(find.byType(MField));
    await tester.enterText(find.byType(EditableText), 'Sample');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(
      tester.widget<DesktopDiaryPage>(find.byType(DesktopDiaryPage)).diaryId,
      'Another Sample',
    );
  });

  testWidgets('quit prompts after a partial recycle restore fails', (
    tester,
  ) async {
    final second = Completer<bool>();
    await mountWorkspace(tester, pendingRestore: second.future);
    await tester.tap(find.text(l10n.app.recycle));
    await tester.pumpAndSettle();
    final barrier = desktopWindow.exitBarrier;
    final key = barrier.navigatorKey;
    barrier.navigatorKey =
        Navigator.of(
              tester.element(find.byType(DesktopRecyclePage)),
              rootNavigator: true,
            ).widget.key!
            as GlobalKey<NavigatorState>;
    addTearDown(() {
      barrier.navigatorKey = key;
      barrier.blocked.value = false;
    });
    await tester.tap(find.byIcon(LucideIcons.listChecks));
    await tester.pumpAndSettle();
    for (final id in ['Trash 1', 'Trash 2']) {
      await tester.tap(find.text(id));
      await tester.pump();
    }
    await tester.tap(find.text(l10n.diary.recycleRestoreCount(count: 2)));
    await tester.pump();
    final quit = barrier.request();
    second.complete(false);
    await tester.pumpAndSettle();
    expect(find.text('Trash 1'), findsNothing);
    expect(find.text('Trash 2'), findsWidgets);
    expect(find.text(l10n.desktop.unsavedEdits), findsOneWidget);
    await tester.tap(find.text(l10n.common.cancel));
    await tester.pumpAndSettle();
    expect(await quit, ExitDecision.cancel);
  });

  testWidgets(
    'recycle selection supports ranges, restore, cancel and confirmed purge',
    (tester) async {
      await mountWorkspace(tester);
      await tester.tap(find.text(l10n.app.recycle));
      await tester.pumpAndSettle();
      expect(
        tester.widget<EditorBody>(find.byType(EditorBody)).editable,
        isFalse,
      );
      await tester.tap(find.byIcon(LucideIcons.listChecks));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(MSelectMark).first).width, 18);
      await tester.tap(find.text('Trash 1'));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.tap(find.text('Trash 3'));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(find.text(l10n.diary.selectedEntries(count: 3)), findsOneWidget);
      await tester.tap(find.text('Trash 2').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.diary.recycleRestoreCount(count: 2)));
      await tester.pumpAndSettle();
      expect(find.text('Trash 1'), findsNothing);
      await tester.tap(find.text(l10n.diary.recyclePurgeConfirm));
      await tester.pumpAndSettle();
      expect(find.text(l10n.diary.recyclePurgeTitle), findsOneWidget);
      expect(find.text('Trash 2'), findsWidgets);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(EditorBody), findsOneWidget);
      await tester.tap(find.text(l10n.diary.recyclePurgeConfirm));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.diary.recyclePurgeConfirm).last);
      await tester.pumpAndSettle();
      expect(find.text(l10n.diary.recycleEmpty), findsOneWidget);
    },
  );

  testWidgets(
    'opening an entry keeps links inside the live editor and new starts a blank draft',
    (tester) async {
      await mountWorkspace(tester);
      await tester.tap(find.text('雨天咖啡馆'));
      await tester.pumpAndSettle();
      expect(find.byType(EditorBody), findsOneWidget);
      expect(find.text('Linked entry'), findsOneWidget);
      expect(find.text(l10n.diary.relatedDiaries), findsNWidgets(2));
      await tester.ensureVisible(find.text('Linked entry'));
      await tester.tap(find.text('Linked entry'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<DesktopDiaryPage>(find.byType(DesktopDiaryPage)).diaryId,
        'd2',
      );
      await tester.tap(find.text(l10n.app.homePageAddDiaryButton).first);
      await tester.pump();
      // The focused draft has a blinking caret and the shell has an idle lock.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(l10n.diary.draftWaiting), findsOneWidget);
      expect(find.byIcon(LucideIcons.circleCheck), findsNothing);
      expect(find.text('Linked entry'), findsNothing);
    },
  );

  testWidgets(
    'wide window sidebar button collapses to rail and calendar toggles details',
    (tester) async {
      await mountWorkspace(tester);
      expect(find.byType(MNavRail), findsNothing);
      await tester.tap(find.byIcon(LucideIcons.panelLeft));
      await tester.pumpAndSettle();
      expect(find.byType(MNavRail), findsOneWidget);
      expect(MoodiaryKVs.desktopSidebarCollapsed.get(), isTrue);
      await tester.tap(find.byIcon(LucideIcons.panelLeft));
      await tester.pumpAndSettle();
      expect(find.byType(MNavRail), findsNothing);
      expect(MoodiaryKVs.desktopSidebarCollapsed.get(), isFalse);

      await tester.tap(find.text(l10n.app.meCalendar));
      await tester.pumpAndSettle();
      expect(find.text(l10n.diary.writeOnDay), findsOneWidget);
      await tester.tap(find.byIcon(LucideIcons.panelRight));
      await tester.pumpAndSettle();
      expect(find.text(l10n.diary.writeOnDay), findsNothing);
      await tester.tap(find.byIcon(LucideIcons.panelRight));
      await tester.pumpAndSettle();
      expect(find.text(l10n.diary.writeOnDay), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'writing continues under a window sheet while the app is in the foreground',
    (tester) async {
      await mountWorkspace(tester);
      await tester.tap(find.text(l10n.app.homePageAddDiaryButton).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final body = find.byType(EditorBody);
      await tester.tap(body);
      await tester.pump();
      final pane = tester.widget<DesktopEditorPane>(
        find.byType(DesktopEditorPane),
      );
      expect(pane.controller.focusTarget.value, EditorFocusTarget.editor);

      await tester.pump(const Duration(seconds: 2));
      final activeTicks = pane.session.elapsed.value;
      expect(activeTicks, greaterThanOrEqualTo(2));

      final context = tester.element(body);
      final sheet = MSheet.show<void>(
        context,
        builder: (_) => const SizedBox(height: 100),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        pane.controller.focusTarget.value,
        isNot(EditorFocusTarget.editor),
      );
      final inSheet = pane.session.elapsed.value;
      await tester.pump(const Duration(seconds: 2));
      expect(pane.session.elapsed.value, greaterThan(inSheet));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      final inactive = pane.session.elapsed.value;
      await tester.pump(const Duration(seconds: 2));
      expect(pane.session.elapsed.value, inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 1));
      expect(pane.session.elapsed.value, greaterThan(inactive));
      if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await sheet;
    },
  );

  testWidgets(
    'desktop writing duration pauses while editor is unfocused or in another section',
    (tester) async {
      await mountWorkspace(tester);
      await tester.tap(find.text(l10n.app.homePageAddDiaryButton).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final body = find.byType(EditorBody);
      await tester.tap(body);
      await tester.pump();
      final pane = tester.widget<DesktopEditorPane>(
        find.byType(DesktopEditorPane),
      );
      expect(pane.controller.focusTarget.value, EditorFocusTarget.editor);

      await tester.pump(const Duration(seconds: 2));
      final activeTicks = pane.session.elapsed.value;
      expect(activeTicks, greaterThanOrEqualTo(2));

      await pane.controller.blur();
      await tester.pump();
      final afterBlur = pane.session.elapsed.value;
      await tester.pump(const Duration(seconds: 3));
      expect(pane.session.elapsed.value, afterBlur);

      await pane.controller.focus();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final beforeSectionSwitch = pane.session.elapsed.value;
      expect(beforeSectionSwitch, greaterThan(afterBlur));

      await tester.tap(find.text(l10n.app.meCalendar));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final atCalendar = pane.session.elapsed.value;
      await tester.pump(const Duration(seconds: 4));
      expect(pane.session.elapsed.value, atCalendar);
    },
  );

  testWidgets(
    'retained editor and calendar handle shortcuts only in their own section',
    (tester) async {
      await mountWorkspace(tester);
      await tester.tap(find.text('雨天咖啡馆'));
      await tester.pumpAndSettle();
      final editor = tester
          .widget<DesktopEditorPane>(find.byType(DesktopEditorPane))
          .controller;
      final nav = DesktopScope.of(tester.element(find.byType(DesktopShell)));
      Future<void> replace() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
        await tester.pumpAndSettle();
      }

      nav.select(.calendar);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.insights.year));
      await tester.pumpAndSettle();
      expect(nav.calendarYear, isTrue);
      await replace();
      expect(editor.replaceOpen.value, isFalse);

      nav.select(.diaries);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyT);
      await tester.pumpAndSettle();
      expect(nav.calendarYear, isTrue);
      await replace();
      expect(editor.replaceOpen.value, isTrue);

      nav.select(.calendar);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyT);
      await tester.pumpAndSettle();
      expect(nav.calendarYear, isFalse);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'native diary menu exports the open entry and opens find and replace',
    (tester) async {
      String? shared;
      await mountWorkspace(tester, share: (_, id) async => shared = id);
      await tester.tap(find.text('雨天咖啡馆'));
      await tester.pumpAndSettle();
      final bar = tester.widget<PlatformMenuBar>(find.byType(PlatformMenuBar));
      final diary = bar.menus[4] as PlatformMenu;
      diary.menus
          .singleWhere((item) => item.label == l10n.desktop.exportCurrent)
          .onSelected!();
      await tester.pump();
      expect(shared, 'd1');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
      expect(find.text(l10n.editor.toolbar.replaceHint), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets('filter menu applies view and grouping without closing', (
    tester,
  ) async {
    await mountWorkspace(tester);
    await tester.tap(find.byIcon(LucideIcons.listFilter));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.diary.photoCards));
    await tester.pumpAndSettle();
    expect(
      tester.widget<DesktopDiaryPanes>(find.byType(DesktopDiaryPanes)).cards,
      isTrue,
    );
    await tester.tap(find.text(l10n.diary.ungroup));
    await tester.pumpAndSettle();
    expect(
      tester.widget<DesktopDiaryPanes>(find.byType(DesktopDiaryPanes)).grouped,
      isFalse,
    );
    expect(find.text(l10n.diary.categoryAllDiary), findsOneWidget);
    await tester.tap(find.text(l10n.diary.categoryNoCategory));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(MChip), findsOneWidget);
    expect(find.text(l10n.diary.managerEmpty), findsOneWidget);
    await tester.tap(find.text(l10n.diary.graphClearFilter));
    await tester.pumpAndSettle();
    expect(find.text('雨天咖啡馆'), findsOneWidget);
    expect(find.byType(MChip), findsNothing);
  });

  testWidgets('primary K searches the workspace for selected inline code', (
    tester,
  ) async {
    await mountWorkspace(tester);
    await tester.tap(find.text('雨天咖啡馆'));
    await tester.pumpAndSettle();
    final body = find.byType(EditorBody);
    final editor = tester.widget<EditorBody>(body).editorController!;
    final host = DesktopScope.hostOf(tester.element(body));
    await editor.swapDocument(
      content: '{"type":"doc","content":[{"type":"paragraph","content":[{"type":"text","text":"abc","marks":[{"type":"code"}]}]}]}',
    );
    await tester.pump();
    await editor.focus();
    await tester.pump();
    final input = tester.testTextInput;
    final before = TextEditingValue.fromJSON(input.editingState!);
    input.updateEditingValue(
      before.copyWith(
        selection: const TextSelection(baseOffset: 1, extentOffset: 4),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(editor.state.value.textSelected, isTrue);
    expect(editor.state.value.has(.code), isTrue);
    expect(host.editor.current!.hasTextSelection(), isFalse);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester
          .widgetList<EditableText>(find.byType(EditableText))
          .where((e) => e.focusNode.hasFocus),
      hasLength(1),
    );
    await editor.flush();
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('settings shortcut, dismissal and focus', (tester) async {
    await mountWorkspace(tester);
    Future<void> command(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
    }

    final modal = find.byType(DesktopSettingsView);
    await command(LogicalKeyboardKey.keyK);
    final search = tester
        .widget<EditableText>(find.byType(EditableText))
        .focusNode;
    expect(search.hasFocus, isTrue);
    await command(LogicalKeyboardKey.comma);
    expect(tester.getRect(modal), const Rect.fromLTWH(190, 66, 820, 696));
    await command(LogicalKeyboardKey.keyK);
    expect(search.hasFocus, isFalse);
    await command(LogicalKeyboardKey.comma);
    expect(modal, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(modal, findsNothing);
    expect(search.hasFocus, isTrue);

    await tester.tap(find.text(l10n.app.settingsTitle));
    await tester.pumpAndSettle();
    expect(modal, findsOneWidget);
    await tester.tap(
      find.descendant(of: modal, matching: find.byIcon(LucideIcons.x)),
    );
    await tester.pumpAndSettle();
    expect(modal, findsNothing);
    await command(LogicalKeyboardKey.comma);
    expect(modal, findsOneWidget);
    tester.view.physicalSize = const Size(880, 600);
    await tester.pumpAndSettle();
    expect(tester.getRect(modal), const Rect.fromLTWH(30, 54, 820, 520));
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(modal, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  Future<void> syncShortcut(WidgetTester tester) async {
    final trigger = find.byType(MWindowBarStatusButton);
    final primary =
        tester.element(trigger).theme.platform == TargetPlatform.macOS
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(primary);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(primary);
    await tester.pump();
  }

  testWidgets(
    'sync shortcut waits for readiness and ignores busy or running operations',
    (tester) async {
      final readiness = Completer<bool>();
      await mountWorkspace(tester, readiness: readiness.future);
      final trigger = find.byType(MWindowBarStatusButton);
      final container = ProviderScope.containerOf(
        tester.element(trigger),
        listen: false,
      );
      final controller =
          container.read(syncControllerProvider.notifier) as _TestSync;
      Focus.of(tester.element(find.text(l10n.sync.statusOff))).requestFocus();
      await tester.pump();
      await syncShortcut(tester);
      await tester.pumpAndSettle();
      expect(find.byType(DesktopSettingsView), findsNothing);
      readiness.complete(false);
      await tester.pumpAndSettle();
      final operation = container
          .read(syncOperationGuardProvider)
          .tryAcquire()!;
      await syncShortcut(tester);
      await tester.pumpAndSettle();
      expect(find.byType(DesktopSettingsView), findsNothing);
      operation.release();
      controller.update(
        SyncStatus(
          running: SyncActivity(
            direction: .sync,
            startedAt: DateTime.now(),
            backendName: 'WebDAV',
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(container.read(syncBackendReadyProvider.exists), isFalse);
      await syncShortcut(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(DesktopSettingsView), findsNothing);
      expect(controller.attempts, 0);
      controller.update(const SyncStatus());
      await tester.pumpAndSettle();
      await syncShortcut(tester);
      await tester.pumpAndSettle();
      expect(find.byType(DesktopBackupSyncPage), findsOneWidget);
    },
  );

  testWidgets('focused editor handles strike before the sync shortcut', (
    tester,
  ) async {
    await mountWorkspace(tester, configured: true);
    await tester.tap(find.text('雨天咖啡馆'));
    await tester.pumpAndSettle();
    final body = find.byType(EditorBody);
    final editor = tester.widget<EditorBody>(body).editorController!;
    await editor.focus();
    await tester.pump();
    expect(editor.state.value.has(.strike), isFalse);
    await syncShortcut(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect(editor.state.value.has(.strike), isTrue);
    final controller = ProviderScope.containerOf(
      tester.element(body),
      listen: false,
    ).read(syncControllerProvider.notifier) as _TestSync;
    expect(controller.attempts, 0);
  });

  testWidgets(
    'idle sync shows global history and counts down only with auto sync',
    (tester) async {
      MoodiaryKVs.lastSyncTime.set(DateTime.now().millisecondsSinceEpoch);
      MoodiaryKVs.autoSync.set(true);
      await mountWorkspace(
        tester,
        configured: true,
        nextPoll: DateTime.now().add(const Duration(minutes: 1)),
      );
      final trigger = find.byType(MWindowBarStatusButton);
      MWindowBarStatusTone tone() =>
          tester.widget<MWindowBarStatusButton>(trigger).tone;
      expect(tone(), MWindowBarStatusTone.neutral);
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      expect(find.text(l10n.sync.pendingLocal(count: 0)), findsNothing);
      final lastLine = find.textContaining(l10n.sync.lastSync(time: ''));
      expect(tester.widget<Text>(lastLine).data, contains(' · '));
      await tester.pumpAndSettle();
      expect(tone(), MWindowBarStatusTone.neutral);
      MoodiaryKVs.autoSync.set(false);
      await tester.pumpAndSettle();
      expect(tone(), MWindowBarStatusTone.neutral);
      expect(tester.widget<Text>(lastLine).data, isNot(contains(' · ')));
      MoodiaryKVs.lastSyncTime.remove();
      await tester.pumpAndSettle();
      expect(find.text(l10n.sync.neverSynced), findsOneWidget);
      await tester.tapAt(const Offset(10, 300));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('sync panel follows live activity, failure and key state', (
    tester,
  ) async {
    MoodiaryKVs.lastSyncTime.set(DateTime.now().millisecondsSinceEpoch);
    await mountWorkspace(tester, configured: true);
    final trigger = find.byType(MWindowBarStatusButton);
    final controller = ProviderScope.containerOf(
      tester.element(trigger),
      listen: false,
    ).read(syncControllerProvider.notifier) as _TestSync;
    expect(
      tester.widget<MWindowBarStatusButton>(trigger).tone,
      MWindowBarStatusTone.neutral,
    );
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    final backend = find.text(SyncProviderType.webdav.label);
    expect(
      tester.widget<Text>(backend).style!.color,
      tester.element(trigger).theme.colors.textMuted,
    );
    expect(find.textContaining(l10n.sync.e2eTitle), findsNothing);
    expect(find.textContaining(l10n.sync.encrypted), findsNothing);
    expect(find.textContaining(l10n.sync.syncNow), findsOneWidget);
    expect(find.text(l10n.sync.logEntry), findsOneWidget);
    await syncShortcut(tester);
    await tester.pumpAndSettle();
    expect(controller.attempts, 1);

    controller.update(
      SyncStatus(
        running: SyncActivity(
          direction: .sync,
          startedAt: DateTime.now(),
          backendName: 'WebDAV',
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(MSpinner), findsOneWidget);
    expect(find.byType(MProgressBar), findsOneWidget);
    expect(find.text(l10n.sync.stopSubtitle), findsOneWidget);
    expect(find.text(l10n.sync.stoppingSubtitle), findsNothing);
    await tester.tap(find.text(l10n.sync.stop));
    await tester.pump();
    expect(find.text(l10n.sync.stoppingSubtitle), findsOneWidget);
    expect(find.text(l10n.sync.stopSubtitle), findsNothing);
    expect(find.text(l10n.sync.stopping), findsWidgets);
    expect(find.text(l10n.sync.viewLiveLog), findsOneWidget);

    controller.update(
      const SyncStatus(health: .unreachable, healthDetail: 'HTTP 503'),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<MWindowBarStatusButton>(trigger).tone,
      MWindowBarStatusTone.danger,
    );
    expect(find.text('HTTP 503'), findsOneWidget);
    await tester.tap(find.text(l10n.sync.retrySync));
    await tester.pumpAndSettle();
    expect(controller.attempts, 2);
    for (final message in [
      l10n.sync.errKeyConflict,
      l10n.sync.errRemoteDecrypted,
    ]) {
      controller.update(
        SyncStatus(
          health: .keyConflict,
          last: SyncOutcome(
            at: DateTime.now(),
            direction: .sync,
            kind: .failed,
            elapsed: Duration.zero,
            error: SyncKeyConflictException(message),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<MWindowBarStatusButton>(trigger).tone,
        MWindowBarStatusTone.warning,
      );
      expect(find.text(l10n.sync.cloudConflictMessage), findsOneWidget);
      expect(find.text(l10n.sync.openEncryptionSettings), findsOneWidget);
      expect(find.text(l10n.sync.keyGuardMessageMismatch), findsNothing);
      expect(find.text(l10n.sync.keyGuardConfirm), findsNothing);
    }
    controller.update(const SyncStatus(health: .authFailed));
    await tester.pumpAndSettle();
    expect(find.text(l10n.sync.healthAuthFailed), findsOneWidget);
    await tester.tap(find.text(l10n.sync.checkServerConfig));
    await tester.pumpAndSettle();
    expect(find.byType(MPopover), findsNothing);
    expect(find.byType(DesktopBackupSyncPage), findsOneWidget);
  });

  testWidgets('confirmed offline offers reconnect and LAN sync', (
    tester,
  ) async {
    await mountWorkspace(tester, configured: true, online: false);
    await tester.tap(find.byType(DesktopSyncStatusButton));
    await tester.pumpAndSettle();
    expect(find.text(l10n.sync.reconnectAction), findsOneWidget);
    expect(find.text(l10n.sync.useLanSync), findsOneWidget);
    expect(find.text(l10n.sync.retrySync), findsNothing);
  });

  testWidgets(
    'sync opens settings directly and lock preserves the selected route',
    (tester) async {
      await mountWorkspace(tester);
      final modal = find.byType(DesktopSettingsView);
      await tester.tap(find.byType(DesktopSyncStatusButton));
      await tester.pumpAndSettle();
      expect(find.byType(DesktopBackupSyncPage), findsOneWidget);
      final host = DesktopScope.hostOf(
        tester.element(find.byType(DesktopShell)),
      );
      host.settings(AboutRoute.path);
      await tester.pumpAndSettle();
      expect(modal, findsOneWidget);
      expect(find.text(l10n.app.aboutSource), findsOneWidget);

      desktopWindow.setLocked(true, fromSleep: true);
      await tester.pumpAndSettle();
      expect(find.byType(DesktopLockView), findsOneWidget);
      expect(modal, findsNothing);
      tester.widget<DesktopLockView>(find.byType(DesktopLockView)).onVerified();
      await tester.pumpAndSettle();
      expect(find.text(l10n.app.aboutSource), findsOneWidget);
      host.settings(PrivacyRoute.path);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.lock.changePasscodeShort));
      await tester.pumpAndSettle();
      expect(find.byType(MPinField), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(MPinField), findsNothing);
      expect(modal, findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets('File menu verifies the app PIN before LAN send', (tester) async {
    installTestPinCrypto();
    await AppLockPin.set('1234');
    final routes = <String?>[];
    await mount(
      tester,
      DesktopCommands(
        enabled: true,
        navigate: (_) {},
        search: () {},
        create: () {},
        settings: routes.add,
        toggleSidebar: () {},
        toggleMetadata: () {},
        theme: (_) {},
        child: const SizedBox.expand(),
      ),
    );
    Future<void> invoke() async {
      final bar = tester.widget<PlatformMenuBar>(find.byType(PlatformMenuBar));
      final file = bar.menus[1] as PlatformMenu;
      final lan = file.menus.whereType<PlatformMenu>().firstWhere(
        (m) => m.label == l10n.sync.lanSection,
      );
      lan.menus.first.onSelected!();
      await tester.pumpAndSettle();
      expect(find.byType(PasscodeGate), findsOneWidget);
    }

    await invoke();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(routes, isEmpty);
    await invoke();
    for (final key in [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
    ]) {
      await tester.sendKeyEvent(key);
    }
    await tester.pumpAndSettle();
    expect(routes, [LanSendRoute.path]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('primary shortcuts on macOS', (tester) async {
    final events = <String>[];
    await mount(
      tester,
      DesktopCommands(
        enabled: true,
        navigate: (s) => events.add(s.name),
        search: () => events.add('find'),
        create: () => events.add('new'),
        settings: (path) => events.add(path ?? 'settings'),
        toggleSidebar: () => events.add('sidebar'),
        toggleMetadata: () => events.add('metadata'),
        theme: (_) {},
        child: CallbackShortcuts(
          bindings: {
            MKeys.primary(
              LogicalKeyboardKey.keyK,
              platform: TargetPlatform.macOS,
            ): () =>
                events.add("edit link"),
          },
          child: const Focus(autofocus: true, child: SizedBox.expand()),
        ),
      ),
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    for (final key in [
      LogicalKeyboardKey.keyK,
      LogicalKeyboardKey.keyF,
      LogicalKeyboardKey.keyN,
      LogicalKeyboardKey.comma,
      ...DesktopSection.keys,
    ]) {
      await tester.sendKeyEvent(key);
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    expect(events, [
      'find',
      'find',
      'new',
      'settings',
      'diaries',
      'calendar',
      'insights',
      'media',
      'assistant',
      'categories',
      'tags',
      'places',
      'recycle',
    ]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets(
    'Windows custom chrome renders caption buttons, aligns controls, and hides in fullscreen',
    (tester) async {
      addTearDown(() {
        desktopWindow.isFullScreen.value = false;
        desktopWindow.maximized.value = false;
      });
      await mountWorkspace(tester);
      expect(find.byType(PlatformMenuBar), findsNothing);
      expect(find.byType(WindowCaptionButton), findsNWidgets(3));
      expect(find.byType(MaximizeButtonArea), findsNothing);

      final captions = find.byType(WindowCaptionButton);
      final minRect = tester.getRect(captions.at(0));
      final maxRect = tester.getRect(captions.at(1));
      final closeRect = tester.getRect(captions.at(2));
      expect(minRect.left, closeTo(1200 - 138, 1));
      expect(closeRect.right, closeTo(1200, 1));
      expect(maxRect.width, closeTo(46, 1));

      final detailsRect = tester.getRect(find.byIcon(LucideIcons.panelRight));
      expect(detailsRect.right, lessThan(minRect.left));

      final menuRect = tester.getRect(find.byIcon(LucideIcons.menu));
      expect(menuRect.left, lessThan(40));

      // Collapse sidebar and verify toggle aligns without macOS 76px offset.
      await tester.tap(find.byIcon(LucideIcons.panelLeft));
      await tester.pumpAndSettle();
      final collapsedToggle = tester.getRect(
        find.byIcon(LucideIcons.panelLeft),
      );
      expect(collapsedToggle.left, greaterThan(menuRect.right));
      expect(collapsedToggle.left, lessThan(76));

      desktopWindow.maximized.value = true;
      await tester.pump();
      expect(find.byType(WindowCaptionButton), findsNWidgets(3));

      desktopWindow.isFullScreen.value = true;
      await tester.pump();
      expect(find.byType(WindowCaptionButton), findsNothing);

      desktopWindow.isFullScreen.value = false;
      await tester.pump();
      expect(find.byType(WindowCaptionButton), findsNWidgets(3));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'ViewerWindowBar renders caption buttons on Windows and hides in fullscreen',
    (tester) async {
      addTearDown(() => desktopWindow.isFullScreen.value = false);
      await mount(
        tester,
        const ViewerWindowBar(child: Text('viewer title')),
        platform: TargetPlatform.windows,
      );
      expect(find.byType(WindowCaptionButton), findsNWidgets(3));
      desktopWindow.isFullScreen.value = true;
      await tester.pump();
      expect(find.byType(WindowCaptionButton), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'Windows app menu exposes compact File/View/Help submenus, Windows shortcuts sheet, PIN-gated LAN send, and conditional lock item',
    (tester) async {
      await mountWorkspace(tester);
      await tester.tap(find.byIcon(LucideIcons.menu));
      await tester.pumpAndSettle();

      // Top-level menu stays compact: 7 rows when app lock is enabled.
      for (final label in [
        l10n.app.homePageAddDiaryButton,
        l10n.media.typeFile,
        l10n.desktop.viewMenu,
        l10n.desktop.help,
        l10n.desktop.settingsMenu,
        l10n.desktop.lockNow,
        l10n.desktop.trayQuit,
      ]) {
        expect(find.text(label), findsWidgets, reason: label);
      }
      for (final submenuOnly in [
        l10n.sync.syncNow,
        l10n.export.pageTitle,
        l10n.desktop.sidebar,
        l10n.desktop.toggleFullScreen,
        l10n.desktop.shortcuts,
        l10n.desktop.showDataExplorer,
      ]) {
        expect(find.text(submenuOnly), findsNothing, reason: submenuOnly);
      }

      // Inspect File submenu entries.
      await tester.tap(find.text(l10n.media.typeFile));
      await tester.pumpAndSettle();
      for (final label in [
        l10n.sync.syncNow,
        l10n.export.pageTitle,
        l10n.export.importMarkdown,
        l10n.export.restoreFromBackup,
        l10n.sync.lanSendTitle,
        l10n.sync.lanReceiveTitle,
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }

      // Inspect View submenu entries.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.desktop.viewMenu));
      await tester.pumpAndSettle();
      for (final label in [
        l10n.desktop.sidebar,
        l10n.desktop.toggleList,
        l10n.desktop.toggleMetadata,
        l10n.diary.knowledgeGraph,
        l10n.desktop.toggleFullScreen,
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }

      // Inspect Help submenu entries and open Windows shortcuts sheet.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.desktop.help));
      await tester.pumpAndSettle();
      for (final label in [
        l10n.desktop.shortcuts,
        l10n.desktop.documentation,
        l10n.desktop.showDataExplorer,
        l10n.desktop.feedback,
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text(l10n.desktop.showDataFinder), findsNothing);

      await tester.tap(find.text(l10n.desktop.shortcuts).last);
      await tester.pumpAndSettle();
      expect(find.text('Delete'), findsOneWidget);
      expect(find.text('F11'), findsOneWidget);
      expect(find.text('Ctrl+Y / Ctrl+Shift+Z'), findsOneWidget);
      expect(find.text('Ctrl+H / Ctrl+Alt+F'), findsOneWidget);
      for (final glyph in const ['⌘', '⇧', '⌥', '⌃', '⌫']) {
        expect(find.textContaining(glyph), findsNothing, reason: glyph);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      // Open LAN Send through File submenu and verify PIN gate runs first.
      await tester.tap(find.byIcon(LucideIcons.menu));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.media.typeFile));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.sync.lanSendTitle));
      await tester.pumpAndSettle();
      expect(find.byType(PasscodeGate), findsOneWidget);
      for (final key in [
        LogicalKeyboardKey.digit1,
        LogicalKeyboardKey.digit2,
        LogicalKeyboardKey.digit3,
        LogicalKeyboardKey.digit4,
      ]) {
        await tester.sendKeyEvent(key);
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(PasscodeGate), findsNothing);
      expect(find.byType(DesktopSettingsView), findsOneWidget);
      expect(find.text(l10n.sync.lanSendTitle), findsWidgets);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(DesktopSettingsView), findsNothing);

      // Opening Settings from the app menu lands on General by default.
      await tester.tap(find.byIcon(LucideIcons.menu));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.desktop.settingsMenu));
      await tester.pumpAndSettle();
      expect(find.byType(DesktopSettingsView), findsOneWidget);
      expect(find.text(l10n.app.appLanguage), findsOneWidget);
      expect(find.text(l10n.desktop.closeBehaviorTitle), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      // Disabling app lock omits the Lock now row from the app menu.
      await AppLockPin.clear();
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(LucideIcons.menu));
      await tester.pumpAndSettle();
      expect(find.text(l10n.desktop.lockNow), findsNothing);
      expect(find.text(l10n.desktop.settingsMenu), findsOneWidget);
      expect(find.text(l10n.desktop.trayQuit), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'Windows primary, F11, Ctrl+H, Ctrl+A, and Ctrl+Shift+V shortcuts work without PlatformMenuBar',
    (tester) async {
      final events = <String>[];
      final fieldFocus = FocusNode();
      final bodyFocus = FocusNode();
      addTearDown(fieldFocus.dispose);
      addTearDown(bodyFocus.dispose);
      await mount(
        tester,
        DesktopCommands(
          enabled: true,
          navigate: (s) => events.add(s.name),
          search: () => events.add('find'),
          create: () => events.add('new'),
          settings: (path) => events.add(path ?? 'settings'),
          toggleSidebar: () => events.add('sidebar'),
          toggleMetadata: () => events.add('metadata'),
          toggleFullScreen: () => events.add('fullscreen'),
          editor: (cmd) => events.add('editor:${cmd.name}'),
          selectEntries: () {
            events.add('selectEntries');
            return true;
          },
          theme: (_) {},
          child: Actions(
            actions: {
              PasteTextIntent: CallbackAction<PasteTextIntent>(
                onInvoke: (_) {
                  events.add('pastePlain');
                  return null;
                },
              ),
            },
            child: Column(
              children: [
                Focus(
                  focusNode: bodyFocus,
                  autofocus: true,
                  child: const SizedBox(height: 20, width: 20),
                ),
                MField(focusNode: fieldFocus),
              ],
            ),
          ),
        ),
        platform: TargetPlatform.windows,
      );
      expect(find.byType(PlatformMenuBar), findsNothing);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      for (final key in [
        LogicalKeyboardKey.keyK,
        LogicalKeyboardKey.keyF,
        LogicalKeyboardKey.keyN,
        LogicalKeyboardKey.comma,
        LogicalKeyboardKey.keyH,
        LogicalKeyboardKey.keyA,
        ...DesktopSection.keys,
      ]) {
        await tester.sendKeyEvent(key);
      }
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.f11);

      expect(events, [
        'find',
        'editor:find',
        'new',
        'settings',
        'editor:replace',
        'selectEntries',
        'diaries',
        'calendar',
        'insights',
        'media',
        'assistant',
        'categories',
        'tags',
        'places',
        'recycle',
        'pastePlain',
        'fullscreen',
      ]);

      // Inside an editable field, Ctrl+A must stay local to text selection.
      events.clear();
      fieldFocus.requestFocus();
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(events, isNot(contains('selectEntries')));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'Windows workspace drives Mode 1 system tray lifecycle and menu state',
    (tester) async {
      final tray = _WorkspaceTrayBackend();
      await mountWorkspace(tester, configured: true, trayBackend: tray);
      expect(tray.mounts, 0);
      expect(tray.active, isFalse);

      MoodiaryKVs.desktopCloseBehavior.set(DesktopCloseBehavior.tray.value);
      await tester.pumpAndSettle();
      expect(tray.mounts, 1);
      expect(tray.active, isTrue);
      expect(
        tray.entries.whereType<DesktopTrayItem>().map(
          (e) => (e.action, e.enabled),
        ),
        containsAll([
          (DesktopTrayAction.showWindow, true),
          (DesktopTrayAction.newDiary, true),
          (DesktopTrayAction.syncNow, true),
          (DesktopTrayAction.lockApp, true),
          (DesktopTrayAction.settings, true),
          (DesktopTrayAction.quit, true),
        ]),
      );

      desktopWindow.setLocked(true);
      await tester.pumpAndSettle();
      expect(
        tray.entries.whereType<DesktopTrayItem>().map(
          (e) => (e.action, e.enabled),
        ),
        containsAll([
          (DesktopTrayAction.showWindow, true),
          (DesktopTrayAction.newDiary, false),
          (DesktopTrayAction.syncNow, false),
          (DesktopTrayAction.lockApp, false),
          (DesktopTrayAction.settings, false),
          (DesktopTrayAction.quit, true),
        ]),
      );

      desktopWindow.setLocked(false);
      await tester.pumpAndSettle();
      MoodiaryKVs.desktopCloseBehavior.set(DesktopCloseBehavior.quit.value);
      await tester.pumpAndSettle();
      expect(tray.active, isFalse);
      expect(tray.disposes, 1);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}
