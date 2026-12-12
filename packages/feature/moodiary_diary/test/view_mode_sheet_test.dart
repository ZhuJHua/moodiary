import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_diary/src/presentation/widget/view_mode_sheet.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';

import 'support/pump.dart';

void main() {
  late MemoryKVStorage kv;

  setUp(() {
    kv = MemoryKVStorage();
    KVStore.installForTesting(kv);
    addTearDown(KVStore.resetForTesting);
  });

  Widget host() {
    return muiTestApp(
      Builder(
        builder: (context) => Center(
          child: MButton(
            variant: .plain,
            onPressed: () => ViewModeSheet.show(context),
            label: 'open',
          ),
        ),
      ),
    );
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  int? storedSort() => kv.data[MoodiaryKVs.homeSortMode.name] as int?;

  testWidgets('点选视图模式与排序即时写入 KV，点击外部关闭弹层', (tester) async {
    await tester.pumpWidget(host());
    await open(tester);

    expect(find.text('确认'), findsNothing);
    expect(find.text('取消'), findsNothing);
    expect(find.text('视图'), findsOneWidget);
    expect(find.text('排序'), findsOneWidget);
    expect(find.byIcon(LucideIcons.check), findsNWidgets(2));
    // Pure-text value menu: no decorative leading icons.
    expect(find.byIcon(LucideIcons.arrowDown), findsNothing);
    expect(find.byIcon(LucideIcons.arrowUp), findsNothing);
    expect(find.byIcon(LucideIcons.calendarClock), findsNothing);

    await pick(tester, '信息流');
    expect(kv.data[MoodiaryKVs.homeViewMode.name], ViewModeType.feed.number);

    await pick(tester, '最早在前');
    expect(storedSort(), DiarySort.timeAsc.number);

    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.text('最早在前'), findsNothing, reason: '弹窗已关');
  });

  testWidgets('打开时归一旧组合：时间线 + 最近修改在前 → 最新在前', (tester) async {
    kv.data[MoodiaryKVs.homeViewMode.name] = ViewModeType.timeline.number;
    kv.data[MoodiaryKVs.homeSortMode.name] = DiarySort.lastModifiedDesc.number;

    await tester.pumpWidget(host());
    await open(tester);

    expect(storedSort(), DiarySort.timeDesc.number);
  });

  testWidgets('「最近修改在前」只在信息流下出现', (tester) async {
    await tester.pumpWidget(host());
    await open(tester);

    expect(find.text('最近修改在前'), findsNothing, reason: '默认是时间线');

    await pick(tester, '信息流');
    expect(find.text('最近修改在前'), findsOneWidget);

    await pick(tester, '时间线');
    expect(find.text('最近修改在前'), findsNothing);
  });

  testWidgets('切回时间线时把只属于信息流的排序即时退回默认', (tester) async {
    await tester.pumpWidget(host());
    await open(tester);

    await pick(tester, '信息流');
    await pick(tester, '最近修改在前');
    expect(storedSort(), DiarySort.lastModifiedDesc.number);

    await pick(tester, '时间线');
    expect(storedSort(), DiarySort.timeDesc.number);
  });
}
