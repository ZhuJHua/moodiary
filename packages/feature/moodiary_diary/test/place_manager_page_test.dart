import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart' show MetaBadge;
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/presentation/place/place_editor.dart';
import 'package:moodiary_diary/src/presentation/place/place_manager_page.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';

import 'support/place_controller_stub.dart';
import 'support/pump.dart';

class _PlaceRepository extends Fake implements PlaceRepository {
  Place? saved;

  @override
  Future<void> insertAPlace(Place place, {bool fromSync = false}) async {
    saved = place;
  }
}

void main() {
  final t = DateTime.utc(2026, 9, 5);
  final places = [
    Place(
      id: 'a',
      name: '家',
      latitude: 30.0,
      longitude: 120.0,
      lastModified: t,
    ),
    Place(
      id: 'b',
      name: '家门口',
      latitude: 30.0005,
      longitude: 120.0005,
      lastModified: t,
    ),
    Place(
      id: 'c',
      name: '公司',
      latitude: 30.6,
      longitude: 120.6,
      lastModified: t,
    ),
  ];

  late StubPlaceController stub;

  testWidgets('a default place badge resolves its tint before choosing ink', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      final theme = buildMuiTheme(brightness: brightness, accent: .blue);
      await tester.pumpWidget(
        muiTestApp(
          MuiTheme(
            data: theme,
            child: PlaceBadge(place: places[0]),
          ),
        ),
      );
      final badge = tester.widget<MetaBadge>(find.byType(MetaBadge));
      final base = Color.alphaBlend(
        theme.colors.border,
        theme.colors.background,
      );
      expect(badge.background, base);
      expect(badge.foreground, onCategoryColor(base));
    }
  });

  setUp(() {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    SecureKVStore.installForTesting(MemorySecureKVStorage());
    addTearDown(SecureKVStore.resetForTesting);
    stub = StubPlaceController(places);
  });

  Future<void> pumpPage(
    WidgetTester tester, {
    PlaceRepository? repository,
  }) async {
    final footprints = <String, PlaceFootprint>{
      'a': (count: 2, first: t, last: t),
      'b': (count: 1, first: t, last: t),
    };
    await tester.pumpWidget(
      muiTestApp(
        Builder(
          builder: (context) => MButton(
            onPressed: () => Navigator.of(
              context,
            ).push<void>(MPageRoute(builder: (_) => const PlaceManagerPage())),
            label: 'open manager',
          ),
        ),
        overrides: [
          if (repository != null)
            placeRepositoryProvider.overrideWithValue(repository),
          placeControllerProvider.overrideWith(() => stub),
          placeFootprintsProvider.overrideWithValue(AsyncData(footprints)),
        ],
      ),
    );
    await tester.tap(find.text('open manager'));
    await tester.pumpAndSettle();
  }

  Future<void> openMerge(WidgetTester tester) async {
    await tester.longPress(find.text('家'));
    await tester.pump();
    await tester.tap(find.text('家门口'));
    await tester.pump();
    await tester.tap(find.widgetWithText(MButton, '合并'));
    await tester.pumpAndSettle();
  }

  testWidgets('地点手柄把首项拖到末尾，重新打开仍按保存的顺序显示', (tester) async {
    await pumpPage(tester);
    final handle = find.byIcon(LucideIcons.gripHorizontal);
    final start = tester.getCenter(handle.first);
    final target = tester.getCenter(handle.last) + const Offset(0, 8);
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(const Offset(0, 24));
    await tester.pump();
    for (var step = 1; step <= 10; step++) {
      await gesture.moveTo(
        Offset.lerp(start + const Offset(0, 24), target, step / 10)!,
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    expect(MoodiaryKVs.placeOrder.get(), isNull);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(MoodiaryKVs.placeOrder.get(), ['b', 'c', 'a']);
    expect(find.text('已选 1 个地点'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    stub = StubPlaceController(places);
    await pumpPage(tester);
    final positions = [
      for (final name in ['家门口', '公司', '家'])
        tester.getCenter(find.text(name)).dy,
    ];
    expect(positions, orderedEquals([...positions]..sort()));
  });

  Future<void> confirmMerge(WidgetTester tester) async {
    await tester.tap(find.text('合并').last);
    await pumpTransition(tester);
    await tester.tap(find.text('合并').last);
    await pumpTransition(tester);
  }

  Future<void> burnToast(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  }

  testWidgets('无地图时名称自动聚焦，空白阻止保存，有效名称去除首尾空格', (tester) async {
    MoodiaryKVs.mapTileSource.set('tianditu');
    final repository = _PlaceRepository();
    await pumpPage(tester, repository: repository);
    await tester.tap(find.text('家'));
    await tester.pumpAndSettle();
    final field = find.widgetWithText(MField, '名称');
    final editable = tester.widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );
    expect(editable.focusNode.hasFocus, isTrue);
    expect(find.text('名称不能为空'), findsNothing);
    await tester.enterText(field, '   ');
    await tester.tap(find.text('确认'));
    await tester.pump();
    expect(find.text('名称不能为空'), findsOneWidget);
    expect(repository.saved, isNull);
    await tester.enterText(field, '  新家  ');
    await tester.pump();
    expect(find.text('名称不能为空'), findsNothing);
    await tester.tap(find.text('确认'));
    await pumpTransition(tester);
    expect(repository.saved?.name, '新家');
    expect(repository.saved?.id, 'a');
    await burnToast(tester);
  });

  testWidgets('地图可用时名称不自动聚焦', (tester) async {
    MoodiaryKVs.mapTileSource.set('osm');
    await pumpPage(tester);
    await tester.tap(find.text('家'));
    await pumpTransition(tester);
    final field = find.widgetWithText(MField, '名称');
    expect(find.byType(PlaceMarker), findsWidgets);
    expect(
      tester
          .widget<EditableText>(
            find.descendant(of: field, matching: find.byType(EditableText)),
          )
          .focusNode
          .hasFocus,
      isFalse,
    );
  });

  testWidgets('长按进入多选：标题计数、合并按钮按选中数启停', (tester) async {
    await pumpPage(tester);
    expect(find.text('常用地点'), findsOneWidget);

    await tester.longPress(find.text('家'));
    await tester.pump();
    expect(find.text('已选 1 个地点'), findsOneWidget);
    MButton mergeButton() => tester.widget(find.widgetWithText(MButton, '合并'));
    expect(mergeButton().onPressed, isNull);

    await tester.tap(find.text('家门口'));
    await tester.pump();
    expect(find.text('已选 2 个地点'), findsOneWidget);
    expect(mergeButton().onPressed, isNotNull);

    await tester.tap(find.text('家门口'));
    await tester.pump();
    expect(find.text('已选 1 个地点'), findsOneWidget);
    expect(mergeButton().onPressed, isNull);
  });

  testWidgets('返回键先退出多选，不退出页面', (tester) async {
    await pumpPage(tester);
    await tester.longPress(find.text('家'));
    await tester.pump();
    expect(find.text('已选 1 个地点'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('常用地点'), findsOneWidget);
    expect(find.text('已选 1 个地点'), findsNothing);
  });

  testWidgets('合并后退出多选，snackbar 撤销恢复地点并提示', (tester) async {
    stub.affectedCount = 3;
    await pumpPage(tester);
    await openMerge(tester);
    await tester.tap(find.byKey(const ValueKey('place-merge-candidate-b')));
    await tester.pump();
    await tester.tap(find.text('合并').last);
    await pumpTransition(tester);

    expect(find.text('「家门口」将合并 2 个地点，3 篇日记随之指向它，原地点会被删除。'), findsOneWidget);
    expect(stub.merged, isNull);
    await tester.tap(find.text('合并').last);
    await pumpTransition(tester);

    expect(stub.merged!.keptId, 'b');
    expect(stub.merged!.finalName, '家门口');
    expect(stub.merged!.removedIds, ['a']);
    expect(find.text('合并地点'), findsNothing);
    expect(find.text('常用地点'), findsOneWidget);
    expect(find.text('家'), findsNothing);
    expect(find.text('已合并为「家门口」'), findsOneWidget);
    expect(find.text('撤销'), findsOneWidget);

    await tester.tap(find.text('撤销'));
    await pumpTransition(tester);
    expect(stub.undoCalls, 1);
    expect(stub.undoneRecord!.kept.id, 'b');
    expect(find.text('家'), findsOneWidget);
    expect(find.text('家门口'), findsOneWidget);
    expect(find.text('已撤销合并'), findsOneWidget);
    await burnToast(tester);
  });

  testWidgets('退出管理页、控制器销毁后仍可撤销', (tester) async {
    await pumpPage(tester);
    await openMerge(tester);
    await confirmMerge(tester);
    expect(find.text('已合并为「家」'), findsOneWidget);
    expect(find.text('常用地点'), findsOneWidget);

    final strings = tester.element(find.byType(MAppBar)).muiL10n;
    await tester.tap(find.bySemanticsLabel(strings.back));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.byType(PlaceManagerPage), findsNothing);
    expect(stub.disposed, isTrue);
    expect(find.text('撤销'), findsOneWidget);

    await tester.tap(find.text('撤销'));
    await pumpTransition(tester);
    expect(stub.undoCalls, 1);
    expect(find.text('已撤销合并'), findsOneWidget);
    await burnToast(tester);
  });

  testWidgets('合并失败：提示保存失败并保留多选', (tester) async {
    stub.mergeOk = false;
    await pumpPage(tester);
    await openMerge(tester);
    await confirmMerge(tester);

    expect(stub.merged, isNotNull);
    expect(find.text('保存失败'), findsOneWidget);
    expect(find.text('已选 2 个地点'), findsOneWidget);
    expect(find.text('合并地点'), findsNothing);
    expect(find.text('撤销'), findsNothing);
    expect(find.text('家'), findsOneWidget);
    expect(find.text('家门口'), findsOneWidget);
    await burnToast(tester);
  });

  testWidgets('撤销失败：提示错误并保留合并结果', (tester) async {
    stub.undoOk = false;
    await pumpPage(tester);
    await openMerge(tester);
    await confirmMerge(tester);
    await tester.tap(find.text('撤销'));
    await pumpTransition(tester);

    expect(stub.undoCalls, 1);
    expect(find.text('撤销失败'), findsOneWidget);
    expect(find.text('家门口'), findsNothing);
    expect(find.text('常用地点'), findsOneWidget);
    await burnToast(tester);
  });

  testWidgets('弹层取消：保留多选状态', (tester) async {
    await pumpPage(tester);
    await openMerge(tester);

    expect(find.text('合并地点'), findsOneWidget);
    await tester.tap(find.text('取消').hitTestable());
    await tester.pumpAndSettle();

    expect(find.text('合并地点'), findsNothing);
    expect(find.text('已选 2 个地点'), findsOneWidget);
    expect(stub.merged, isNull);
  });

  testWidgets('搜索后进多选：看不见的查询不留在背后，列表恢复全量', (tester) async {
    await pumpPage(tester);
    await tester.enterText(find.byType(MField), '家');
    await tester.pump();
    expect(find.text('公司'), findsNothing);

    await tester.longPress(find.text('家门口'));
    await tester.pump();
    expect(find.text('已选 1 个地点'), findsOneWidget);

    expect(find.byType(MField), findsNothing);
    expect(find.text('公司'), findsOneWidget);

    await tester.tap(find.widgetWithText(MButton, '取消'));
    await tester.pump();
    expect(find.text('常用地点'), findsOneWidget);
    expect(find.text('公司'), findsOneWidget);

    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      isEmpty,
    );
  });
}
