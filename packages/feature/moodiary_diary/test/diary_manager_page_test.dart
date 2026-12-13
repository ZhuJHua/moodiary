import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/presentation/controllers/diary_controller.dart';
import 'package:moodiary_diary/src/presentation/manager/diary_manager_page.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';

import 'support/pump.dart';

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
      final action = find.byTooltip(l10n.diary.managerBatchRecycle);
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
}
