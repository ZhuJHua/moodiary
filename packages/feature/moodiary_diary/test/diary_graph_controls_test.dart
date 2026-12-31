import 'dart:async';
import 'dart:typed_data';

import 'package:fast_core/graph.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/presentation/graph/desktop_diary_graph_page.dart';
import 'package:moodiary_diary/src/presentation/graph/graph_canvas.dart';
import 'package:moodiary_diary/src/presentation/graph/graph_providers.dart';
import 'package:moodiary_diary/src/presentation/graph/graph_view_controller.dart';
import 'package:moodiary_diary/src/presentation/graph/mobile_diary_graph_page.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';

import 'support/pump.dart';

class _Diaries extends Fake implements DiaryRepository {
  @override
  Future<List<Diary>> getDiariesByIds(List<String> ids) async => [
    for (final id in ids)
      Diary.empty(type: .tiptap).copyWith(id: id, contentText: 'Node $id'),
  ];
}

void main() {
  setUp(() {
    AppLocaleController.setLocale(AppLocale.en);
    addTearDown(() => AppLocaleController.setLocale(AppLocale.zh));
  });
  testWidgets(
    'filtering follows the selected diary through reindexing and cancels the old layout',
    (tester) async {
      final controller = GraphViewController(selectDefault: true);
      final streams = <StreamController<Float32List>>[];
      final graph = DiaryGraphData(
        nodes: [
          for (var index = 0; index < 3; index++)
            DiaryGraphNode(
              index: index,
              id: '$index',
              categoryId: index == 0 ? 'other' : 'keep',
              time: DateTime(2026),
            ),
        ],
        edges: Int32List.fromList([0, 1, 1, 2]),
      );
      const target = SizedBox();
      await tester.pumpWidget(muiTestApp(target));
      final theme = tester.element(find.byWidget(target)).theme;
      void prepare() {
        tester.binding.scheduleFrame();
        controller.prepare(
          graph,
          ({
            required nodeCount,
            required edges,
            required initialPositions,
            required params,
          }) {
            final stream = StreamController<Float32List>();
            streams.add(stream);
            return stream.stream;
          },
          theme,
          const [],
        );
      }

      prepare();
      await tester.pump();
      controller.select(2);
      controller.filter('keep', .all);
      prepare();
      await tester.pump();
      expect(controller.selected, 1);
      expect(controller.scene.nodes[controller.selected!].id, '2');
      expect(streams.first.hasListener, isFalse);
      expect(streams.last.hasListener, isTrue);
      controller.filter('other', .all);
      prepare();
      await tester.pump();
      expect(controller.selected, isNull);
      expect(controller.frame.positions, isEmpty);
      expect(streams.last.hasListener, isFalse);
      controller.dispose();
      for (final stream in streams) {
        unawaited(stream.close());
      }
      await tester.pump();
    },
  );

  testWidgets('desktop graph selects links, zooms and centers in place', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final graph = DiaryGraphData(
      nodes: [
        for (var i = 0; i < 3; i++)
          DiaryGraphNode(
            index: i,
            id: '$i',
            categoryId: null,
            time: DateTime(2026),
          ),
      ],
      edges: Int32List.fromList([0, 1, 2, 0]),
    );
    String? opened;
    await tester.pumpWidget(
      muiTestApp(
        DesktopDiaryGraphPage.withLayout(
          ({
            required nodeCount,
            required edges,
            required initialPositions,
            required params,
          }) => Stream.value(Float32List.fromList(initialPositions)),
          back: () {},
          create: () {},
          openDiary: (id) => opened = id,
        ),
        locale: const Locale('en'),
        density: const MuiDensity.pointer(),
        overrides: [
          diaryRepositoryProvider.overrideWithValue(_Diaries()),
          diaryGraphProvider.overrideWithValue(.data(graph)),
          diaryEgoGraphProvider(diaryId: '1').overrideWithValue(
            .data(
              DiaryGraphData(
                nodes: [graph.nodes[1]],
                edges: Int32List(0),
                centerIndex: 0,
              ),
            ),
          ),
          categoryControllerProvider.overrideWithBuild((ref, notifier) => []),
        ],
      ),
    );
    await tester.pumpAndSettle();
    GraphCanvas canvas() =>
        tester.widget<GraphCanvas>(find.byType(GraphCanvas));
    expect(canvas().selected, 0);
    expect(
      canvas().highlightedEdgeColor(source: 0, focus: 0),
      canvas().palette.outgoing,
    );
    expect(
      canvas().highlightedEdgeColor(source: 2, focus: 0),
      canvas().palette.incoming,
    );
    expect(find.text('Node 2'), findsOneWidget);
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: tester.getCenter(find.byType(GraphCanvas)),
        scrollDelta: const Offset(0, -60),
      ),
    );
    expect(canvas().controller!.userMoved, isTrue);
    await tester.tap(find.text(l10n.diary.graphFit));
    await tester.pumpAndSettle();
    expect(canvas().controller!.userMoved, isFalse);
    await tester.tap(find.text('Node 1'));
    await tester.pumpAndSettle();
    expect(canvas().selected, 1);
    await tester.tap(find.text(l10n.diary.graphSetAsCenter));
    await tester.pumpAndSettle();
    expect(canvas().scene.nodeCount, 1);
    await tester.tap(find.text(l10n.diary.graphOpenDiary));
    expect(opened, '1');
    await tester.tap(find.text(l10n.diary.graphGlobal));
    await tester.pumpAndSettle();
    expect(canvas().scene.nodeCount, 3);
  });

  testWidgets('graph segments update range, spacing and color independently', (
    tester,
  ) async {
    final lengths = <double>[];
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Stream<Float32List> layout({
      required int nodeCount,
      required List<int> edges,
      required List<double> initialPositions,
      required GraphLayoutParams params,
    }) {
      lengths.add(params.springLength);
      return Stream.value(Float32List.fromList(initialPositions));
    }

    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final graph = DiaryGraphData(
      nodes: [
        for (var index = 0; index < 3; index++)
          DiaryGraphNode(
            index: index,
            id: '$index',
            time: index == 0
                ? DateTime(2000)
                : yesterday.subtract(Duration(days: index)),
            categoryId: null,
          ),
      ],
      edges: Int32List.fromList([0, 1, 1, 2]),
    );
    await tester.pumpWidget(
      muiTestApp(
        MobileDiaryGraphPage.withLayout(layout),
        locale: const Locale('en'),
        overrides: [
          diaryGraphProvider.overrideWithValue(.data(graph)),
          categoryControllerProvider.overrideWithBuild((ref, notifier) => []),
        ],
      ),
    );
    await tester.pumpAndSettle();
    final strings = l10n.diary;
    await tester.tap(find.byTooltip(strings.graphView));
    await tester.pumpAndSettle();
    Future<void> pick(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await pick(strings.rangeLast30);
    GraphCanvas canvas() =>
        tester.widget<GraphCanvas>(find.byType(GraphCanvas));
    expect(canvas().scene.nodes.map((node) => node.id), ['1', '2']);
    final previousLength = lengths.last;
    await pick(strings.graphStyleDense);
    expect(lengths.last, isNot(previousLength));
    final layouts = lengths.length;
    await pick(strings.graphStyleDense);
    await pick(strings.time);
    expect(canvas().scene.colors.toSet(), hasLength(2));
    await pick(strings.graphColorByPlain);
    expect(canvas().scene.colors.toSet(), hasLength(1));
    expect(lengths, hasLength(layouts));
  });
}
