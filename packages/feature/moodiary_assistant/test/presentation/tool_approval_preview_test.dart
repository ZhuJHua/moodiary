import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_assistant/src/application/tool_approval.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/presentation/chat/tool_approval_preview.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';

void main() {
  setUpAll(setupPluralResolvers);

  Future<WidgetRef> mountRef(WidgetTester tester, MoodiaryDatabase db) async {
    late WidgetRef captured;
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [moodiaryDatabaseProvider.overrideWithValue(db)],
        child: Consumer(
          builder: (_, ref, _) {
            captured = ref;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    return captured;
  }

  testWidgets('软删分类按源/目标区分展示，非法 time 不清空预览', (tester) async {
    final db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final categories = CategoryRepository(db);
    final diaries = DiaryRepository(db);

    await categories.insertACategory(
      Category.create(categoryName: '生活').copyWith(id: 'cat-new'),
    );
    await categories.insertACategory(
      Category.create(categoryName: '旧分类').copyWith(id: 'cat-old'),
    );
    await categories.deleteACategory('cat-old');
    await diaries.insertADiary(
      Diary.empty(type: .tiptap)
          .copyWith(id: 'd1', categoryId: 'cat-old', contentText: '旧正文'),
    );

    final ref = await mountRef(tester, db);
    Future<ToolApprovalPreview> preview(
      AssistantTool tool,
      Map<String, dynamic> args, {
      DateTime Function()? now,
    }) => buildToolApprovalPreview(
      ref,
      ToolApprovalRequest(
        callId: 'c',
        tool: tool,
        tier: AssistantToolTier.write,
        args: args,
      ),
      l10n,
      now: now,
    );

    final toActive = await preview(AssistantTool.updateDiary, {
      'items': [
        {'id': 'd1', 'categoryId': 'cat-new'},
      ],
    });
    expect(
      toActive.lines
          .firstWhere((l) => l.label == l10n.assistant.approvalFieldCategory)
          .value,
      '${l10n.assistant.approvalNoCategory} → 生活',
    );

    final toDeleted = await preview(AssistantTool.updateDiary, {
      'items': [
        {'id': 'd1', 'categoryId': 'cat-old'},
      ],
    });
    expect(
      toDeleted.lines
          .firstWhere((l) => l.label == l10n.assistant.approvalFieldCategory)
          .value,
      '${l10n.assistant.approvalNoCategory} → cat-old',
    );

    final badCreate = await preview(AssistantTool.createDiary, {
      'items': [
        {'content': '新日记', 'time': 'not-a-time'},
      ],
    }, now: () => DateTime(2026, 6, 1, 10, 0));
    expect(badCreate.lines.last.value, 'not-a-time');

    final badUpdate = await preview(AssistantTool.updateDiary, {
      'items': [
        {'id': 'd1', 'content': '覆写正文', 'time': 12345},
      ],
    });
    expect(badUpdate.warning, l10n.assistant.approvalOverwriteWarning);
    expect(
      badUpdate.lines.any(
        (l) =>
            l.label == l10n.assistant.approvalFieldTime &&
            l.value.endsWith('12345'),
      ),
      isTrue,
    );
  });
}
