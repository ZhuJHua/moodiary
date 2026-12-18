import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_desktop/app/settings/appearance_settings.dart';
import 'package:moodiary_desktop/app/settings/desktop_settings_view.dart';
import 'package:moodiary_desktop/app/settings/diary_settings.dart';
import 'package:moodiary_desktop/app/settings/privacy_settings.dart';
import 'package:moodiary_desktop/app/shell/commands.dart';
import 'package:moodiary_desktop/app/shell/copy_diary_text.dart';
import 'package:moodiary_desktop/app/shell/desktop_dates.dart';
import 'package:moodiary_desktop/app/shell/desktop_lock_view.dart';
import 'package:moodiary_desktop/app/shell/desktop_shell.dart';
import 'package:moodiary_desktop/app/shell/desktop_workspace.dart';
import 'package:moodiary_desktop/app/shell/diary_export.dart';
import 'package:moodiary_desktop/app/shell/diary_workspace.dart';
import 'package:moodiary_desktop/app/shell/editor_pane.dart';
import 'package:moodiary_desktop/app/shell/idle_lock.dart';
import 'package:moodiary_desktop/app/shell/navigation.dart';
import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:moodiary_desktop/app/window/exit_barrier.dart';
import 'package:moodiary_desktop/app/window/image_transfer.dart';
import 'package:moodiary_desktop/app/window/window_events.g.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_export/moodiary_export.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:mui/testing.dart';

class _SavePanel extends FileSelectorPlatform {
  final result = Completer<FileSaveLocation?>();
  String? suggestedName;

  @override
  Future<FileSaveLocation?> getSaveLocation({
    List<XTypeGroup>? acceptedTypeGroups,
    SaveDialogOptions options = const SaveDialogOptions(),
  }) {
    suggestedName = options.suggestedName;
    return result.future;
  }
}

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
  Future<bool> restore(Diary diary) => permanentDelete(diary.id);
}

Diary _entry(String text) => Diary.empty(type: .tiptap).copyWith(
  id: text,
  contentText: text,
  content:
      '{"type":"doc","content":[{"type":"paragraph","content":[{"type":"text","text":"$text"}]}]}',
);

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
        moreVisualCount: 0,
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
    TargetPlatform platform = TargetPlatform.windows,
    Brightness brightness = Brightness.light,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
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
    final nav = DesktopNavigation(onOpenSettings: (_) => settingsOpened++);
    addTearDown(nav.dispose);
    await mount(
      tester,
      ListenableBuilder(
        listenable: nav,
        builder: (_, _) => SectionDeck(
          selected: nav.section,
          collapsed: nav.collapsed,
          select: nav.select,
          onOpenSettings: () => nav.settings(),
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
    await tester.tap(find.text(l10n.desktop.diaries));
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
        DiaryPanes(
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
          detail: (id, _) => MetadataSplit(
            metadata: Text('metadata $id'),
            child: Text('reader $id'),
          ),
        ),
      );

      // Cold start shows no-selection view without details pane.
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
          return DiaryPanes(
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
      DiaryPanes(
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

  testWidgets('no-selection view renders date, today state, stats and CTA', (
    tester,
  ) async {
    var created = 0;
    await mount(
      tester,
      DesktopNoSelectionView(
        todayCount: 0,
        thisMonthCount: 11,
        streakDays: 6,
        now: DateTime(2026, 12, 14),
        onNewDiary: () => created++,
      ),
    );
    expect(
      find.text(
        formatDesktopMonthDayWeekday(
          tester.element(find.byType(DesktopNoSelectionView)),
          DateTime(2026, 12, 14),
        ),
      ),
      findsOneWidget,
    );
    expect(find.text(l10n.desktop.noDiaryToday), findsOneWidget);
    expect(
      find.text(
        '${l10n.desktop.monthWrittenCount(count: 11)} · ${l10n.desktop.streakDaysCount(count: 6)}',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text(l10n.app.homePageAddDiaryButton));
    await tester.pump();
    expect(created, 1);

    await mount(
      tester,
      DesktopNoSelectionView(
        todayCount: 2,
        thisMonthCount: 11,
        streakDays: 0,
        now: DateTime(2026, 12, 14),
        onNewDiary: () {},
      ),
    );
    expect(find.text(l10n.desktop.writtenTodayCount(count: 2)), findsOneWidget);
    expect(
      find.text(l10n.desktop.monthWrittenCount(count: 11)),
      findsOneWidget,
    );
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
    expect(find.text(l10n.desktop.emptyTitle), findsOneWidget);
    expect(find.text(l10n.desktop.emptySubtitle), findsOneWidget);
    expect(find.text(l10n.desktop.emptyAlreadyHaveDiaries), findsOneWidget);

    await tester.tap(find.text(l10n.desktop.firstDiary));
    await tester.tap(find.text(l10n.desktop.emptySyncCloud));
    await tester.tap(find.text(l10n.desktop.emptyLanReceive));
    await tester.tap(find.text(l10n.desktop.emptyRestoreBackup));
    await tester.tap(find.text(l10n.desktop.emptyImportMarkdown));
    await tester.pump();
    expect(tapped, ['new', 'cloud', 'lan', 'restore', 'markdown']);
  });

  for (final platform in [TargetPlatform.macOS, TargetPlatform.windows]) {
    testWidgets('diary context targets the clicked entry on $platform', (
      tester,
    ) async {
      final events = <String>[];
      await mount(
        tester,
        DiaryPanes(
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
        platform: platform,
      );

      Future<void> openMenu() async {
        await tester.tap(find.text('Alpha'), buttons: kSecondaryButton);
        await tester.pumpAndSettle();
      }

      await openMenu();
      expect(find.text(l10n.desktop.copyLink), findsOneWidget);
      expect(find.text(l10n.desktop.moveCategory), findsOneWidget);
      expect(find.text(l10n.desktop.multiSelect), findsOneWidget);
      expect(find.text(l10n.desktop.recycleDiary), findsOneWidget);
      expect(find.byType(DesktopNoSelectionView), findsOneWidget);
      await tester.tap(find.text(l10n.desktop.exportDiary));
      await tester.pumpAndSettle();

      await openMenu();
      await tester.tap(find.text(l10n.desktop.recycleDiary));
      await tester.pumpAndSettle();

      await openMenu();
      await tester.tap(find.text(l10n.desktop.multiSelect));
      await tester.pumpAndSettle();
      expect(find.byType(MSelectMark), findsOneWidget);
      expect(events, ['export:a', 'delete:a', 'multi:a']);
    });
  }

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
          builder: (context, update) => DiaryPanes(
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
      expect(find.text(l10n.desktop.selectedEntries(count: 3)), findsOneWidget);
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
      expect(find.text(l10n.desktop.moveBatch), findsOneWidget);
      expect(find.text(l10n.desktop.batchTags), findsOneWidget);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(picked, {'0', '1', '2', '3'});
      expect(find.text('Row 4'), findsNothing);
      expect(find.text(l10n.desktop.exportBatch(count: 4)), findsOneWidget);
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
        DiaryPanes(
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
      expect(find.text(l10n.desktop.draftWaiting), findsOneWidget);
      expect(find.byType(MoodGlyph), findsOneWidget);
      expect(
        tester.getTopLeft(find.text(l10n.desktop.draftTitle)).dy,
        lessThan(tester.getTopLeft(find.text('Alpha')).dy),
      );
      await tester.tap(find.text('Alpha'));
      await tester.pumpAndSettle();
      expect(find.text(l10n.desktop.draftTitle), findsNothing);
      expect(find.text('editor a'), findsOneWidget);
    },
  );

  testWidgets(
    'empty filter keeps the list and today prompt with a clear action',
    (tester) async {
      var cleared = false;
      await mount(
        tester,
        DiaryPanes(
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

  for (final brightness in Brightness.values) {
    testWidgets(
      'desktop editor insert, mood, links and status in $brightness',
      (tester) async {
        final controller = MoodiaryEditorController();
        InsertItem? inserted;
        controller.insertItem = (item) => inserted = item;
        DiaryMood? picked;
        final diary = Diary.empty(type: .tiptap).copyWith(
          mood: .good,
          weather: const DiaryWeather(icon: '100', text: 'Sunny', temp: '18'),
        );
        await mount(
          tester,
          ProviderScope(
            overrides: [
              categoryControllerProvider.overrideWith(_StubCategories.new),
              placeControllerProvider.overrideWith(_StubPlaces.new),
              tagsByIdProvider.overrideWith((_) async => const {}),
            ],
            child: EditorPane(
              diary: diary,
              controller: controller,
              editing: true,
              lastSavedAt: DateTime(2026, 12, 13, 15, 42),
              incoming: 2,
              outgoing: 1,
              onChangeMood: (value) => picked = value,
              child: const Text('Body'),
            ),
          ),
          brightness: brightness,
        );
        expect(find.byType(MDockedPane), findsOneWidget);
        expect(find.text(l10n.desktop.savedAt(time: '15:42')), findsOneWidget);
        expect(find.text(l10n.desktop.related), findsOneWidget);
        expect(find.text('Sunny 18°C'), findsOneWidget);
        expect(find.text(l10n.desktop.writingShort), findsOneWidget);
        await tester.tap(find.byType(MoodGlyph));
        await tester.pumpAndSettle();
        expect(find.byType(MoodGlyph), findsNWidgets(6));
        expect(find.text(l10n.desktop.clearMood), findsOneWidget);
        await tester.tap(find.text(l10n.common.moodGreat));
        await tester.pumpAndSettle();
        expect(picked, DiaryMood.great);
        await tester.tap(find.text(l10n.editor.toolbar.insert));
        await tester.pumpAndSettle();
        expect(find.text(l10n.editor.toolbar.mediaAndFiles), findsOneWidget);
        await tester.tap(find.text(l10n.editor.toolbar.table));
        await tester.pumpAndSettle();
        expect(inserted, InsertItem.table);
      },
    );
  }

  testWidgets('dark Windows lock presents the keyboard hint and Hello', (
    tester,
  ) async {
    await mount(
      tester,
      DesktopLockView(
        reason: l10n.desktop.lockReasonLaunch,
        biometricAvailable: true,
        autoPromptBiometric: false,
        onVerified: () {},
      ),
      brightness: .dark,
    );
    expect(find.text(l10n.desktop.lockHint(key: 'Backspace')), findsOneWidget);
    expect(find.text(l10n.desktop.lockWindowsHelloTitle), findsOneWidget);
    expect(find.byType(MPinField), findsOneWidget);
  });

  testWidgets(
    'settings has independent routes and flat privacy lock controls',
    (tester) async {
      installTestPinCrypto();
      await AppLockPin.set('1234');
      await mount(tester, const DesktopSettingsView());
      await tester.tap(find.text(l10n.app.accentTitle));
      await tester.pumpAndSettle();
      expect(find.byType(DesktopAccentSettingsPage), findsOneWidget);

      await tester.tap(find.text(l10n.desktop.settingsDiaryAndEditor));
      await tester.pumpAndSettle();
      expect(find.byType(DesktopDiarySettingsPage), findsOneWidget);
      expect(find.byType(DesktopAccentSettingsPage), findsNothing);

      await tester.tap(find.text(l10n.desktop.settingsPrivacyAndLock));
      await tester.pumpAndSettle();
      expect(find.text(l10n.desktop.lockSectionAppLock), findsOneWidget);
      expect(find.text(l10n.desktop.lockEnableTitle), findsOneWidget);
      expect(find.text(l10n.desktop.idleLock), findsOneWidget);
      expect(find.text(l10n.desktop.lockOnSleepTitle), findsOneWidget);
      expect(find.text(l10n.desktop.lockOnSleepSubtitle), findsOneWidget);

      // Idle timeout MSelect persists to KV (1/5/15/30 min, default 5).
      await tester.tap(find.text(l10n.desktop.minutes(count: 5)));
      await tester.pumpAndSettle();
      expect(find.text(l10n.desktop.minutes(count: 1)), findsOneWidget);
      expect(find.text(l10n.desktop.minutes(count: 15)), findsOneWidget);
      expect(find.text(l10n.desktop.minutes(count: 30)), findsOneWidget);
      await tester.tap(find.text(l10n.desktop.minutes(count: 15)));
      await tester.pumpAndSettle();
      expect(MoodiaryKVs.desktopLockMinutes.get(), 15);

      // Lock on sleep switch persists to KV.
      expect(MoodiaryKVs.desktopLockOnSleep.get(), isTrue);
      await tester.tap(find.text(l10n.desktop.lockOnSleepTitle));
      await tester.pumpAndSettle();
      expect(MoodiaryKVs.desktopLockOnSleep.get(), isFalse);
    },
  );

  for (final platform in [TargetPlatform.macOS, TargetPlatform.windows]) {
    testWidgets('privacy settings shows platform biometric copy on $platform', (
      tester,
    ) async {
      installTestPinCrypto();
      await AppLockPin.set('1234');
      await mount(
        tester,
        const DesktopPrivacySettingsPage(biometricsSupported: true),
        platform: platform,
      );
      final expectedTitle = platform == TargetPlatform.macOS
          ? l10n.desktop.lockTouchIdTitle
          : l10n.desktop.lockWindowsHelloTitle;
      final expectedSubtitle = platform == TargetPlatform.macOS
          ? l10n.desktop.lockTouchIdSubtitle
          : l10n.desktop.lockWindowsHelloSubtitle;
      expect(find.text(l10n.desktop.lockChangePassword), findsOneWidget);

      expect(find.text(expectedTitle), findsOneWidget);
      expect(find.text(expectedSubtitle), findsNothing);
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets(
    'DesktopLockView uses MPinField, rejects wrong PIN, unlocks on valid PIN',
    (tester) async {
      installTestPinCrypto();
      await AppLockPin.set('1234');
      var unlocked = false;
      var bioCalled = false;
      await mount(
        tester,
        DesktopLockView(
          reason: l10n.desktop.lockReasonIdle(minutes: 5),
          biometricAvailable: true,
          autoPromptBiometric: false,
          onBiometric: () async {
            bioCalled = true;
            return false;
          },
          onVerified: () => unlocked = true,
        ),
        platform: TargetPlatform.macOS,
      );

      expect(find.text(l10n.desktop.lockTitle), findsOneWidget);
      expect(
        find.text(l10n.desktop.lockReasonIdle(minutes: 5)),
        findsOneWidget,
      );
      expect(find.byType(MPinField), findsOneWidget);
      expect(find.text(l10n.desktop.lockTouchIdTitle), findsOneWidget);

      await tester.tap(find.text(l10n.desktop.lockTouchIdTitle));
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
  );

  testWidgets(
    'idle lock resets on input, ignores focus/visibility, mounts DesktopLockView',
    (tester) async {
      await mount(
        tester,
        const IdleLock(
          timeout: Duration(minutes: 5),
          child: Center(child: Text('private')),
        ),
      );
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

  testWidgets(
    'idle lock honors external lock already active when timeout becomes non-null',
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
            return IdleLock(
              timeout: timeout,
              lockedNotifier: locked,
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
    expect(find.widgetWithIcon(MIconButton, LucideIcons.plus), findsOneWidget);
    expect(find.text(l10n.desktop.dropHint), findsOneWidget);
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
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('native drops reach only exposed targets', (tester) async {
    final files = <String>[];
    await mount(
      tester,
      ImageDropRegion(onFiles: files.addAll, child: const SizedBox.expand()),
    );
    desktopWindow.filesDropped(100, 100, ['first']);
    final context = tester.element(find.byType(ImageDropRegion));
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
    DiaryRepository? diaryRepository,
    TagRepository? delayedTags,
    ExportService? exportService,
    IBackupArchive? restore,
    DiaryShareHandler? share,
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
          recycleBinDiariesProvider.overrideWith(_Bin.new),
          diarySearchControllerProvider.overrideWith(_Search.new),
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
            builder: (_, child) =>
                DesktopWorkspace(router: router, child: child!),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DesktopSyncStatusButton), findsOneWidget);
    expect(find.byType(DiaryPanes), findsOneWidget);
    expect(find.byType(DesktopNoSelectionView), findsOneWidget);

    // Details toggle is visible but not active when no diary is selected.
    final detailsButton = tester.widget<MIconButton>(
      find.ancestor(
        of: find.byIcon(LucideIcons.panelRight),
        matching: find.byType(MIconButton),
      ),
    );
    expect(detailsButton.tone, MIconButtonTone.plain);
  }

  for (final platform in [TargetPlatform.macOS, TargetPlatform.windows]) {
    testWidgets(
      'narrow drawers preserve list, selection and dock preferences on $platform',
      (tester) async {
        await mountWorkspace(tester);
        tester.view.physicalSize = const Size(880, 600);
        await tester.pumpAndSettle();
        Future<void> toggle(LogicalKeyboardKey key) async {
          final mod = platform == TargetPlatform.macOS
              ? LogicalKeyboardKey.metaLeft
              : LogicalKeyboardKey.controlLeft;
          await tester.sendKeyDownEvent(mod);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(key);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyUpEvent(mod);
          await tester.pumpAndSettle();
        }

        expect(tester.getSize(find.byType(MNavRail)).width, MNavRail.width);
        expect(
          tester
              .widget<MWindowBarStatusButton>(
                find.byType(MWindowBarStatusButton),
              )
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
        await tester.tap(find.text(l10n.desktop.diaries).hitTestable());
        await tester.pumpAndSettle();
        expect(find.text(l10n.desktop.organize), findsNothing);
        await tester.tap(find.byType(DesktopDiaryTile).first);
        await tester.pumpAndSettle();
        final editor = find.byType(EditorPane);
        expect(tester.getSize(editor).width, closeTo(535, 1));
        expect(find.text(l10n.desktop.detailsTitle), findsWidgets);
        final before = tester.getRect(editor);
        await toggle(LogicalKeyboardKey.keyI);
        final inspector = find.descendant(
          of: editor,
          matching: find.byIcon(LucideIcons.x),
        );
        expect(inspector, findsOneWidget);
        expect(
          tester
              .getSize(
                find
                    .ancestor(of: inspector, matching: find.byType(MSurface))
                    .first,
              )
              .width,
          268,
        );
        expect(find.text(l10n.desktop.related), findsNWidgets(2));
        expect(tester.getRect(editor), before);
        expect(find.byType(DesktopDiaryTile), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(inspector, findsNothing);
        expect(MoodiaryKVs.desktopMetadataVisible.get(), isTrue);
        await tester.tap(find.text(l10n.desktop.detailsTitle));
        await tester.pumpAndSettle();
        expect(inspector, findsOneWidget);
        await tester.tapAt(const Offset(390, 300));
        await tester.pumpAndSettle();
        expect(inspector, findsNothing);
        await tester.tap(
          find
              .descendant(
                of: editor,
                matching: find.byIcon(LucideIcons.panelLeftClose),
              )
              .first,
        );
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
        expect(find.text(l10n.desktop.related), findsNWidgets(2));
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }

  testWidgets(
    'editor drag hides the footer until exit or drop without resizing',
    (tester) async {
      await mountWorkspace(tester);
      await tester.tap(find.widgetWithIcon(MIconButton, LucideIcons.plus));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final footer = find.text(l10n.desktop.draftFooter);
      final body = find.byType(EditorBody);
      final bounds = tester.getRect(body);
      final at = bounds.center;
      const paths = ['notes.pdf'];
      final controller = tester
          .widget<EditorPane>(find.byType(EditorPane))
          .controller;
      final insert = controller.insertFile;
      controller.insertFile = (_, _) async {};
      expect(footer, findsOneWidget);
      for (final drop in [false, true]) {
        desktopWindow.dragEntered(at.dx, at.dy, paths);
        await tester.pump();
        expect(find.byType(MDropZone), findsOneWidget);
        expect(footer, findsNothing);
        expect(tester.getRect(body), bounds);
        if (drop) {
          desktopWindow.filesDropped(at.dx, at.dy, paths);
        } else {
          desktopWindow.dragExited();
        }
        await tester.pump();
        expect(find.byType(MDropZone), findsNothing);
        expect(footer, findsOneWidget);
        expect(tester.getRect(body), bounds);
      }
      controller.insertFile = insert;
    },
  );

  testWidgets(
    'native hover changes targets and import works over an open editor',
    (tester) async {
      await mountWorkspace(tester);
      await tester.tap(find.byType(DesktopDiaryTile).first);
      await tester.pumpAndSettle();
      final at = tester.getCenter(find.byType(EditorPane));
      const media = ['photo.HEIC', 'sound.m4a', 'notes.pdf'];
      desktopWindow.dragEntered(at.dx, at.dy, media);
      await tester.pump();
      expect(find.text(l10n.desktop.dropInsert(count: 3)), findsOneWidget);
      expect(find.text('notes.pdf'), findsOneWidget);
      desktopWindow.dragUpdated(150, 150, media);
      await tester.pump();
      expect(find.text(l10n.desktop.dropToEditor), findsOneWidget);
      expect(find.byType(MDropZone), findsNothing);
      desktopWindow.dragExited();
      final controller = tester
          .widget<EditorPane>(find.byType(EditorPane))
          .controller;
      final insert = controller.insertFile;
      final inserted = <(InsertItem, String)>[];
      controller.insertFile = (kind, path) async => inserted.add((kind, path));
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
      expect(find.text(l10n.desktop.dropMarkdown(count: 2)), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      desktopWindow.dragUpdated(at.dx, at.dy, md);
      await tester.pump();
      expect(find.byType(MDropZone), findsNothing);
      desktopWindow.dragExited();
      desktopWindow.dragEntered(at.dx, at.dy, ['backup.zip']);
      await tester.pump();
      expect(find.text(l10n.desktop.dropRestore), findsOneWidget);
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
            .importPaths,
        md,
      );
    },
  );

  testWidgets(
    'dark high contrast purge keeps the warning legible and Enter cancels',
    (tester) async {
      await mountWorkspace(tester, brightness: .dark, contrast: 1);
      await tester.tap(find.text(l10n.app.recycle));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.diary.recyclePurgeConfirm));
      await tester.pumpAndSettle();
      final title = find.text(l10n.diary.recyclePurgeTitle);
      final colors = tester.element(title).theme.colors;
      expect(colors.raised.toARGB32(), 0xff191919);
      expect(tester.widget<Text>(title).style?.color?.toARGB32(), 0xffffffff);
      expect(
        tester
            .widget<Icon>(find.byIcon(LucideIcons.triangleAlert))
            .color
            ?.toARGB32(),
        0xffffd1d9,
      );
      expect(colors.danger.onSolid.toARGB32(), 0xff111111);
      expect(colors.textMuted.toARGB32(), 0xffeeeeee);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(title, findsNothing);
      expect(find.text('Trash 1'), findsWidgets);
    },
  );

  group('organizer workspace', () {
    const platforms = TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.windows,
    });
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
      await tester.tap(find.text(l10n.desktop.showInDiaries));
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
      final mod = defaultTargetPlatform == TargetPlatform.macOS
          ? LogicalKeyboardKey.metaLeft
          : LogicalKeyboardKey.controlLeft;
      await tester.sendKeyDownEvent(mod);
      if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(key);
      if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(mod);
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
      final old = FileSelectorPlatform.instance;
      FileSelectorPlatform.instance = _SavePanel()
        ..result.complete(FileSaveLocation(target.path));
      addTearDown(() => FileSelectorPlatform.instance = old);
      const mac = BasicMessageChannel<Object?>(
        'dev.flutter.pigeon.moodiary_desktop.MacExportHost.replacementDirectory',
        MacExportHost.pigeonChannelCodec,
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
      final context = tester.element(find.byType(DiaryPanes));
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
          saveFile: (_, name, guard) =>
              saveDiaryExport(source, name, canDeliver: guard),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.desktop.saveFile));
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
        final old = FileSelectorPlatform.instance;
        final panel = _SavePanel();
        FileSelectorPlatform.instance = panel;
        addTearDown(() => FileSelectorPlatform.instance = old);
        final categories = CategoryRepository(db);
        addTearDown(categories.dispose);
        final service = _DelayedExport(repo, categories, tags, places);
        await mountWorkspace(tester, database: db, exportService: service);
        unawaited(
          exportDesktopDiaries(tester.element(find.byType(DiaryPanes)), {
            'Outside',
          }),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(l10n.desktop.saveFile));
        service.pending.complete(
          ExportOutcome(path: source.path, diaryCount: 1),
        );
        await tester.pump();
        expect(panel.suggestedName, 'entry.png');
        desktopWindow.setLocked(true, fromSleep: true);
        await tester.pump();
        expect(find.byType(DesktopLockView), findsOneWidget);
        panel.result.complete(FileSaveLocation(target.path));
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
          unawaited(
            exportDesktopDiaries(
              tester.element(find.byType(DiaryPanes)),
              {'Outside'},
              copyImage: (_) => delivered = true,
              saveFile: (_, _, _) async => delivered = true,
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.text(copy ? l10n.media.copyImage : l10n.desktop.saveFile),
          );
          await tester.pump();
          expect(service.started, isTrue);
          final sheet = tester.element(find.byType(DesktopDiaryExport));
          if (copy) {
            desktopWindow.setLocked(true, fromSleep: true);
          } else {
            final timeout = tester
                .widget<IdleLock>(find.byType(IdleLock))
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
          expect(find.byType(DesktopDiaryExport), findsOneWidget);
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
        final mac = defaultTargetPlatform == TargetPlatform.macOS;
        if (mac) {
          final recycle = menuItem(4, l10n.desktop.recycleDiary);
          expect(recycle['enabled'], isTrue);
          expect(recycle['shortcutTrigger'], isNull);
          expect(recycle['shortcutCharacter'], isNull);
          await chord(tester, LogicalKeyboardKey.arrowDown);
        } else {
          await chord(tester, LogicalKeyboardKey.home);
        }
        await chord(
          tester,
          mac ? LogicalKeyboardKey.backspace : LogicalKeyboardKey.delete,
        );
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
        nav.settings(DesktopSettingsView.privacy);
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
        expect(path(), DesktopSettingsView.privacy);
        if (defaultTargetPlatform == TargetPlatform.macOS) {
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
          expect(path(), DesktopSettingsView.privacy);
        }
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
          navigation.editorCommand!(.copy);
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
          navigation.editorCommand!(.copy);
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

    testWidgets(
      'quit waits for keyboard recycling to finish the second visibility update',
      (tester) async {
        final paused = _PausedDiaries(db);
        addTearDown(paused.dispose);
        await repo.insertADiary(_entry('Second'), index: .skip);
        await mountWorkspace(tester, database: db, diaryRepository: paused);
        final pause = Completer<void>();
        var writes = 0;
        paused.beforeWrite = () async {
          if (++writes == 2) await pause.future;
        };
        await tester.tap(find.byIcon(LucideIcons.listChecks));
        await tester.pumpAndSettle();
        await chord(tester, LogicalKeyboardKey.keyA);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(
          defaultTargetPlatform == TargetPlatform.macOS
              ? LogicalKeyboardKey.backspace
              : LogicalKeyboardKey.delete,
        );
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
      await tester.tap(find.text(l10n.desktop.selectAll));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.desktop.batchTags));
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
          final key = defaultTargetPlatform == TargetPlatform.macOS
              ? LogicalKeyboardKey.backspace
              : LogicalKeyboardKey.delete;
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
                  find.widgetWithText(MButton, l10n.desktop.recycleDiary),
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
      await tester.tap(find.text(l10n.desktop.selectAll));
      await tester.pumpAndSettle();
      final recycle = find.widgetWithText(MButton, l10n.desktop.recycleDiary);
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
          await copyDiaryText(tester.element(find.byType(DesktopShell)), id);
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
            tester.element(find.byType(DiaryPanes)),
            listen: false,
          );
          await tester.tap(find.byIcon(LucideIcons.listChecks));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Outside'));
          await tester.pumpAndSettle();
          await tester.tap(find.text(l10n.desktop.batchTags));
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
      final panes = tester.widget<DiaryPanes>(find.byType(DiaryPanes));
      expect(panes.more, isTrue);
      final loaded = panes.rows.map((r) => r.id).toSet();
      await chord(tester, LogicalKeyboardKey.keyA);
      expect(container.read(diarySelectionProvider), loaded);
      await tester.tap(find.text(l10n.desktop.selectAll));
      await tester.pumpAndSettle();
      expect(container.read(diarySelectionProvider), loaded);
      await tester.pumpWidget(const SizedBox());
    }, variant: platforms);

    testWidgets(
      'keyboard range crosses a page, shrinks and recycles with undo',
      (tester) async {
        await paged(tester);
        DiaryPanes panes() =>
            tester.widget<DiaryPanes>(find.byType(DiaryPanes));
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
        await tester.sendKeyEvent(
          defaultTargetPlatform == TargetPlatform.macOS
              ? LogicalKeyboardKey.backspace
              : LogicalKeyboardKey.delete,
        );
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
          navigation.settings(ExportRoute.path);
          await tester.pumpAndSettle();
          await tester.tap(find.text(l10n.export.restoreFromBackup));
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
        variant: TargetPlatformVariant.only(TargetPlatform.windows),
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
        await tester.tap(find.text(l10n.desktop.recycleDiary));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 3));
        final saved = (await repo.getDiaryByBusinessId('Before'))!;
        expect(saved.show, fail);
        expect(saved.contentText, fail ? 'Before' : 'After');
        await section(tester, .diaries);
        expect(find.byType(DiaryPage), fail ? findsOneWidget : findsNothing);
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
        await tester.tap(find.text(l10n.desktop.selectAll));
        await tester.pumpAndSettle();
        expect(container.read(diarySelectionProvider), {
          'Outside',
          'One',
          'Two',
        });
        await section(tester, .places);
        for (final count in [2, 1]) {
          expect(find.byType(DesktopDiaryTile), findsNWidgets(count));
          await organizerAction(tester, l10n.desktop.recycleDiary);
          expect(container.read(diarySelectionProvider), hasLength(count));
        }
        await section(tester, .diaries);
        expect(container.read(diarySelectionProvider), {'Outside'});
        expect(
          find.text(l10n.desktop.selectedEntries(count: 1)),
          findsOneWidget,
        );
        expect(
          tester
              .widget<MButton>(
                find.widgetWithText(MButton, l10n.desktop.batchTags),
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
      await tester.tap(find.text(l10n.desktop.writeDiary));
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
        expect(find.byType(DiaryPage), findsNothing);
        expect(container.read(provider.exists), isTrue);
        expect(container.read(provider).requireValue.id, draft.id);
        expect(await repo.getDiaryByBusinessId(draft.id), isNull);
        await tester.tap(find.text(l10n.desktop.done));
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
          await tester.tap(find.text(l10n.desktop.writeDiary));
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
        await organizerAction(tester, l10n.desktop.copyText);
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
          await organizerAction(tester, l10n.desktop.recycleDiary);
          await section(tester, .diaries);
          expect((await repo.getDiaryByBusinessId('Inside'))!.show, fail);
          expect(container.read(diarySelectionProvider), {
            'Outside',
            if (fail) 'Inside',
          });
          expect(
            find.text(l10n.desktop.selectedEntries(count: fail ? 2 : 1)),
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
          await tester.tap(find.text(l10n.desktop.showInDiaries));
          await tester.pumpAndSettle();
          DiaryPanes panes() =>
              tester.widget<DiaryPanes>(find.byType(DiaryPanes));
          expect(panes().rows, hasLength(30));
          await tester.tap(find.byIcon(LucideIcons.listChecks));
          await tester.pumpAndSettle();
          await tester.tap(find.text(l10n.desktop.selectAll));
          await tester.pumpAndSettle();
          expect(panes().selection, hasLength(30));
          pages.fail = fail;
          await tester.tap(find.text(l10n.desktop.recycleDiary));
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
        tester.widget<DiaryPage>(find.byType(DiaryPage)).diaryId,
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
            await tester.tap(find.text(l10n.desktop.showInDiaries));
            await tester.pumpAndSettle();
          }
          DiaryPanes panes() =>
              tester.widget<DiaryPanes>(find.byType(DiaryPanes));
          final month = find.text(
            formatDesktopMonthGroup(
              tester.element(find.byType(DiaryPanes)),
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
      expect(tester.widget<DiaryPage>(find.byType(DiaryPage)).diaryId, 'd1');
      nav.select(.tags);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.desktop.showInDiaries));
      await tester.pumpAndSettle();
      expect(
        tester.widget<DiaryPanes>(find.byType(DiaryPanes)).filterName,
        '#Sample',
      );
      nav.select(.tags);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.desktop.writeDiary));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(DiaryPage)),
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

  testWidgets('calendar year opens a specific day in the month grid', (
    tester,
  ) async {
    await mountWorkspace(tester);
    await tester.tap(find.text(l10n.app.meCalendar));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.insights.year));
    await tester.pumpAndSettle();
    final date = DateTime(DateTime.now().year);
    await tester.tap(find.byKey(ValueKey(date)));
    await tester.pumpAndSettle();
    final cell = find.byKey(ValueKey(date));
    expect(cell, findsOneWidget);
    expect(
      find.text(formatDesktopMonthDayWeekday(tester.element(cell), date)),
      findsOneWidget,
    );
  });

  testWidgets('calendar changes days, opens entries and dates a new draft', (
    tester,
  ) async {
    await mountWorkspace(tester, brightness: .dark);
    await tester.tap(find.text(l10n.app.meCalendar));
    await tester.pumpAndSettle();
    expect(find.text(l10n.desktop.noDiaryToday), findsOneWidget);
    final now = DateTime.now();
    final other = DateTime(now.year, now.month, now.day == 1 ? 2 : 1);
    await tester.tap(find.byKey(ValueKey(other)));
    await tester.pumpAndSettle();
    expect(find.text('Calendar entry'), findsNWidgets(2));
    await tester.tap(find.text('Calendar entry').last);
    await tester.pumpAndSettle();
    expect(tester.widget<DiaryPage>(find.byType(DiaryPage)).diaryId, 'd1');
    await tester.tap(find.text(l10n.app.meCalendar));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(ValueKey(other)),
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.desktop.writeOnDay));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(DiaryPage)),
    );
    final draft = container
        .read(editControllerProvider(null, defaultType: .tiptap))
        .requireValue;
    expect(draft.time.toLocal().day, other.day);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'quick search preserves calendar and opens a read-only filtered result',
    (tester) async {
      MoodiaryKVs.searchHistory.set(['Coast']);
      await mountWorkspace(tester, brightness: .dark);
      await tester.tap(find.text(l10n.app.meCalendar));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(MField));
      await tester.pumpAndSettle();
      expect(find.text(l10n.desktop.recentSearches), findsOneWidget);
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
      expect(find.text(l10n.desktop.noDiaryToday), findsOneWidget);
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
      await tester.tap(find.text(l10n.desktop.allTime));
      await tester.pumpAndSettle();
      expect(find.text(l10n.desktop.openDiary), findsOneWidget);
      await tester.tap(find.byIcon(LucideIcons.arrowLeft));
      await tester.pumpAndSettle();
      expect(find.text(l10n.desktop.noDiaryToday), findsOneWidget);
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
      tester.widget<DiaryPage>(find.byType(DiaryPage)).diaryId,
      'Another Sample',
    );
  });

  testWidgets(
    'Windows clear confirmation at minimum size puts delete before cancel',
    (tester) async {
      await mountWorkspace(tester);
      await tester.tap(find.text(l10n.app.meCalendar));
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(880, 600);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(LucideIcons.trash2));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.diary.recycleClearConfirm));
      await tester.pumpAndSettle();
      final dialog = find.text(l10n.diary.recycleClearTitle);
      final cancel = tester.element(dialog).muiL10n.cancel;
      expect(
        tester.getCenter(find.text(l10n.diary.recycleClearConfirm).last).dx,
        lessThan(tester.getCenter(find.text(cancel)).dx),
      );
      await tester.tap(find.text(cancel));
      await tester.pumpAndSettle();
      expect(find.text('Trash 1'), findsOneWidget);
      await tester.tap(find.text(l10n.diary.recyclePurgeConfirm));
      await tester.pumpAndSettle();
      expect(find.text(l10n.diary.recyclePurgeTitle), findsOneWidget);
      expect(find.text('Trash 1'), findsWidgets);
      expect(
        tester.getCenter(find.text(l10n.diary.recyclePurgeConfirm).last).dx,
        lessThan(tester.getCenter(find.text(cancel)).dx),
      );
      await tester.tap(find.text(cancel));
      await tester.pumpAndSettle();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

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
      expect(find.text(l10n.desktop.selectedEntries(count: 3)), findsOneWidget);
      await tester.tap(find.text('Trash 2').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.desktop.restoreCount(count: 2)));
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
      expect(find.text(l10n.desktop.related), findsNWidgets(2));
      await tester.ensureVisible(find.text('Linked entry'));
      await tester.tap(find.text('Linked entry'));
      await tester.pumpAndSettle();
      expect(tester.widget<DiaryPage>(find.byType(DiaryPage)).diaryId, 'd2');
      await tester.tap(find.widgetWithIcon(MIconButton, LucideIcons.plus));
      await tester.pump();
      // The focused draft has a blinking caret and the shell has an idle lock.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(l10n.desktop.draftWaiting), findsOneWidget);
      expect(find.text(l10n.desktop.draftFooter), findsOneWidget);
      expect(find.text(l10n.desktop.attachmentHint), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is MTooltip && widget.message == l10n.diary.autoSaved,
        ),
        findsOneWidget,
      );
      expect(find.text('Linked entry'), findsNothing);
    },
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
    await tester.tap(find.text(l10n.desktop.photoCards));
    await tester.pumpAndSettle();
    expect(tester.widget<DiaryPanes>(find.byType(DiaryPanes)).cards, isTrue);
    await tester.tap(find.text(l10n.desktop.ungroup));
    await tester.pumpAndSettle();
    expect(tester.widget<DiaryPanes>(find.byType(DiaryPanes)).grouped, isFalse);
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

  for (final platform in [TargetPlatform.macOS, TargetPlatform.windows]) {
    testWidgets(
      'shortcut sheet toggles and uses platform labels on $platform',
      (tester) async {
        await mountWorkspace(tester);
        final mac = platform == TargetPlatform.macOS;
        final modifier = mac
            ? LogicalKeyboardKey.metaLeft
            : LogicalKeyboardKey.controlLeft;
        Future<void> toggle() async {
          await tester.sendKeyDownEvent(modifier);
          await tester.sendKeyEvent(LogicalKeyboardKey.slash);
          await tester.sendKeyUpEvent(modifier);
          await tester.pumpAndSettle();
        }

        final commands = [
          l10n.desktop.insertImage,
          l10n.desktop.recordAudio,
          l10n.desktop.insertLink,
          l10n.desktop.addTag,
        ];
        void expectCommands() {
          for (final label in commands) {
            expect(find.text(label), findsOneWidget);
          }
          expect(find.text('[['), findsOneWidget);
        }

        await toggle();
        expectCommands();
        expect(find.text(l10n.desktop.shortcuts), findsOneWidget);
        expect(find.text(mac ? '⌘⇧P' : 'Ctrl+Shift+P'), findsOneWidget);
        expect(find.text(mac ? '⌘⇧T' : 'Ctrl+Shift+T'), findsOneWidget);
        expect(find.text(mac ? '⌘9' : 'Ctrl+9'), findsOneWidget);
        expect(find.text(mac ? '⌃⌘S' : 'Ctrl+\\'), findsOneWidget);
        await toggle();
        expect(find.text(l10n.desktop.shortcuts), findsNothing);
        await toggle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text(l10n.desktop.shortcuts), findsNothing);
        if (mac) {
          final bar = tester.widget<PlatformMenuBar>(
            find.byType(PlatformMenuBar),
          );
          expect(bar.menus.length, 7);
          final entries = bar.menus[4] as PlatformMenu;
          final items = [
            for (final item in entries.menus)
              if (item is PlatformMenuItemGroup) ...item.members else item,
          ];
          expect(items.map((item) => item.label), containsAll(commands));
          expect(
            items
                .singleWhere((item) => item.label == l10n.desktop.insertLink)
                .shortcut,
            isNull,
          );
          final help = bar.menus.last as PlatformMenu;
          expect(
            help.menus.map((m) => m.label),
            contains(l10n.desktop.showDataFinder),
          );
        } else {
          await tester.sendKeyEvent(LogicalKeyboardKey.altLeft);
          await tester.pumpAndSettle();
          await tester.tap(find.text(l10n.desktop.diaries).last);
          await tester.pumpAndSettle();
          expectCommands();
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
          await tester.pumpAndSettle();
          expect(find.text(l10n.desktop.help), findsOneWidget);
          await tester.tap(find.text(l10n.desktop.help));
          await tester.pumpAndSettle();
          expect(find.text(l10n.desktop.showDataExplorer), findsOneWidget);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
        }
      },
      variant: TargetPlatformVariant.only(platform),
    );

    testWidgets('settings shortcut, dismissal and focus on $platform', (
      tester,
    ) async {
      await mountWorkspace(tester);
      final modifier = platform == TargetPlatform.macOS
          ? LogicalKeyboardKey.metaLeft
          : LogicalKeyboardKey.controlLeft;
      Future<void> command(LogicalKeyboardKey key) async {
        await tester.sendKeyDownEvent(modifier);
        await tester.sendKeyEvent(key);
        await tester.sendKeyUpEvent(modifier);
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
    }, variant: TargetPlatformVariant.only(platform));
  }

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
      Focus.of(tester.element(find.text(l10n.desktop.syncOff))).requestFocus();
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
            trigger: .manual,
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
          trigger: .manual,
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
    expect(find.text(l10n.desktop.syncLiveLog), findsOneWidget);

    controller.update(
      const SyncStatus(health: .unreachable, healthDetail: 'HTTP 503'),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<MWindowBarStatusButton>(trigger).tone,
      MWindowBarStatusTone.danger,
    );
    expect(find.text('HTTP 503'), findsOneWidget);
    await tester.tap(find.text(l10n.desktop.syncRetry));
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
            trigger: .manual,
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
      expect(find.text(l10n.desktop.syncEncryptionSettings), findsOneWidget);
      expect(find.text(l10n.sync.keyGuardMessageMismatch), findsNothing);
      expect(find.text(l10n.sync.keyGuardConfirm), findsNothing);
    }
    controller.update(const SyncStatus(health: .authFailed));
    await tester.pumpAndSettle();
    expect(find.text(l10n.sync.healthAuthFailed), findsOneWidget);
    await tester.tap(find.text(l10n.desktop.syncCheckConfig));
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
    expect(find.text(l10n.desktop.syncReconnect), findsOneWidget);
    expect(find.text(l10n.desktop.syncLan), findsOneWidget);
    expect(find.text(l10n.desktop.syncRetry), findsNothing);
  });

  testWidgets(
    'sync opens settings directly and lock preserves the selected route',
    (tester) async {
      await mountWorkspace(tester);
      final modal = find.byType(DesktopSettingsView);
      await tester.tap(find.byType(DesktopSyncStatusButton));
      await tester.pumpAndSettle();
      expect(find.byType(DesktopBackupSyncPage), findsOneWidget);
      final nav = DesktopScope.of(tester.element(find.byType(DesktopShell)));
      nav.settings(AboutRoute.path);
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
      nav.settings(DesktopSettingsView.privacy);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.desktop.lockChangePassword));
      await tester.pumpAndSettle();
      expect(find.byType(MPinField), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(MPinField), findsNothing);
      expect(modal, findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  for (final platform in [TargetPlatform.windows, TargetPlatform.macOS]) {
    testWidgets('File menu verifies the app PIN before LAN send on $platform', (
      tester,
    ) async {
      installTestPinCrypto();
      await AppLockPin.set('1234');
      final routes = <String?>[];
      final anchor = GlobalKey();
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
          menuAnchor: anchor,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(key: anchor, width: 30, height: 30),
          ),
        ),
        platform: platform,
      );
      Future<void> invoke() async {
        if (platform == TargetPlatform.macOS) {
          final bar = tester.widget<PlatformMenuBar>(
            find.byType(PlatformMenuBar),
          );
          final file = bar.menus[1] as PlatformMenu;
          final lan = file.menus.whereType<PlatformMenu>().firstWhere(
            (m) => m.label == l10n.sync.lanSection,
          );
          lan.menus.first.onSelected!();
        } else {
          await tester.sendKeyEvent(LogicalKeyboardKey.altLeft);
          await tester.pumpAndSettle();
          await tester.tap(find.text(l10n.media.typeFile));
          await tester.pumpAndSettle();
          await tester.tap(find.text(l10n.sync.lanSendTitle));
        }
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
    }, variant: TargetPlatformVariant.only(platform));

    testWidgets('primary shortcuts on $platform', (tester) async {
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
              MKeys.primary(LogicalKeyboardKey.keyK, platform: platform): () =>
                  events.add("edit link"),
            },
            child: const Focus(autofocus: true, child: SizedBox.expand()),
          ),
        ),
        platform: platform,
      );
      final modifier = platform == TargetPlatform.macOS
          ? LogicalKeyboardKey.metaLeft
          : LogicalKeyboardKey.controlLeft;
      await tester.sendKeyDownEvent(modifier);
      for (final key in [
        LogicalKeyboardKey.keyK,
        LogicalKeyboardKey.keyF,
        LogicalKeyboardKey.keyN,
        LogicalKeyboardKey.comma,
        ...DesktopSection.keys,
      ]) {
        await tester.sendKeyEvent(key);
      }
      await tester.sendKeyUpEvent(modifier);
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
    }, variant: TargetPlatformVariant.only(platform));
  }
}
