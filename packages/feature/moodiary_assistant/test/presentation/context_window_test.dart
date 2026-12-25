import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/moodiary_assistant.dart';
import 'package:moodiary_assistant/src/application/chat_items.dart';
import 'package:moodiary_assistant/src/data/assistant.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/data/chat_repository.dart';
import 'package:moodiary_assistant/src/data/llm_provider_repository.dart';
import 'package:moodiary_assistant/src/presentation/chat/context_window_button.dart';
import 'package:moodiary_assistant/src/presentation/chat/mobile_assistant_page.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';

import '../support.dart';

const _cloudPresets = [
  LlmProviderPreset(
    id: 'preset-cloud',
    name: 'Cloud',
    models: [
      LlmModelPreset(
        id: 'cloud-128k',
        name: 'Cloud 128K',
        protocol: .openaiCompletions,
        baseUrl: 'https://example.com/v1',
        contextLimit: 128000,
        outputLimit: 8192,
        toolCall: true,
        reasoning: false,
        inputModalities: ['text', 'image'],
      ),
    ],
  ),
];

class _CloudService implements AssistantService {
  @override
  Stream<AssistantStreamEvent> chat(AssistantChatRequest request) async* {
    if (!request.tools &&
        request.systemPrompt == buildCompactionSystemPrompt()) {
      yield const AssistantStreamEvent.text(
        'Facts:\n- Cloud compacted summary',
      );
      return;
    }
    yield const AssistantStreamEvent.text('Cloud reply');
    yield const AssistantStreamEvent.turn(
      finishReason: 'stop',
      inputTokens: 32000,
    );
    yield const AssistantStreamEvent.usage(32000, 500);
  }
}

void main() {
  late MoodiaryDatabase db;
  late ChatRepository chats;
  late LlmProviderRepository providers;
  late _CloudService service;
  final cloudProvider = LlmProvider.create(
    name: 'Cloud',
    type: .openaiCompletions,
    baseUrl: 'https://example.com/v1',
    defaultModel: 'cloud-128k',
    presetId: 'preset-cloud',
    sortOrder: 0,
    toolCall: true,
    attachment: true,
  );

  setUpAll(() async {
    await setupPluralResolvers();
    await LocaleSettings.setLocale(AppLocale.zh);
  });

  setUp(() async {
    LocaleSettings.setLocaleSync(AppLocale.zh);
    final secure = MemorySecureKVStorage();
    KVStore.installForTesting(MemoryKVStorage());
    SecureKVStore.installForTesting(secure);
    addTearDown(KVStore.resetForTesting);
    addTearDown(SecureKVStore.resetForTesting);
    db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    chats = ChatRepository(db);
    addTearDown(chats.dispose);
    providers = LlmProviderRepository(db, secure);
    addTearDown(providers.dispose);
    service = _CloudService();
    await providers.upsertProvider(cloudProvider);
    await providers.setKey(cloudProvider.id, 'key');
    MoodiaryKVs.assistantDisclaimerAccepted.set(true);
    MoodiaryKVs.assistantLocalDisclaimerAccepted.set(true);
  });

  Future<void> mountDesktop(
    WidgetTester tester, {
    FakeLocalBackend? device,
    ({String id, int sequence})? session,
    ({String id, int sequence})? citation,
  }) => mountAssistantApp(
    tester,
    db: db,
    chats: chats,
    providers: providers,
    presets: FakePresets(_cloudPresets),
    service: service,
    device: device,
    home: DesktopAssistantPage(
      session: session,
      citation: citation,
      openSettings: (_, {providerId}) {},
      openDiary: (_) {},
    ),
  );

  Future<void> mountMobile(WidgetTester tester, {String? sessionId}) =>
      mountAssistantApp(
        tester,
        db: db,
        chats: chats,
        providers: providers,
        presets: FakePresets(_cloudPresets),
        service: service,
        mobile: true,
        home: MobileAssistantPage(initialSessionId: sessionId),
      );

  testWidgets(
    'desktop renders 32x32 ring, updates live with draft & citation, and auto-dismisses popover on Enter send',
    (tester) async {
      await mountDesktop(tester, citation: (id: 'diary-1', sequence: 1));

      final buttonFinder = find.byType(ContextWindowButton);
      expect(buttonFinder, findsOneWidget);
      expect(tester.getSize(buttonFinder), const Size(32, 32));
      expect(find.textContaining('%'), findsNothing);

      final plusBtnBefore = tester.getTopLeft(find.byIcon(LucideIcons.plus));
      final sendBtnBefore = tester.getTopLeft(find.byIcon(LucideIcons.arrowUp));

      await tester.tap(buttonFinder);
      await tester.pumpAndSettle();

      expect(find.text('上下文窗口'), findsOneWidget);
      expect(find.text('指令和工具'), findsOneWidget);
      expect(find.text('对话'), findsNWidgets(2));
      expect(find.text('可用'), findsOneWidget);
      expect(find.text('2.1K / 128K token'), findsOneWidget);
      expect(find.text('压缩'), findsNothing);

      await tester.enterText(find.byType(EditableText), 'a' * 4000);
      await tester.pump();
      expect(find.text('3.1K / 128K token'), findsOneWidget);

      final c = tester
          .widget<ContextWindowButton>(find.byType(ContextWindowButton))
          .conversation;
      c.clearCitation();
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byIcon(LucideIcons.plus)).dx,
        plusBtnBefore.dx,
      );
      expect(
        tester.getTopLeft(find.byIcon(LucideIcons.arrowUp)).dx,
        sendBtnBefore.dx,
      );

      // Sending via Enter automatically hides the open ContextWindowButton popover.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('上下文窗口'), findsNothing);
    },
  );

  testWidgets(
    'desktop saved local session shows persisted usage, compact ("压缩"), and restore ("恢复")',
    (tester) async {
      final session = ChatSession.create(
        providerId: localProviderId,
        model: 'local-16k',
      );
      await chats.upsertSession(session);
      final t0 = DateTime.utc(2026, 6, 1, 9);
      for (var i = 0; i < 6; i++) {
        await chats.addMessage(
          AssistantTurn.user(
            'Question $i ' * 25,
            createdAt: t0.add(Duration(minutes: i * 2)),
          ).toRecord(session.id),
        );
        await chats.addMessage(
          AssistantTurn.assistant(
                'a' * 800,
                createdAt: t0.add(Duration(minutes: i * 2 + 1)),
                model: 'local-16k',
                providerId: localProviderId,
              )
              .copyWith(
                inputTokens: i == 5 ? 13000 : 0,
                outputTokens: i == 5 ? 2500 : 0,
              )
              .toRecord(session.id),
        );
      }

      setAssistantDefault(localProviderId);
      await mountDesktop(
        tester,
        device: FakeLocalBackend(contextLimit: 16384),
        session: (id: session.id, sequence: 1),
      );

      // 13200 / 16384 = 80.57% -> 81%, binary 1024 units (12.9K / 16K).
      await tester.tap(find.byType(ContextWindowButton));
      await tester.pumpAndSettle();

      expect(find.text('已用 81%'), findsOneWidget);
      expect(find.text('12.9K / 16K token'), findsOneWidget);
      expect(find.text('1.3K'), findsOneWidget);
      expect(find.text('压缩'), findsOneWidget);

      await tester.tap(find.text('压缩'));
      await tester.pumpAndSettle();

      expect(find.text('恢复'), findsOneWidget);
      expect(find.text('压缩'), findsNothing);
      expect(find.text('已用 81%'), findsNothing);

      await tester.tap(find.text('恢复'));
      await tester.pumpAndSettle();

      expect(find.text('压缩'), findsOneWidget);
      expect(find.text('恢复'), findsNothing);
    },
  );

  testWidgets(
    'mobile renders 40x40 ring before send button and opens MSheet with Compact / Restore',
    (tester) async {
      final session = ChatSession.create(
        providerId: cloudProvider.id,
        model: 'cloud-128k',
      );
      await chats.upsertSession(session);
      final t0 = DateTime.utc(2026, 6, 2, 10);
      for (var i = 0; i < 6; i++) {
        await chats.addMessage(
          AssistantTurn.user(
            'Mobile user $i ' * 20,
            createdAt: t0.add(Duration(minutes: i * 2)),
          ).toRecord(session.id),
        );
        await chats.addMessage(
          AssistantTurn.assistant(
                'a' * 2000,
                createdAt: t0.add(Duration(minutes: i * 2 + 1)),
                model: 'cloud-128k',
                providerId: cloudProvider.id,
              )
              .copyWith(
                inputTokens: i == 5 ? 32000 : 0,
                outputTokens: i == 5 ? 4000 : 0,
              )
              .toRecord(session.id),
        );
      }

      await mountMobile(tester, sessionId: session.id);

      final ringFinder = find.byType(ContextWindowButton);
      final sendFinder = find.byIcon(LucideIcons.arrowUp).last;
      expect(ringFinder, findsOneWidget);
      expect(tester.getSize(ringFinder), const Size(40, 40));
      expect(
        tester.getCenter(ringFinder).dx,
        lessThan(tester.getCenter(sendFinder).dx),
      );

      await tester.tap(ringFinder);
      await tester.pumpAndSettle();

      expect(find.text('上下文窗口'), findsOneWidget);
      expect(find.text('已用 25%'), findsOneWidget);
      expect(find.text('32.5K / 128K token'), findsOneWidget);
      expect(find.text('压缩'), findsOneWidget);

      await tester.tap(find.text('压缩'));
      await tester.pumpAndSettle();
      expect(find.text('恢复'), findsOneWidget);
    },
  );

  testWidgets(
    'CustomLlmModel contextLimit and displayName flow into ContextWindowButton and composer chip',
    (tester) async {
      final customProvider = LlmProvider.create(
        name: 'My Proxy',
        type: .openaiCompletions,
        baseUrl: 'https://proxy.example.com/v1',
        defaultModel: 'deepseek-ai/DeepSeek-V3',
        customModels: const [
          CustomLlmModel(
            id: 'default-128k',
            toolCall: false,
            reasoning: true,
            attachment: true,
          ),
          CustomLlmModel(
            id: 'deepseek-ai/DeepSeek-V3',
            name: 'DeepSeek V3',
            contextLimit: 200000,
            outputLimit: 16384,
            toolCall: true,
            reasoning: false,
            attachment: false,
          ),
        ],
        sortOrder: 1,
      );
      await providers.upsertProvider(customProvider);
      await providers.setKey(customProvider.id, 'proxy-key');
      setAssistantDefault(customProvider.id);

      await mountDesktop(tester);

      expect(find.text('DeepSeek V3'), findsOneWidget);

      await tester.tap(find.text('DeepSeek V3'));
      await tester.pumpAndSettle();
      expect(find.text('200K'), findsOneWidget);
      expect(find.text('推理'), findsOneWidget);
      expect(find.text('视觉'), findsNWidgets(2));
      expect(find.text('工具'), findsNWidgets(2));
      await tester.tap(find.text('DeepSeek V3').first);
      await tester.pumpAndSettle();

      await tester.tap(find.byType(ContextWindowButton));
      await tester.pumpAndSettle();
      expect(find.text('2.1K / 200K token'), findsOneWidget);

      final conversation = tester
          .widget<ContextWindowButton>(find.byType(ContextWindowButton))
          .conversation;
      await conversation.applyModel((
        providerId: customProvider.id,
        modelId: 'default-128k',
        level: null,
      ));
      await tester.pumpAndSettle();
      expect(find.text('250 / 128K token'), findsOneWidget);
    },
  );

  test(
    'ring active arc color follows accent, warning, and danger thresholds',
    () {
      final colors = buildMuiTheme(brightness: .light).colors;
      expect(contextWindowRingColor(colors, 0.0), colors.accent);
      expect(contextWindowRingColor(colors, 0.779), colors.accent);
      expect(
        contextWindowRingColor(colors, 0.78),
        colors.status(.warning).solid,
      );
      expect(
        contextWindowRingColor(colors, 0.899),
        colors.status(.warning).solid,
      );
      expect(
        contextWindowRingColor(colors, 0.90),
        colors.status(.danger).solid,
      );
      expect(contextWindowRingColor(colors, 1.0), colors.status(.danger).solid);
    },
  );
}
