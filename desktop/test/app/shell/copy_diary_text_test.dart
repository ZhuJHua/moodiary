import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _Diaries extends Fake implements DiaryRepository {
  @override
  Future<Diary?> getDiaryByBusinessId(String id) async => switch (id) {
    'missing' => null,
    _ => Diary.empty(type: .tiptap).copyWith(
      content: '{"type":"doc"}',
      contentText: id == 'empty' ? '' : 'First line\nSecond line',
    ),
  };
}

void main() {
  testWidgets(
    'desktop share copies plain text only and preserves clipboard on empty entries',
    (tester) async {
      final copied = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );

      const key = ValueKey('share');
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [diaryRepositoryProvider.overrideWithValue(_Diaries())],
          child: TranslationProvider(
            child: MuiTestApp(
              home: Consumer(key: key, builder: (_, _, _) => const SizedBox()),
            ),
          ),
        ),
      );
      final context = tester.element(find.byKey(key));
      for (final id in ['entry', 'empty', 'missing']) {
        if (context.mounted) {
          await copyDiaryText(context, context as WidgetRef, id);
        }
      }
      expect(copied, ['First line\nSecond line']);
    },
  );
}
