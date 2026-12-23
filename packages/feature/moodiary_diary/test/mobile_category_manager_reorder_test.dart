import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/presentation/category/mobile_category_manager_page.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';

import 'support/pump.dart';

void main() {
  testWidgets('分类长按排序在落位后保存，搜索结果禁用排序', (tester) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    final categories = [
      for (final name in ['Alpha', 'Bravo', 'Charlie'])
        Category(id: name, categoryName: name, lastModified: DateTime(2026)),
    ];
    Future<void> open() async {
      await tester.pumpWidget(
        muiTestApp(
          const MobileCategoryManagerPage(),
          overrides: [
            categoryControllerProvider.overrideWithBuild(
              (ref, notifier) => categories,
            ),
            categoryDiaryCountsProvider.overrideWith(
              (ref) async => (byCategory: <String, int>{}, total: 0),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
    }

    await open();
    final start = tester.getCenter(find.text('Alpha'));
    final end = tester.getCenter(find.text('Charlie'));
    final gesture = await tester.startGesture(start);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 10));
    for (var step = 1; step <= 12; step++) {
      await gesture.moveTo(Offset.lerp(start, end, step / 12)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(MoodiaryKVs.categoryOrder.get(), isNull);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(MoodiaryKVs.categoryOrder.get(), ['Bravo', 'Charlie', 'Alpha']);
    await tester.pumpWidget(const SizedBox());
    await open();
    final positions = [
      for (final name in ['Bravo', 'Charlie', 'Alpha'])
        tester.getCenter(find.text(name)).dy,
    ];
    expect(positions, orderedEquals([...positions]..sort()));
    await tester.enterText(find.byType(MField), 'Bravo');
    await tester.pump();
    expect(find.text('Alpha'), findsNothing);
    expect(find.byIcon(LucideIcons.gripHorizontal), findsNothing);
  });
}
