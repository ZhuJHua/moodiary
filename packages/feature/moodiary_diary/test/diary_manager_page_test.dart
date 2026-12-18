import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/presentation/controllers/diary_controller.dart';
import 'package:moodiary_diary/src/presentation/manager/diary_manager_page.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';

import 'support/pump.dart';

class _FakeDiaryRepository extends Fake implements DiaryRepository {
  _FakeDiaryRepository(Iterable<Diary> initial)
    : stored = {for (final d in initial) d.id: d};

  final Map<String, Diary> stored;
  final events = StreamController<DiaryEvent>.broadcast(sync: true);
  int setVisibilityCalls = 0;
  Completer<void>? deleteGate;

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
    String? placeId,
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
}

void main() {
  testWidgets(
    'changing category clears the checked rows and keeps one filter',
    (tester) async {
      final category = Category(
        id: 'travel',
        categoryName: 'Travel',
        lastModified: DateTime(2026),
      );
      final diary = diarySummaryFromDiary(Diary.empty(type: .tiptap));
      final page = DiaryListState(
        items: [diary],
        sort: .timeDesc,
        hasMore: false,
      );
      await tester.pumpWidget(
        muiTestApp(
          const DiaryManagerPage(),
          overrides: [
            orderedCategoriesProvider.overrideWithValue(.data([category])),
            diaryControllerProvider.overrideWithBuild((ref, notifier) => page),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final row = find.byType(MListTile);
      final action = find.ancestor(
        of: find.byTooltip(l10n.diary.managerBatchRecycle),
        matching: find.byType(MIconButton),
      );
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(action, findsOneWidget);
      expect(find.text(l10n.diary.managerSelected(count: 1)), findsOneWidget);

      for (final label in ['Travel', 'Travel', l10n.diary.managerAll]) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(tester.widget<MListTile>(row).value, isFalse);
        expect(action, findsNothing);
        expect(
          tester
              .widgetList<MChip>(find.byType(MChip))
              .where((chip) => chip.selected)
              .single
              .label,
          label,
        );
      }
    },
  );

  testWidgets(
    'batch recycle guards re-entrancy and undo refreshes restored tail items',
    (tester) async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      final base = DateTime(2026, 6, 1);
      final seeded = [
        for (var i = 0; i < 31; i++)
          Diary.empty(type: .tiptap).copyWith(
            id: 'd-${i.toString().padLeft(2, '0')}',
            time: base.subtract(Duration(hours: i)),
            content: TiptapContent.wrapPlainText('Entry $i'),
            contentText: 'Entry $i',
          ),
      ];
      final tailId = seeded[29].id;
      final repo = _FakeDiaryRepository(seeded);
      final gate = Completer<void>();
      repo.deleteGate = gate;
      addTearDown(repo.events.close);

      await tester.pumpWidget(
        muiTestApp(
          const DiaryManagerPage(),
          wrapScaffold: false,
          overrides: [
            diaryRepositoryProvider.overrideWithValue(repo),
            orderedCategoriesProvider.overrideWithValue(const AsyncData([])),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(DiaryManagerPage)),
        listen: false,
      );
      final provider = diaryControllerProvider();
      expect(container.read(provider).value!.hasMore, isTrue);
      expect(container.read(provider).value!.items.last.id, tailId);

      final tailTile = find.text('Entry 29');
      await tester.scrollUntilVisible(
        tailTile,
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(tailTile);
      await tester.pumpAndSettle();

      final action = find.ancestor(
        of: find.byTooltip(l10n.diary.managerBatchRecycle),
        matching: find.byType(MIconButton),
      );
      expect(tester.widget<MIconButton>(action).onPressed, isNotNull);

      await tester.tap(action);
      await tester.pump();
      expect(tester.widget<MIconButton>(action).onPressed, isNull);
      await tester.tap(action, warnIfMissed: false);
      await tester.pump();
      expect(repo.setVisibilityCalls, 1);

      gate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(action, findsNothing);
      expect(
        container.read(provider).value!.items.any((item) => item.id == tailId),
        isFalse,
      );

      await tester.tap(find.text(l10n.common.undo));
      await tester.pumpAndSettle();
      expect(
        container.read(provider).value!.items.any((item) => item.id == tailId),
        isTrue,
      );
      await tester.scrollUntilVisible(
        tailTile,
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(tailTile, findsOneWidget);
    },
  );

  testWidgets(
    'selections made during batch recycle stay selected and leaving page still shows undo',
    (tester) async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      final base = DateTime(2026, 6, 1);
      final seeded = [
        Diary.empty(type: .tiptap).copyWith(
          id: 'd-0',
          time: base,
          content: TiptapContent.wrapPlainText('Alpha'),
          contentText: 'Alpha',
        ),
        Diary.empty(type: .tiptap).copyWith(
          id: 'd-1',
          time: base.subtract(const Duration(hours: 1)),
          content: TiptapContent.wrapPlainText('Beta'),
          contentText: 'Beta',
        ),
      ];
      final repo = _FakeDiaryRepository(seeded);
      final gate1 = Completer<void>();
      repo.deleteGate = gate1;
      addTearDown(repo.events.close);

      await tester.pumpWidget(
        muiTestApp(
          Builder(
            builder: (context) => Center(
              child: MButton(
                label: 'Open Manager',
                onPressed: () => Navigator.of(context).push(
                  MPageRoute<void>(builder: (_) => const DiaryManagerPage()),
                ),
              ),
            ),
          ),
          wrapScaffold: false,
          overrides: [
            diaryRepositoryProvider.overrideWithValue(repo),
            orderedCategoriesProvider.overrideWithValue(const AsyncData([])),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open Manager'));
      await tester.pumpAndSettle();

      // Start deleting Alpha, then select Beta while Alpha deletion is in flight.
      await tester.tap(find.text('Alpha'));
      await tester.pumpAndSettle();
      final action = find.ancestor(
        of: find.byTooltip(l10n.diary.managerBatchRecycle),
        matching: find.byType(MIconButton),
      );
      await tester.tap(action);
      await tester.pump();
      await tester.tap(find.text('Beta'));
      await tester.pump();

      gate1.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      // Beta remains selected (not wiped by _selected.clear).
      expect(find.text(l10n.diary.managerSelected(count: 1)), findsOneWidget);

      // Now delete Beta and pop DiaryManagerPage before deletion finishes.
      final gate2 = Completer<void>();
      repo.deleteGate = gate2;
      await tester.tap(action);
      await tester.pump();
      Navigator.of(tester.element(find.byType(DiaryManagerPage))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(DiaryManagerPage), findsNothing);

      gate2.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      // Undo snackbar is still shown on the root overlay after leaving the page.
      expect(find.text(l10n.common.undo), findsOneWidget);
      await tester.tap(find.text(l10n.common.undo));
      await tester.pumpAndSettle();
      expect(repo.stored['d-1']!.show, isTrue);
    },
  );
}
