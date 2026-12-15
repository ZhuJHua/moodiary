import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_desktop/app/settings/appearance_settings.dart';
import 'package:moodiary_desktop/app/settings/desktop_settings_view.dart';
import 'package:moodiary_desktop/app/settings/diary_settings.dart';
import 'package:moodiary_desktop/app/settings/privacy_settings.dart';
import 'package:moodiary_desktop/app/shell/commands.dart';
import 'package:moodiary_desktop/app/shell/desktop_dates.dart';
import 'package:moodiary_desktop/app/shell/desktop_lock_view.dart';
import 'package:moodiary_desktop/app/shell/desktop_shell.dart';
import 'package:moodiary_desktop/app/shell/desktop_workspace.dart';
import 'package:moodiary_desktop/app/shell/diary_workspace.dart';
import 'package:moodiary_desktop/app/shell/editor_pane.dart';
import 'package:moodiary_desktop/app/shell/idle_lock.dart';
import 'package:moodiary_desktop/app/shell/navigation.dart';
import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:moodiary_desktop/app/window/image_transfer.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:mui/testing.dart';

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
  }) => DiaryListState(items: const [], sort: .timeDesc, hasMore: false);
}

class _PopulatedDiaryList extends DiaryController {
  @override
  DiaryListState build({
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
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
        moodiaryRoute(
          path: ImportMarkdownRoute.path,
          builder: (_, state) => Text(state.params['file_path'] as String),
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
    expect(find.text('entry.md'), findsOneWidget);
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
          tagCatalogProvider.overrideWith(
            (_) async => (
              byId: <String, Tag>{},
              usage: <TagUsage>[(name: 'Sample', count: 3, lastUsed: null)],
            ),
          ),
          placeFootprintsProvider.overrideWith((_) async => const {}),
          diaryControllerProvider().overrideWith(_PopulatedDiaryList.new),
          diaryControllerProvider(uncategorized: true)
              .overrideWith(_EmptyDiaryList.new),
          diaryRepositoryProvider.overrideWithValue(_WorkspaceRepository()),
          filePickerProvider.overrideWithValue(
            NativeFilePicker(onImagesSkipped: (_) {}),
          ),
          secretKvProvider(MoodiarySecureKVs.qweatherKey)
              .overrideWithValue(const AsyncData(null)),
          categoryControllerProvider.overrideWith(_StubCategories.new),
          placeControllerProvider.overrideWith(_StubPlaces.new),
          tagsByIdProvider.overrideWith((_) async => const {}),
          dashboardControllerProvider.overrideWith(_StubDashboard.new),
          categoryDiaryCountsProvider.overrideWith(
            (_) async => (byCategory: const <String, int>{}, total: 1),
          ),
          syncBackendReadyProvider.overrideWith((_) async => false),
        ],
        child: TranslationProvider(
          child: MuiApp.router(
            theme: buildMuiTheme(
              brightness: brightness,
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
      expect(tester.getRect(modal), const Rect.fromLTWH(190, 100, 820, 600));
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
      expect(tester.getRect(modal), const Rect.fromLTWH(30, 24, 820, 552));
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(modal, findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets(
    'sync opens settings directly and lock preserves the selected route',
    (tester) async {
      await mountWorkspace(tester);
      final modal = find.byType(DesktopSettingsView);
      await tester.tap(find.byType(DesktopSyncStatusButton));
      await tester.pumpAndSettle();
      expect(find.byType(BackupSyncPage), findsOneWidget);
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
      ]);
    }, variant: TargetPlatformVariant.only(platform));
  }
}
