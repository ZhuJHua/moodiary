import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/application/search_controller.dart';
import 'package:moodiary_diary/src/presentation/search/search_page.dart';
import 'package:moodiary_diary/src/presentation/search/search_result_card.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';

import 'support/pump.dart';

final _travel = Tag.legacy('Travel');
final _work = Tag.legacy('Work');
final _hit = DiarySearchHit(
  diary: Diary.empty(type: .tiptap).copyWith(tagIds: [_travel.id, _work.id]),
  excerpt: 'Excerpt',
);

class _Search extends DiarySearchController {
  final queries = <String>[];

  @override
  Future<void> search(String text) async {
    queries.add(text);
    state = state.copyWith(query: text.trim());
  }

  @override
  DiarySearchState build() => const DiarySearchState();

  @override
  Future<void> setTag(String? tagName) async {
    state = DiarySearchState(
      tagName: tagName,
      results: tagName == null ? [] : [_hit],
      totalCount: tagName == null ? 0 : 1,
    );
  }
}

void main() {
  final catalog = tagCatalogProvider.overrideWithValue(
    .data((
      byId: {_travel.id: _travel, _work.id: _work},
      usage: [
        for (final tag in [_travel, _work])
          (name: tag.name, count: 1, lastUsed: null),
      ],
    )),
  );

  testWidgets('loading over existing hits uses the page fill at 80%', (
    tester,
  ) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    MoodiaryKVs.searchIndexBackfilled.set(true);
    for (final brightness in Brightness.values) {
      final theme = buildMuiTheme(brightness: brightness, accent: .violet);
      await tester.pumpWidget(
        muiTestApp(
          MuiTheme(data: theme, child: const DiarySearchPage()),
          overrides: [
            catalog,
            orderedCategoriesProvider.overrideWithValue(const .data([])),
            diarySearchControllerProvider.overrideWithBuild(
              (ref, notifier) => DiarySearchState(
                query: 'Travel',
                isSearching: true,
                results: [_hit],
                totalCount: 1,
              ),
            ),
          ],
        ),
      );
      final overlay = tester.widget<ColoredBox>(
        find.byWidgetPredicate((w) => w is ColoredBox && w.child is MSpinner),
      );
      final colors = theme.colors;
      expect(colors.fill.a, lessThan(1));
      expect(
        overlay.color,
        Color.alphaBlend(colors.fill, colors.background).withValues(alpha: 0.8),
      );
    }
  });

  testWidgets(
    'custom date filter restores its bounds, cancels and clears independently',
    (tester) async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      MoodiaryKVs.searchIndexBackfilled.set(true);
      final search = _Search();
      await tester.pumpWidget(
        muiTestApp(
          const DiarySearchPage(),
          locale: const Locale('en'),
          overrides: [
            orderedCategoriesProvider.overrideWithValue(const .data([])),
            diarySearchControllerProvider.overrideWith(() => search),
          ],
        ),
      );
      await tester.pump();
      final labels = tester.element(find.byType(DiarySearchPage)).l10n;
      final day = DateTime(2015);
      await search.setCustomRange(day, day);
      await tester.pump();
      Future<void> open() async {
        await tester.tap(find.byIcon(LucideIcons.calendar));
        await tester.pumpAndSettle();
        await tester.tap(find.text(labels.common.custom));
        await tester.pumpAndSettle();
      }

      await open();
      expect(
        find.bySemanticsLabel(RegExp('January 1, 2015.*Start date.*End date')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<MIconButton>(
              find.widgetWithIcon(MIconButton, LucideIcons.chevronLeft),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('2'));
      await tester.pump();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await open();
      expect(
        find.bySemanticsLabel(RegExp('January 1, 2015.*Start date.*End date')),
        findsOneWidget,
      );
      await tester.tap(find.text('2'));
      await tester.pump();
      await tester.tap(find.text('3'));
      await tester.pump();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await open();
      expect(
        find.bySemanticsLabel(RegExp('January 3, 2015.*End date')),
        findsOneWidget,
      );
      await tester.tap(find.text('Clear range'));
      await tester.pumpAndSettle();
      expect(find.text(labels.diary.rangeAll), findsOneWidget);
    },
  );

  testWidgets('typing debounces, clear refocuses, and submit records history', (
    tester,
  ) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    MoodiaryKVs.searchIndexBackfilled.set(true);
    final search = _Search();
    await tester.pumpWidget(
      muiTestApp(
        MuiTheme(
          data: buildMuiTheme(
            brightness: Brightness.light,
            density: const MuiDensity.pointer(),
          ),
          child: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: const DiarySearchPage(),
            ),
          ),
        ),
        overrides: [
          orderedCategoriesProvider.overrideWithValue(const .data([])),
          diarySearchControllerProvider.overrideWith(() => search),
        ],
      ),
    );
    await tester.pump();
    final field = find.byType(MField);
    final editable = tester.widget<EditableText>(find.byType(EditableText));
    expect(editable.focusNode.hasFocus, isTrue);
    await tester.enterText(field, 'old');
    await tester.pump(const Duration(milliseconds: 399));
    final toolbar = tester.getRect(find.byType(MAppBar));
    expect(toolbar.height, 48);
    for (final item in [
      find.byType(EditableText),
      find.byIcon(LucideIcons.x),
    ]) {
      final bounds = tester.getRect(item);
      expect(bounds.top, greaterThanOrEqualTo(toolbar.top));
      expect(bounds.bottom, lessThanOrEqualTo(toolbar.bottom));
    }
    await tester.enterText(field, 'latest');
    await tester.pump(const Duration(milliseconds: 399));
    expect(search.queries, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(search.queries, ['latest']);
    await tester.enterText(field, 'pending');
    editable.focusNode.unfocus();
    await tester.pump();
    expect(editable.focusNode.hasFocus, isFalse);
    await tester.tap(find.byIcon(LucideIcons.x));
    await tester.pump();
    expect(editable.controller.text, isEmpty);
    expect(editable.focusNode.hasFocus, isTrue);
    expect(search.queries, ['latest', '']);
    await tester.pump(const Duration(milliseconds: 400));
    expect(search.queries, ['latest', '']);
    expect(MoodiaryKVs.searchHistory.get() ?? [], isEmpty);
    await tester.enterText(field, 'saved');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    expect(search.queries, ['latest', '', 'saved']);
    expect(MoodiaryKVs.searchHistory.get(), ['saved']);
    await tester.pump(const Duration(milliseconds: 400));
    expect(search.queries, ['latest', '', 'saved']);
  });

  testWidgets('history remove and replay have independent actions', (
    tester,
  ) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    MoodiaryKVs.searchIndexBackfilled.set(true);
    MoodiaryKVs.searchHistory.set(['first', 'discard', 'replay']);
    final search = _Search();
    await tester.pumpWidget(
      muiTestApp(
        const DiarySearchPage(),
        overrides: [
          orderedCategoriesProvider.overrideWithValue(const .data([])),
          diarySearchControllerProvider.overrideWith(() => search),
        ],
      ),
    );
    await tester.pumpAndSettle();
    final discard = tester.getRect(find.widgetWithText(MChip, 'discard'));
    final icon = tester.getRect(
      find.descendant(
        of: find.widgetWithText(MChip, 'discard'),
        matching: find.byIcon(LucideIcons.x),
      ),
    );
    expect(discard.height, 48);
    expect(discard.right - icon.center.dx, 16);
    await tester.tapAt(Offset(discard.right - 47, discard.top + 1));
    await tester.pumpAndSettle();
    expect(search.queries, isEmpty);
    expect(MoodiaryKVs.searchHistory.get(), ['first', 'replay']);
    await tester.tap(find.text('replay'));
    await tester.pumpAndSettle();
    expect(search.queries, ['replay']);
    expect(MoodiaryKVs.searchHistory.get(), ['replay', 'first']);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      'replay',
    );
  });

  testWidgets('tag chip applies and clears a tag with an empty query', (
    tester,
  ) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    MoodiaryKVs.searchIndexBackfilled.set(true);
    await tester.pumpWidget(
      muiTestApp(
        const DiarySearchPage(),
        overrides: [
          catalog,
          orderedCategoriesProvider.overrideWithValue(const .data([])),
          diarySearchControllerProvider.overrideWith(_Search.new),
        ],
      ),
    );
    await tester.tap(find.text('全部标签'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MChip, 'Travel'));
    await tester.pumpAndSettle();
    expect(find.text('Travel'), findsOneWidget);
    expect(find.byType(SearchResultCard), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('#Travel')).style!.backgroundColor,
      isNotNull,
    );
    expect(
      tester.widget<Text>(find.text('#Work')).style!.backgroundColor,
      isNull,
    );

    await tester.tap(find.text('Travel'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MChip, '全部标签'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('history')), findsOneWidget);
  });

  testWidgets('card highlights a case-insensitive tag substring', (
    tester,
  ) async {
    await tester.pumpWidget(
      muiTestApp(
        SearchResultCard(hit: _hit, query: '  OR  '),
        overrides: [catalog],
      ),
    );
    final match = find.text('#Work');
    final style = tester.widget<Text>(match).style!;
    final colors = tester.element(match).theme.colors;
    expect(style.backgroundColor, colors.accentSoft);
    expect(style.color, colors.onAccentSoft);
    expect(
      tester.widget<Text>(find.text('#Travel')).style!.backgroundColor,
      isNull,
    );
  });

  testWidgets('card shows the excerpt while tags load', (tester) async {
    await tester.pumpWidget(
      muiTestApp(
        SearchResultCard(hit: _hit),
        overrides: [tagCatalogProvider.overrideWithValue(const .loading())],
      ),
    );
    expect(find.text('Excerpt', findRichText: true), findsOneWidget);
    expect(find.text('#Travel'), findsNothing);
  });
}
