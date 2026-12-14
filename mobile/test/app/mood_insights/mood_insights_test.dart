import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mobile/app/me/me_page.dart';
import 'package:moodiary_mobile/app/me/mood_insights_card.dart';
import 'package:moodiary_mobile/app/shell/mood_upgrade_notice.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/testing.dart';

class _PendingMoods implements MoodInsightsRepository {
  final pending = Completer<List<MoodInsightEntry>>();
  bool recorded = false;

  @override
  Future<List<MoodInsightEntry>> entries(DateTime start, DateTime end) =>
      pending.future;

  @override
  Future<List<MoodInsightEntry>> allVisibleEntries() => pending.future;

  @override
  Future<DateTime?> earliestEntry() async => null;

  @override
  Future<bool> hasRecordedMood() async => recorded;
}

class _Diaries implements DiaryRepository {
  @override
  Stream<DiaryEvent> get diaryEvents => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FailedMoods extends MoodInsightsController {
  @override
  Future<MoodInsightsCardData> build() async => throw StateError('unavailable');
}

class _Dashboard extends DashboardController {
  @override
  Future<DashboardStats> build() => Completer<DashboardStats>().future;
}

class _ReadyDashboard extends DashboardController {
  static DateTime get today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  Future<DashboardStats> build() async => DashboardStats(
    journalDays: 1,
    diaryCount: 2,
    wordCount: 300,
    categoryCount: 0,
    streakDays: 1,
    thisMonthCount: 2,
    tagCount: 0,
    lastYearCount: 2,
    byDay: {
      today: const DayWriting(
        count: 2,
        words: 300,
        level: 3,
        ids: ['a', 'b'],
        coverName: null,
        coverIsVideo: false,
        categoryId: null,
        preview: 'Today',
      ),
    },
  );
}

class _Places extends PlaceController {
  @override
  Future<List<Place>> build() async => [];
}

final _emptyCatalog = tagCatalogProvider.overrideWithValue(
  const AsyncData((byId: <String, Tag>{}, usage: <TagUsage>[])),
);

GoRouter _host(Widget child) => GoRouter(
  routes: [
    moodiaryRoute(
      path: '/',
      builder: (_, _) => MScaffold(body: child),
    ),
    moodiaryRoute(
      path: MoodInsightsRoute.path,
      builder: (_, _) => const MScaffold(body: Text('insights-destination')),
    ),
    moodiaryRoute(
      path: TagManagerRoute.path,
      builder: (_, _) => const MScaffold(body: Text('tag-manager-destination')),
    ),
  ],
);

Widget _app(GoRouter router) => TranslationProvider(
  child: MuiTestApp.router(routerConfig: router, locale: const Locale('zh')),
);

void main() {
  setUpAll(setupPluralResolvers);
  setUp(() {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    PackageInfo.setMockInitialValues(
      appName: 'Moodiary',
      packageName: 'moodiary',
      version: '3.0.0',
      buildNumber: '100',
      buildSignature: '',
    );
  });

  testWidgets('Me shows the used tag group count and opens tag management', (
    tester,
  ) async {
    final usage = Completer<List<TagUsage>>();
    final router = _host(const MePage());
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          dashboardControllerProvider.overrideWith(_Dashboard.new),
          moodInsightsControllerProvider.overrideWith(_FailedMoods.new),
          placeControllerProvider.overrideWith(_Places.new),
          tagCatalogProvider.overrideWith(
            (ref) async => (byId: <String, Tag>{}, usage: await usage.future),
          ),
        ],
        child: _app(router),
      ),
    );
    final tile = find.widgetWithText(MListTile, l10n.diary.tagManagerTitle);
    await tester.scrollUntilVisible(
      tile,
      250,
      scrollable: find.byWidgetPredicate(
        (widget) => widget is Scrollable && widget.axisDirection == .down,
      ),
    );
    expect(
      find.descendant(of: tile, matching: find.byType(Text)),
      findsOneWidget,
    );
    usage.complete([
      (name: 'Trip', count: 4, lastUsed: null),
      (name: 'Home', count: 1, lastUsed: null),
      (name: 'Unused', count: 0, lastUsed: null),
    ]);
    await tester.pumpAndSettle();
    expect(find.descendant(of: tile, matching: find.text('2')), findsOneWidget);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text('tag-manager-destination'), findsOneWidget);
  });

  testWidgets(
    'Me retains the rolling 53-week level heatmap and day selection',
    (tester) async {
      final repository = _PendingMoods();
      repository.pending.complete([]);
      final router = _host(const MePage());
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            moodInsightsRepositoryProvider.overrideWithValue(repository),
            diaryRepositoryProvider.overrideWithValue(_Diaries()),
            dashboardControllerProvider.overrideWith(_ReadyDashboard.new),
            _emptyCatalog,
            placeControllerProvider.overrideWith(_Places.new),
          ],
          child: _app(router),
        ),
      );
      await tester.pumpAndSettle();
      final map = find.byType(MHeatmap);
      final heatmap = tester.widget<MHeatmap>(map);
      expect(heatmap.weeks, 53);
      expect(heatmap.endDate, _ReadyDashboard.today);
      expect(heatmap.levels, {_ReadyDashboard.today: 3});
      final legend = find.byType(MHeatmapLegend);
      final scale = tester.widget<MHeatmapLegend>(legend);
      expect(scale.lessLabel, l10n.app.meLegendLess);
      expect(scale.moreLabel, l10n.app.meLegendMore);
      expect(scale.colors, isNull);
      expect(
        tester
            .widgetList<Container>(
              find.descendant(of: legend, matching: find.byType(Container)),
            )
            .map((swatch) => (swatch.decoration! as BoxDecoration).color),
        [
          for (var i = 0; i < 5; i++)
            MHeatmap.levelColor(tester.element(legend), i),
        ],
      );
      final grid = find.descendant(of: map, matching: find.byType(CustomPaint));
      final canvas = TestRecordingCanvas();
      tester
          .widget<CustomPaint>(grid)
          .painter!
          .paint(canvas, tester.getSize(grid));
      final fills = canvas.invocations
          .map((call) => call.invocation)
          .where(
            (call) =>
                call.memberName == #drawRRect &&
                (call.positionalArguments.last as Paint).style ==
                    PaintingStyle.fill,
          );
      final last = fills.last.positionalArguments;
      expect(
        (last.last as Paint).color,
        isSameColorAs(MHeatmap.levelColor(tester.element(map), 3)),
      );
      final center = (last.first as RRect).outerRect.center;
      await tester.tapAt(tester.getTopLeft(grid) + center);
      await tester.pumpAndSettle();
      expect(tester.widget<MHeatmap>(map).selected, _ReadyDashboard.today);
      await tester.tapAt(tester.getTopLeft(grid) + center);
      await tester.pumpAndSettle();
      expect(tester.widget<MHeatmap>(map).selected, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  for (final recorded in [true, false]) {
    testWidgets(
      recorded
          ? 'Me delays the skeleton with stable height, then the populated mood card'
          : 'Me delays the skeleton with stable height, then the empty mood card',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final repository = _PendingMoods()..recorded = recorded;
        final router = _host(const MePage());
        addTearDown(router.dispose);
        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              moodInsightsRepositoryProvider.overrideWithValue(repository),
              diaryRepositoryProvider.overrideWithValue(_Diaries()),
              dashboardControllerProvider.overrideWith(_Dashboard.new),
              _emptyCatalog,
              placeControllerProvider.overrideWith(_Places.new),
            ],
            child: _app(router),
          ),
        );
        await tester.pump();
        expect(find.byType(MSpinner), findsNothing);
        final card = find.byType(MoodInsightsCard);
        expect(card, findsOneWidget);
        expect(find.byType(MSkeleton), findsNothing);
        final loadingHeight = tester.getSize(card).height;
        final hidden = tester.widget<Visibility>(
          find.ancestor(of: card, matching: find.byType(Visibility)).first,
        );
        expect(hidden.visible, isFalse);
        expect(hidden.maintainSize, isTrue);
        await tester.pump(const Duration(milliseconds: 299));
        expect(find.byType(MSkeleton), findsNothing);
        await tester.pump(const Duration(milliseconds: 1));
        expect(
          tester.widget<MSkeleton>(find.byType(MSkeleton)).enabled,
          isTrue,
        );
        expect(find.byWidgetPredicate((w) => w is Bone), findsNWidgets(7));
        expect(tester.getSize(card).height, loadingHeight);
        final today = moodDayKey(DateTime.now());
        repository.pending.complete([
          if (recorded)
            MoodInsightEntry(id: 'actual', time: today, mood: .great),
        ]);
        await tester.pumpAndSettle();
        expect(card, findsOneWidget);
        expect(find.byType(MSkeleton), findsNothing);
        expect(find.byWidgetPredicate((w) => w is Bone), findsNothing);
        expect(tester.getSize(card).height, loadingHeight);
        if (recorded) {
          expect(
            find.descendant(of: card, matching: find.byType(MInkWell)),
            findsOneWidget,
          );
          expect(find.text('5.0'), findsOneWidget);
          expect(
            find.text(
              l10n.insights.monthMood(level: DiaryMood.great.labelOf(l10n)),
            ),
            findsOneWidget,
          );
          expect(find.text(l10n.insights.empty), findsNothing);
        } else {
          expect(find.text(l10n.insights.empty), findsOneWidget);
          expect(find.text('–'), findsNothing);
          expect(find.byType(MoodDeltaPill), findsNothing);
          expect(
            tester
                .widgetList<MoodGlyph>(find.byType(MoodGlyph))
                .map((g) => g.mood),
            everyElement(isNull),
          );
          expect(find.text(l10n.insights.title), findsOneWidget);
          expect(
            find.descendant(
              of: card,
              matching: find.byIcon(LucideIcons.chevronRight),
            ),
            findsNothing,
          );
          expect(
            find.descendant(of: card, matching: find.byType(MInkWell)),
            findsNothing,
          );
          await tester.tap(card);
          await tester.pumpAndSettle();
          expect(find.text('insights-destination'), findsNothing);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Me fast mood result never shows a skeleton', (tester) async {
    final repository = _PendingMoods();
    final router = _host(const MePage());
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          moodInsightsRepositoryProvider.overrideWithValue(repository),
          diaryRepositoryProvider.overrideWithValue(_Diaries()),
          dashboardControllerProvider.overrideWith(_Dashboard.new),
          _emptyCatalog,
          placeControllerProvider.overrideWith(_Places.new),
        ],
        child: _app(router),
      ),
    );
    final height = tester.getSize(find.byType(MoodInsightsCard)).height;
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(MSkeleton), findsNothing);
    repository.pending.complete([]);
    await tester.pump();
    await tester.pump();
    expect(find.text(l10n.insights.empty), findsOneWidget);
    expect(tester.getSize(find.byType(MoodInsightsCard)).height, height);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(MSkeleton), findsNothing);
    expect(find.byWidgetPredicate((w) => w is Bone), findsNothing);
  });

  testWidgets('Me omits the mood card when loading fails without data', (
    tester,
  ) async {
    final router = _host(const MePage());
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          dashboardControllerProvider.overrideWith(_Dashboard.new),
          moodInsightsControllerProvider.overrideWith(_FailedMoods.new),
          _emptyCatalog,
          placeControllerProvider.overrideWith(_Places.new),
        ],
        child: _app(router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MoodInsightsCard), findsNothing);
    expect(find.byType(MSkeleton), findsNothing);
    expect(find.text(l10n.app.dashJournalDays), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Me card shows month average, delta, rolling glyphs and opens insights',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final today = DateTime(2026, 10, 21);
      final month = summarizeMood([
        MoodInsightEntry(id: 'a', time: today, mood: DiaryMood.good),
      ]);
      final data = MoodInsightsCardData(
        month: month,
        delta: .5,
        lastSevenDays: [null, null, null, null, null, null, month.days[today]],
        hasRecordedMood: true,
        today: today,
      );
      final router = _host(MoodInsightsCard(data: data));
      addTearDown(router.dispose);
      await tester.pumpWidget(_app(router));
      await tester.pumpAndSettle();
      expect(find.text('4.0'), findsOneWidget);
      expect(
        find.text(l10n.insights.monthMood(level: DiaryMood.good.labelOf(l10n))),
        findsOneWidget,
      );
      expect(find.byType(MoodGlyph), findsNWidgets(7));
      expect(find.text('+0.5'), findsOneWidget);
      final card = tester.getSemantics(find.text(l10n.insights.title));
      expect(card, isSemantics(isButton: true, hasTapAction: true));
      expect(l10n.insights.title.allMatches(card.label), hasLength(1));
      await tester.tap(find.byType(MoodInsightsCard));
      await tester.pumpAndSettle();
      expect(find.text('insights-destination'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'upgrade notice consumes flag once, uses version, and explores after closing',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      MoodiaryKVs.pendingMoodNotice.set(true);
      final router = _host(
        Builder(
          builder: (context) => MButton(
            variant: .plain,
            onPressed: () => showPendingMoodNotice(context),
            label: 'open',
          ),
        ),
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(_app(router));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(MoodiaryKVs.pendingMoodNotice.get(), isFalse);
      expect(find.text(l10n.insights.noticeTitle), findsOneWidget);
      expect(
        find.text(l10n.insights.noticeSubtitle(version: '3.0.0')),
        findsOneWidget,
      );
      expect(find.byType(MoodGlyph), findsNWidgets(5));
      await tester.tap(find.text(l10n.insights.noticeDone));
      await tester.pumpAndSettle();
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text(l10n.insights.noticeTitle), findsNothing);
      MoodiaryKVs.pendingMoodNotice.set(true);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.insights.noticeExplore));
      await tester.pumpAndSettle();
      expect(find.text('insights-destination'), findsOneWidget);
      expect(find.text(l10n.insights.noticeTitle), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
