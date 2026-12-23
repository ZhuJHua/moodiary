import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_assistant/src/presentation/chat/conversation_messages.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets('assistant bubble copies across paragraphs, code, and lists', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = call.arguments['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    const code = 'final value = 1;';
    const text =
        'First paragraph\n\nSecond paragraph\n\n```dart\n$code\n```\n\n- apple\n- pear';
    await tester.pumpWidget(
      TranslationProvider(
        child: const MuiTestApp(
          home: MScaffold(
            body: AssistantBubble(
              text: text,
              reasoning: '',
              thinkingMillis: 0,
              thinkingActive: false,
              inputTokens: 0,
              outputTokens: 0,
              toolCalls: [],
              diaryCitations: [],
              streaming: false,
              showUsage: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> shortcut(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();
    }

    await tester.tapAt(const Offset(12, 10));
    await tester.pump();
    await shortcut(LogicalKeyboardKey.keyA);
    await shortcut(LogicalKeyboardKey.keyC);
    expect(copied, 'First paragraph\nSecond paragraph\n$code\napple\npear');

    await tester.tap(find.widgetWithText(MButton, l10n.assistant.copyTooltip));
    await tester.pump();
    expect(copied, code);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
