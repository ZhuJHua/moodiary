import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:mui/mui.dart';

import 'support/pump.dart';

class _MultiMonthRepo extends Fake implements DiaryRepository {
  _MultiMonthRepo({List<(int year, int month, int count)>? spec})
    : rows = [
        for (final (year, month, count) in spec ?? _defaultSpec)
          for (var i = 0; i < count; i++)
            Diary.empty(type: .tiptap).copyWith(
              id: '$year-$month-$i',
              content: TiptapContent.wrapPlainText('Entry $year-$month-$i'),
              contentText: 'Entry $year-$month-$i',
              mood: .bad,
              time: DateTime(year, month, 28 - i, 9),
              lastModified: DateTime(year, month, 28 - i, 9),
            ),
      ];

  static const _defaultSpec = [
    (2026, 12, 8),
    (2026, 11, 8),
    (2026, 10, 8),
    (2026, 9, 8),
    (2026, 8, 8),
    (2026, 7, 8),
  ];

  final List<Diary> rows;
  Completer<void>? earlierGate;
  int earlierReads = 0;

  List<DiarySummary> _slice(int start, int end) => rows
      .sublist(start.clamp(0, rows.length), end.clamp(0, rows.length))
      .map(diarySummaryFromDiary)
      .toList();

  @override
  Stream<DiaryEvent> get diaryEvents => const Stream.empty();

  @override
  Future<List<DiarySummary>> getDiarySummariesByCategory({
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
    int? offset,
    int? limit,
    DiarySort sort = .timeDesc,
  }) async => _slice(offset!, offset + limit!);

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
  Future<Map<DateTime, int>> diaryCountByMonth({
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
    DiarySort sort = .timeDesc,
  }) async {
    final counts = <DateTime, int>{};
    for (final row in rows) {
      final key = DateTime(row.time.year, row.time.month);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    return counts;
  }
}

Finder _monthHeader(DateTime month) => find.ancestor(
  of: find.text(TimeFormat.monthTitle(month)),
  matching: find.byWidgetPredicate(
    (w) => w is Semantics && (w.properties.header ?? false),
  ),
);

double _dyInScroll(WidgetTester tester, Finder target) =>
    tester.getTopLeft(target).dy -
    tester.getTopLeft(find.byType(CustomScrollView)).dy;

void main() {
  testWidgets(
    'reverse scrolling across multiple months keeps active header pinned mid-drag and after settle with no duplicates',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);

      final repo = _MultiMonthRepo();
      final controller = HomeDiaryViewController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        muiTestApp(
          DiaryTimelineView(controller: controller),
          overrides: [diaryRepositoryProvider.overrideWithValue(repo)],
        ),
      );
      await tester.pumpAndSettle();

      // Resume into the middle of August 2026 (items 0..3 of Aug are above center).
      final target = repo.rows.firstWhere((row) => row.id == '2026-8-4');
      final jumped = controller.jumpToResumeAnchor(
        HomeReadingAnchor(
          sort: .timeDesc,
          viewMode: ViewModeType.timeline.number,
          diaryId: target.id,
          stampMicros: dbTime(target.time),
          leadingOffset: -8,
        ),
      );
      await tester.pumpAndSettle();
      expect(await jumped, isTrue);

      final scroll = find.byType(CustomScrollView);
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      final aug = DateTime(2026, 8);
      final sep = DateTime(2026, 9);
      final oct = DateTime(2026, 10);

      // Right after resume: August is pinned at y = 0 with zero duplicate headers.
      expect(_monthHeader(aug), findsOneWidget);
      expect(_dyInScroll(tester, _monthHeader(aug)), closeTo(0, .01));
      final headerHeight = tester.getSize(_monthHeader(aug)).height;
      expect(
        _dyInScroll(tester, find.byKey(ValueKey(target.id))),
        closeTo(headerHeight - 8, .1),
      );

      // Hold a single drag gesture and reverse-scroll across Aug -> Sep -> Oct.
      final gesture = await tester.startGesture(tester.getCenter(scroll));
      var sawSepMidDrag = false;
      var sawOctMidDrag = false;

      // First step reveals earlier August entries above center: still one Aug header at y=0.
      await gesture.moveBy(const Offset(0, 140));
      await tester.pump();
      expect(position.pixels, lessThan(0));
      expect(_monthHeader(aug), findsOneWidget);
      expect(_dyInScroll(tester, _monthHeader(aug)), closeTo(0, .01));

      // Continue dragging upward through Sep and into Oct while finger stays down.
      for (var step = 0; step < 30 && !sawOctMidDrag; step++) {
        await gesture.moveBy(const Offset(0, 80));
        await tester.pump();
        expect(position.pixels, lessThan(0));

        // Verify no month title is ever duplicated.
        for (final month in [aug, sep, oct]) {
          expect(
            find.text(TimeFormat.monthTitle(month)),
            anyOf(findsNothing, findsOneWidget),
          );
        }

        if (_monthHeader(sep).evaluate().isNotEmpty &&
            _dyInScroll(tester, _monthHeader(sep)).abs() < 0.05) {
          sawSepMidDrag = true;
        }
        if (_monthHeader(oct).evaluate().isNotEmpty &&
            _dyInScroll(tester, _monthHeader(oct)).abs() < 0.05) {
          sawOctMidDrag = true;
        }
      }

      expect(sawSepMidDrag, isTrue);
      expect(sawOctMidDrag, isTrue);
      expect(_monthHeader(oct), findsOneWidget);
      expect(_dyInScroll(tester, _monthHeader(oct)), closeTo(0, .01));

      // Release and settle: remains on reverse side with October pinned at y = 0.
      await gesture.up();
      await tester.pumpAndSettle();
      expect(position.pixels, lessThan(0));
      expect(_monthHeader(oct), findsOneWidget);
      expect(_dyInScroll(tester, _monthHeader(oct)), closeTo(0, .01));
    },
  );

  testWidgets(
    'reverse scroll performs smooth push-out transitions between adjacent months',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);

      final repo = _MultiMonthRepo();
      final controller = HomeDiaryViewController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        muiTestApp(
          DiaryTimelineView(controller: controller),
          overrides: [diaryRepositoryProvider.overrideWithValue(repo)],
        ),
      );
      await tester.pumpAndSettle();

      final target = repo.rows.firstWhere((row) => row.id == '2026-8-4');
      final jumped = controller.jumpToResumeAnchor(
        HomeReadingAnchor(
          sort: .timeDesc,
          viewMode: ViewModeType.timeline.number,
          diaryId: target.id,
          stampMicros: dbTime(target.time),
          leadingOffset: 0,
        ),
      );
      await tester.pumpAndSettle();
      expect(await jumped, isTrue);

      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      final aug = DateTime(2026, 8);
      final sep = DateTime(2026, 9);
      final headerHeight = tester.getSize(_monthHeader(aug)).height;

      // Scroll up on the reverse side until August's in-flow header enters the viewport.
      position.jumpTo(position.pixels - 450);
      await tester.pump();
      expect(position.pixels, lessThan(0));
      expect(_monthHeader(aug), findsOneWidget);
      final augTop = _dyInScroll(tester, _monthHeader(aug));
      expect(augTop, greaterThan(headerHeight));

      // Step August's header up through the push-out zone (y = 20 -> 10 -> 0).
      for (final targetY in [20.0, 10.0]) {
        final delta = _dyInScroll(tester, _monthHeader(aug)) - targetY;
        position.jumpTo(position.pixels + delta);
        await tester.pump();
        expect(position.pixels, lessThan(0));
        expect(_monthHeader(aug), findsOneWidget);
        expect(_monthHeader(sep), findsOneWidget);
        final currentAugTop = _dyInScroll(tester, _monthHeader(aug));
        final currentSepTop = _dyInScroll(tester, _monthHeader(sep));
        expect(currentAugTop, closeTo(targetY, .05));
        expect(currentSepTop, closeTo(targetY - headerHeight, .05));
      }

      // Crossing y = 0 hands off cleanly to August pinned at y = 0 with September gone.
      position.jumpTo(position.pixels + _dyInScroll(tester, _monthHeader(aug)));
      await tester.pump();
      expect(position.pixels, lessThan(0));
      expect(_monthHeader(aug), findsOneWidget);
      expect(_dyInScroll(tester, _monthHeader(aug)), closeTo(0, .05));
      expect(_monthHeader(sep), findsNothing);
    },
  );

  for (final dpr in [3.0, 4.0]) {
    testWidgets('reverse-scroll push-out leaves no 1px seam at ${dpr}x', (
      tester,
    ) async {
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = Size(390 * dpr, 800 * dpr);
      addTearDown(tester.view.reset);
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);

      final repo = _MultiMonthRepo(spec: const [(2026, 11, 8), (2026, 10, 8)]);
      final controller = HomeDiaryViewController();
      addTearDown(controller.dispose);
      final boundary = GlobalKey();

      await tester.pumpWidget(
        muiTestApp(
          RepaintBoundary(
            key: boundary,
            child: DiaryTimelineView(controller: controller),
          ),
          overrides: [diaryRepositoryProvider.overrideWithValue(repo)],
        ),
      );
      await tester.pumpAndSettle();

      // Resume into October so November is on the reverse side (pixels < 0).
      final target = repo.rows.firstWhere((row) => row.id == '2026-10-4');
      final jumped = controller.jumpToResumeAnchor(
        HomeReadingAnchor(
          sort: .timeDesc,
          viewMode: ViewModeType.timeline.number,
          diaryId: target.id,
          stampMicros: dbTime(target.time),
          leadingOffset: 0,
        ),
      );
      await tester.pumpAndSettle();
      expect(await jumped, isTrue);

      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      final oct = DateTime(2026, 10);
      position.jumpTo(position.pixels - 420);
      await tester.pump();
      expect(position.pixels, lessThan(0));

      final octHeader = _monthHeader(oct);
      final baseOctTop = _dyInScroll(tester, octHeader);
      final basePixels = position.pixels;
      final surface = Theme.of(
        tester.element(find.text(TimeFormat.monthTitle(oct))),
      ).colorScheme.surface;

      for (var fraction = 0.05; fraction < 1; fraction += 0.1) {
        position.jumpTo(basePixels + baseOctTop - (6 + fraction / dpr));
        await tester.pump();
        expect(position.pixels, lessThan(0));
        final seamRow = (tester.getTopLeft(octHeader).dy * dpr).floor();
        final image = (await tester.runAsync(
          () =>
              (boundary.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage(pixelRatio: dpr),
        ))!;
        final bytes = (await tester.runAsync(
          () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
        ))!;
        for (var row = seamRow - 2; row <= seamRow + 4; row++) {
          for (var x = (60 * dpr).round(); x <= (64 * dpr).round(); x++) {
            final i = (row * image.width + x) * 4;
            expect(
              ui.Color.fromARGB(
                255,
                bytes.getUint8(i),
                bytes.getUint8(i + 1),
                bytes.getUint8(i + 2),
              ),
              surface,
              reason: 'fraction $fraction, row $row, x $x',
            );
          }
        }
        image.dispose();
      }
      await tester.pumpAndSettle();
    });
  }

  testWidgets(
    'upward loadEarlier prepend preserves 0px jump and keeps active month pinned',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);

      final repo = _MultiMonthRepo();
      final controller = HomeDiaryViewController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        muiTestApp(
          DiaryTimelineView(controller: controller),
          overrides: [diaryRepositoryProvider.overrideWithValue(repo)],
        ),
      );
      await tester.pumpAndSettle();

      // Resume deep so hasMoreBefore == true (Dec & part of Nov unloaded initially).
      final target = repo.rows.firstWhere((row) => row.id == '2026-8-4');
      final jumped = controller.jumpToResumeAnchor(
        HomeReadingAnchor(
          sort: .timeDesc,
          viewMode: ViewModeType.timeline.number,
          diaryId: target.id,
          stampMicros: dbTime(target.time),
          leadingOffset: 0,
        ),
      );
      await tester.pumpAndSettle();
      expect(await jumped, isTrue);

      final scroll = find.byType(CustomScrollView);
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      final gate = repo.earlierGate = Completer<void>();

      position.jumpTo(
        position.minScrollExtent + position.viewportDimension * .5,
      );
      await tester.pump();
      final gesture = await tester.startGesture(tester.getCenter(scroll));
      await gesture.moveBy(const Offset(0, 65));
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump();
      expect(repo.earlierReads, 1);
      expect(position.pixels, lessThan(0));

      final visibleRow = repo.rows.firstWhere((row) {
        final finder = find.byKey(ValueKey(row.id));
        if (finder.evaluate().isEmpty) return false;
        final dy = _dyInScroll(tester, finder);
        return dy >= 40 && dy < position.viewportDimension;
      });
      final beforeDy = _dyInScroll(tester, find.byKey(ValueKey(visibleRow.id)));
      final activeMonth = DateTime(visibleRow.time.year, visibleRow.time.month);
      expect(_monthHeader(activeMonth), findsOneWidget);
      expect(_dyInScroll(tester, _monthHeader(activeMonth)), closeTo(0, .01));

      gate.complete();
      await tester.pump();
      await tester.pump();

      expect(
        _dyInScroll(tester, find.byKey(ValueKey(visibleRow.id))),
        closeTo(beforeDy, .01),
      );
      expect(_monthHeader(activeMonth), findsOneWidget);
      expect(_dyInScroll(tester, _monthHeader(activeMonth)), closeTo(0, .01));

      await gesture.up();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'dragging starting on the pinned month header scrolls the timeline',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);

      final repo = _MultiMonthRepo();
      await tester.pumpWidget(
        muiTestApp(
          const DiaryTimelineView(),
          overrides: [diaryRepositoryProvider.overrideWithValue(repo)],
        ),
      );
      await tester.pumpAndSettle();

      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      final dec = DateTime(2026, 12);
      final headerCenter = tester.getCenter(_monthHeader(dec));

      await tester.dragFrom(headerCenter, const Offset(0, -180));
      await tester.pumpAndSettle();
      expect(position.pixels, greaterThan(100));
    },
  );

  testWidgets(
    'dynamic textScaler updates sticky header tight height while visible months are unchanged',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(600, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);

      final repo = _MultiMonthRepo(spec: const [(2026, 12, 8)]);
      final scale = ValueNotifier<double>(1.0);
      addTearDown(scale.dispose);

      await tester.pumpWidget(
        muiTestApp(
          ValueListenableBuilder<double>(
            valueListenable: scale,
            builder: (context, value, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(value)),
              child: child!,
            ),
            child: const DiaryTimelineView(),
          ),
          overrides: [diaryRepositoryProvider.overrideWithValue(repo)],
        ),
      );
      await tester.pumpAndSettle();

      final dec = DateTime(2026, 12);
      final firstTile = find.byKey(const ValueKey('2026-12-0'));
      final initialHeight = tester.getSize(_monthHeader(dec)).height;
      expect(_dyInScroll(tester, firstTile), closeTo(initialHeight, .1));

      // Increase text scale without scrolling so visibleMonths is unchanged.
      scale.value = 2.0;
      await tester.pumpAndSettle();

      final grownHeight = tester.getSize(_monthHeader(dec)).height;
      expect(grownHeight, greaterThan(initialHeight + 10));
      expect(_dyInScroll(tester, firstTile), closeTo(grownHeight, .1));
    },
  );

  testWidgets(
    'stationary reverse-side tile height change keeps in-flow month header aligned',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);

      final repo = _MultiMonthRepo(spec: const [(2026, 9, 8), (2026, 8, 8)]);
      // Text chosen to fit on one line at full width and wrap onto a second line
      // once selection mode adds right padding inside the tile's inner Consumer.
      const wrapText = 'ABCDEFGHIJ KLMNOPQRST';
      final growingIdx = repo.rows.indexWhere((r) => r.id == '2026-8-1');
      repo.rows[growingIdx] = repo.rows[growingIdx].copyWith(
        content: TiptapContent.wrapPlainText(wrapText),
        contentText: wrapText,
      );
      final controller = HomeDiaryViewController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        muiTestApp(
          DiaryTimelineView(controller: controller),
          overrides: [diaryRepositoryProvider.overrideWithValue(repo)],
        ),
      );
      await tester.pumpAndSettle();

      // Resume at 2026-8-4 so 2026-8-0..3 (including 2026-8-1) are in the reverse sliver.
      final target = repo.rows.firstWhere((row) => row.id == '2026-8-4');
      final jumped = controller.jumpToResumeAnchor(
        HomeReadingAnchor(
          sort: .timeDesc,
          viewMode: ViewModeType.timeline.number,
          diaryId: target.id,
          stampMicros: dbTime(target.time),
          leadingOffset: 0,
        ),
      );
      await tester.pumpAndSettle();
      expect(await jumped, isTrue);

      // Scroll up on reverse side so August's in-flow header and 2026-8-1 are visible.
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      position.jumpTo(position.pixels - 420);
      await tester.pumpAndSettle();
      expect(position.pixels, lessThan(0));

      final aug = DateTime(2026, 8);
      final augFirstTile = find.byKey(const ValueKey('2026-8-0'));
      final headerHeight = tester.getSize(_monthHeader(aug)).height;
      final beforeTileTop = _dyInScroll(tester, augFirstTile);
      final beforeHeaderTop = _dyInScroll(tester, _monthHeader(aug));
      expect(beforeHeaderTop, greaterThan(headerHeight));
      expect(beforeTileTop - beforeHeaderTop, closeTo(headerHeight, .1));

      // Enter selection mode so only the tile's inner Consumer rebuilds and grows taller
      // while DiaryTimelineView and scroll pixels remain stationary.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(DiaryTimelineView)),
        listen: false,
      );
      container.read(diarySelectionProvider.notifier).enter('2026-8-1');
      await tester.pumpAndSettle();

      final afterTileTop = _dyInScroll(tester, augFirstTile);
      final afterHeaderTop = _dyInScroll(tester, _monthHeader(aug));
      expect(afterTileTop, lessThan(beforeTileTop - 5));
      expect(afterTileTop - afterHeaderTop, closeTo(headerHeight, .1));
    },
  );
}
