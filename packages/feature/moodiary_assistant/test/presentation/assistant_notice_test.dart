import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_assistant/src/presentation/chat/assistant_notice.dart';
import 'package:moodiary_assistant/src/presentation/chat/conversation_messages.dart';
import 'package:moodiary_assistant/src/presentation/chat/diary_citations.dart';
import 'package:moodiary_assistant/src/presentation/widget/assistant_tool_ui.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

int _detailInits = 0;

class _CountingDetail extends StatefulWidget {
  const _CountingDetail();

  @override
  State<_CountingDetail> createState() => _CountingDetailState();
}

class _CountingDetailState extends State<_CountingDetail> {
  @override
  void initState() {
    super.initState();
    _detailInits++;
  }

  @override
  Widget build(BuildContext context) => const SizedBox(height: 120);
}

void main() {
  Widget host(Widget child) {
    return TranslationProvider(
      child: MuiTestApp(
        locale: const Locale('zh'),
        home: MScaffold(
          body: Align(
            alignment: .topLeft,
            child: SizedBox(width: 360, child: child),
          ),
        ),
      ),
    );
  }

  Widget detail(BuildContext context) =>
      const SizedBox(key: ValueKey('detail'), height: 120, width: 200);

  testWidgets('思考块展开后摘要行消失，标题行不动', (tester) async {
    await tester.pumpWidget(
      host(
        AssistantNotice(
          hideSummaryWhenExpanded: true,
          icon: LucideIcons.brain,
          kind: '已思考 6 秒',
          summary: '第一行思考',
          detail: detail,
        ),
      ),
    );
    expect(find.text('第一行思考'), findsOneWidget);
    final titleTop = tester.getTopLeft(find.text('已思考 6 秒')).dy;

    await tester.tap(find.text('已思考 6 秒'));
    await tester.pumpAndSettle();

    expect(find.text('第一行思考'), findsNothing);
    expect(find.byKey(const ValueKey('detail')), findsOneWidget);
    expect(tester.getTopLeft(find.text('已思考 6 秒')).dy, titleTop);
    expect(find.byIcon(LucideIcons.chevronDown), findsOneWidget);

    await tester.tap(find.text('已思考 6 秒'));
    await tester.pumpAndSettle();
    expect(find.text('第一行思考'), findsOneWidget);
  });

  testWidgets('工具块展开后摘要保留', (tester) async {
    await tester.pumpWidget(
      host(
        AssistantNotice(
          icon: LucideIcons.textSearch,
          kind: '查询日记',
          summary: '3 篇 · 周末',
          detail: detail,
        ),
      ),
    );
    await tester.tap(find.text('查询日记'));
    await tester.pumpAndSettle();
    expect(find.text('3 篇 · 周末'), findsOneWidget);
    expect(find.byKey(const ValueKey('detail')), findsOneWidget);
  });

  testWidgets('工具详情分参数与结果两段', (tester) async {
    await tester.pumpWidget(
      host(
        const AssistantToolDetail(
          args: {
            'keywords': '周末',
            'limit': 8,
            'ids': ['a', 'b'],
          },
          result: '3 matches (showing 3)',
        ),
      ),
    );
    expect(find.text('参数'), findsOneWidget);
    expect(find.text('结果'), findsOneWidget);
    expect(find.text('3 matches (showing 3)'), findsOneWidget);
    expect(
      find.text('keywords: 周末\nlimit: 8\nids: [\n  "a",\n  "b"\n]'),
      findsOneWidget,
    );
  });

  test('formatToolArgs 标量一行、结构缩进', () {
    expect(
      formatToolArgs({'a': 'x', 'b': true, 'c': null}),
      'a: x\nb: true\nc: null',
    );
    expect(
      formatToolArgs({
        'm': {'k': 1},
      }),
      'm: {\n  "k": 1\n}',
    );
  });
  testWidgets('展开全程详情只建一次', (tester) async {
    _detailInits = 0;
    await tester.pumpWidget(
      host(
        const AssistantNotice(
          icon: LucideIcons.bookOpenText,
          kind: '查看日记',
          summary: '2 篇',
          detail: _buildCountingDetail,
        ),
      ),
    );
    expect(_detailInits, 0);

    await tester.tap(find.text('查看日记'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(_detailInits, 1, reason: '动画途中');

    await tester.pumpAndSettle();
    expect(_detailInits, 1, reason: '动画收尾');
  });

  group('版式由篇数决定', () {
    late MoodiaryDatabase db;

    setUp(() {
      db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
    });

    testWidgets('多篇走横向轨', (tester) async {
      await tester.pumpWidget(
        host(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [moodiaryDatabaseProvider.overrideWithValue(db)],
            child: const DiaryCitations(ids: ['a', 'b']),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    });

    testWidgets('单篇走整卡', (tester) async {
      await tester.pumpWidget(
        host(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [moodiaryDatabaseProvider.overrideWithValue(db)],
            child: const DiaryCitations(ids: ['a']),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsNothing);
    });
  });

  group('AssistantBubble streaming spinner', () {
    Widget streamingBubble({
      String text = '',
      String reasoning = '',
      bool thinkingActive = false,
      ({bool loading, int percent})? preparing,
      required List<AssistantToolCall> toolCalls,
      String? awaitingCallId,
    }) => host(
      AssistantBubble(
        text: text,
        reasoning: reasoning,
        thinkingMillis: reasoning.isEmpty ? 0 : 1200,
        thinkingActive: thinkingActive,
        preparing: preparing,
        inputTokens: 0,
        outputTokens: 0,
        toolCalls: toolCalls,
        diaryCitations: const [],
        streaming: true,
        showUsage: false,
        awaitingCallId: awaitingCallId,
      ),
    );

    testWidgets(
      'renders a single spinner from the tool notice while a tool call is active',
      (tester) async {
        await tester.pumpWidget(
          streamingBubble(
            toolCalls: const [
              AssistantToolCall(
                callId: 'c1',
                name: 'search_diaries',
                done: false,
              ),
            ],
          ),
        );
        await tester.pump();

        expect(find.byType(MSpinner), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AssistantNotice),
            matching: find.byType(MSpinner),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'renders no spinner when the unfinished tool call is awaiting confirmation',
      (tester) async {
        await tester.pumpWidget(
          streamingBubble(
            toolCalls: const [
              AssistantToolCall(
                callId: 'c1',
                name: 'create_diary',
                done: false,
              ),
            ],
            awaitingCallId: 'c1',
          ),
        );
        await tester.pump();

        expect(find.byType(MSpinner), findsNothing);
      },
    );

    testWidgets(
      'renders one fallback spinner after thinking or tool calls finish before reply text arrives',
      (tester) async {
        await tester.pumpWidget(
          streamingBubble(
            reasoning: 'Done thinking',
            thinkingActive: false,
            toolCalls: const [
              AssistantToolCall(
                callId: 'c1',
                name: 'search_diaries',
                result: '0 matches',
                done: true,
              ),
            ],
          ),
        );
        await tester.pump();

        expect(find.byType(MSpinner), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AssistantNotice),
            matching: find.byType(MSpinner),
          ),
          findsNothing,
        );
      },
    );

    testWidgets(
      'renders preparing indicator during later tool rounds even when preamble text exists',
      (tester) async {
        await tester.pumpWidget(
          streamingBubble(
            text: 'Checking your entries…',
            preparing: (loading: false, percent: 45),
            toolCalls: const [],
          ),
        );
        await tester.pump();

        expect(find.text('Checking your entries…'), findsOneWidget);
        expect(find.text('正在准备 45%'), findsOneWidget);
        expect(find.byType(MSpinner), findsOneWidget);
      },
    );
  });
}

Widget _buildCountingDetail(BuildContext context) => const _CountingDetail();
