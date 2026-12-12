import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_assistant/src/presentation/assistant_page.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets('正文和展开的推理详情渲染 Markdown 复选框与单选标记', (tester) async {
    await tester.pumpWidget(
      TranslationProvider(
        child: const MuiTestApp(
          home: MScaffold(
            body: AssistantBubble(
              text: '[x] Reply check\n\n(x) Reply radio',
              reasoning: '[ ] Detail check\n\n( ) Detail radio',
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
    Iterable<bool> checkedStates({required bool radio}) => find.semantics
        .byPredicate((node) {
          final flags = node.flagsCollection;
          return (flags.isChecked == .isTrue || flags.isChecked == .isFalse) &&
              flags.isInMutuallyExclusiveGroup == radio;
        })
        .evaluate()
        .map((node) => node.flagsCollection.isChecked == .isTrue);
    expect(checkedStates(radio: false), [true]);
    expect(checkedStates(radio: true), [true]);
    await tester.tap(find.byIcon(LucideIcons.chevronDown));
    await tester.pumpAndSettle();
    expect(checkedStates(radio: false), unorderedEquals([true, false]));
    expect(checkedStates(radio: true), unorderedEquals([true, false]));
  });

  testWidgets('消息流结束后可跨段落、代码与列表复制；菜单随消息关闭', (tester) async {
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
    const start = 'First paragraph\n\nSecond paragraph\n\n```dart\n';
    final code = 'final value = 1; // ${'a' * 150}';
    final complete = '$start$code\n```\n\n- apple\n- pear';
    final theme = buildMuiTheme(
      brightness: .light,
      density: const MuiDensity.pointer(),
    );
    Future<void> render(String text, {bool streaming = true}) async {
      await tester.pumpWidget(
        TranslationProvider(
          child: MuiTestApp(
            theme: theme,
            home: MScaffold(
              body: ListView.builder(
                itemCount: 35,
                itemBuilder: (_, index) => index == 0
                    ? AssistantBubble(
                        text: text,
                        reasoning: '',
                        thinkingMillis: 0,
                        thinkingActive: false,
                        inputTokens: 0,
                        outputTokens: 0,
                        toolCalls: const [],
                        diaryCitations: const [],
                        streaming: streaming,
                        showUsage: false,
                      )
                    : MSelectionArea(
                        child: SizedBox(
                          height: 100,
                          child: Text('other $index'),
                        ),
                      ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> shortcut(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();
    }

    Future<void> menu() async {
      await tester.tapAt(
        const Offset(12, 10),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      expect(find.text('Copy'), findsOneWidget);
      final selectAll = WidgetsLocalizations.of(
        tester.element(find.text('Copy')),
      ).selectAllButtonLabel;
      expect(
        tester.getTopLeft(find.text(selectAll)).dy,
        greaterThan(tester.getBottomLeft(find.text('Copy')).dy),
      );
    }

    await render('First paragraph\n\nSecond paragraph\n\n``');
    await menu();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsNothing);
    await render('${start}final');
    await render(complete, streaming: false);
    await shortcut(LogicalKeyboardKey.keyA);
    await shortcut(LogicalKeyboardKey.keyC);
    expect(copied, 'First paragraph\nSecond paragraph\n$code\napple\npear');
    final codeLine = find.text(code, findRichText: true).last;
    final originalX = tester.getTopLeft(codeLine).dx;
    await tester.dragFrom(
      Offset(300, tester.getCenter(codeLine).dy),
      const Offset(-220, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(codeLine).dx, lessThan(originalX));
    await tester.tap(find.widgetWithText(MButton, l10n.assistant.copyTooltip));
    await tester.pump();
    expect(copied, code);
    await menu();
    await tester.tapAt(const Offset(650, 520));
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsNothing);
    await menu();
    await tester.drag(find.byType(ListView), const Offset(0, -1700));
    await tester.pumpAndSettle();
    expect(find.byType(AssistantBubble), findsNothing);
    expect(find.text('Copy'), findsNothing);
    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    await menu();
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(copied, 'First');
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
