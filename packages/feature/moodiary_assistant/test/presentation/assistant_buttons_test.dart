import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_assistant/src/assistant_providers.dart';
import 'package:moodiary_assistant/src/data/chat_repository.dart';
import 'package:moodiary_assistant/src/data/llm_preset_repository.dart';
import 'package:moodiary_assistant/src/data/llm_provider_repository.dart';
import 'package:moodiary_assistant/src/presentation/assistant_page.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _Chats extends Fake implements ChatRepository {
  _Chats(LlmProvider provider)
    : session = ChatSession.create(
        providerId: provider.id,
        model: provider.defaultModel,
      );
  final ChatSession session;

  @override
  Future<ChatSession?> getSession(String id) async =>
      id == session.id ? session : null;

  @override
  Future<List<ChatMessage>> getMessages(String sessionId) async => [
    ChatMessage.create(
      sessionId: sessionId,
      role: 'user',
      content: 'Saved question',
    ),
    ChatMessage.create(
      sessionId: sessionId,
      role: 'assistant',
      content: 'Saved answer',
    ),
  ];
}

class _Presets extends Fake implements LlmPresetRepository {}

class _Providers extends Fake implements LlmProviderRepository {
  final provider = LlmProvider.create(
    name: 'Test',
    type: .openaiCompletions,
    baseUrl: '',
    defaultModel: 'LLM-Model',
    sortOrder: 0,
    attachment: true,
  );

  @override
  Future<LlmProvider?> getActiveProvider() async => provider;

  @override
  Future<LlmProvider?> getProvider(String id) async =>
      id == provider.id ? provider : null;

  @override
  Future<List<LlmProvider>> getAllProviders() async => [provider];

  @override
  Future<String?> getKey(String id) async => 'test';
}

void main() {
  testWidgets('composer and conversation actions have one accessible name', (
    tester,
  ) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    MoodiaryKVs.assistantDisclaimerAccepted.set(true);
    final providers = _Providers();
    final chats = _Chats(providers.provider);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          chatRepositoryProvider.overrideWithValue(chats),
          llmPresetRepositoryProvider.overrideWithValue(_Presets()),
          llmProviderRepositoryProvider.overrideWithValue(providers),
        ],
        child: TranslationProvider(
          child: MuiTestApp(
            home: AssistantPage(initialSessionId: chats.session.id),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Saved answer', findRichText: true), findsOneWidget);
    for (final label in [
      l10n.assistant.copyTooltip,
      l10n.assistant.regenerate,
      'LLM-Model',
    ]) {
      final node = find.semantics.byLabel(label).evaluate().single;
      expect(
        node,
        isSemantics(
          label: label,
          tooltip: '',
          isButton: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
    }

    final send = find.semantics.byLabel(l10n.assistant.send);
    expect(
      send.evaluate().single,
      isSemantics(isButton: true, isEnabled: false, hasTapAction: false),
    );
    expect(send.evaluate().single.getSemanticsData().tooltip, isEmpty);
    SemanticsFinder tooltipButton(String message) => find.semantics.byPredicate(
      (node) => node.getSemanticsData().tooltip == message,
    );
    for (final message in [l10n.assistant.toolSendImage, l10n.common.more]) {
      final node = tooltipButton(message).evaluate().single;
      expect(node.label, isEmpty);
      expect(node, isSemantics(isButton: true, hasTapAction: true));
    }

    final draft = List.filled(10, 'draft').join('\n');
    await tester.enterText(find.byType(EditableText), draft);
    await tester.pumpAndSettle();
    expect(
      send.evaluate().single,
      isSemantics(isButton: true, isEnabled: true, hasTapAction: true),
    );
    final fullscreen = tooltipButton(l10n.assistant.composerFullscreen);
    expect(
      fullscreen.evaluate().single,
      isSemantics(isButton: true, hasTapAction: true),
    );
    tester.semantics.tap(fullscreen);
    await tester.pumpAndSettle();
    expect(find.text(l10n.assistant.composerFullscreen), findsOneWidget);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      draft,
    );
  });
}
