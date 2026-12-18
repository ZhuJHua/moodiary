import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_assistant/moodiary_assistant.dart';
import 'package:moodiary_assistant/src/data/chat_repository.dart';
import 'package:moodiary_assistant/src/data/llm_preset_repository.dart';
import 'package:moodiary_assistant/src/data/llm_provider_repository.dart';
import 'package:moodiary_assistant/src/presentation/tool_approval_card.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_semantic/moodiary_semantic.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _Presets extends Fake implements LlmPresetRepository {
  @override
  int get cachedAt => 0;
}

class _Index extends Fake implements EmbedIndexService {
  @override
  bool get enabled => false;
}

class _Service implements AssistantService {
  bool? allowed;
  int requests = 0;

  @override
  Stream<AssistantStreamEvent> chat(AssistantChatRequest request) async* {
    if (++requests == 1) {
      const args = '{"items":[{"name":"Travel"}]}';
      yield const AssistantStreamEvent.toolStarted(
        callId: '1',
        name: 'create_category',
        argsJson: args,
      );
      allowed = await request.toolGate!('1', 'create_category', args);
      yield const AssistantStreamEvent.toolFinished(
        callId: '1',
        result: 'skipped',
      );
    }
    yield const AssistantStreamEvent.text('Done');
  }
}

void main() {
  late ChatRepository chats;
  late LlmProviderRepository providers;
  late MoodiaryDatabase db;
  late _Service service;
  late String settings;
  final provider = LlmProvider.create(
    name: 'Local',
    type: .openaiCompletions,
    baseUrl: 'https://example.com',
    defaultModel: 'model-one',
    models: ['model-two'],
    sortOrder: 0,
    reasoning: true,
    toolCall: true,
    attachment: true,
  );
  setUpAll(setupPluralResolvers);
  setUp(() {
    final secure = MemorySecureKVStorage();
    KVStore.installForTesting(MemoryKVStorage());
    SecureKVStore.installForTesting(secure);
    addTearDown(KVStore.resetForTesting);
    addTearDown(SecureKVStore.resetForTesting);
    db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    providers = LlmProviderRepository(db, secure);
    addTearDown(providers.dispose);
    chats = ChatRepository(db);
    addTearDown(chats.dispose);
    service = _Service();
    settings = '';
  });

  Future<void> mount(
    WidgetTester tester, {
    bool configured = true,
    bool windows = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 860);
    addTearDown(tester.view.reset);
    if (configured) {
      await providers.upsertProvider(provider);
      await providers.setKey(provider.id, 'key');
      MoodiaryKVs.assistantDisclaimerAccepted.set(true);
    }
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          moodiaryDatabaseProvider.overrideWithValue(db),
          chatRepositoryProvider.overrideWithValue(chats),
          llmProviderRepositoryProvider.overrideWithValue(providers),
          llmPresetRepositoryProvider.overrideWithValue(_Presets()),
          assistantServiceProvider.overrideWithValue(service),
          embedIndexServiceProvider.overrideWithValue(_Index()),
        ],
        child: TranslationProvider(
          child: MuiTestApp(
            density: const MuiDensity.pointer(),
            platform: windows ? .windows : .macOS,
            brightness: windows ? .dark : .light,
            home: DesktopAssistantPage(
              openSettings: (path, {providerId}) => settings = path,
              openDiary: (_) {},
              pasteImage: ({required insertFiles, required insertPng}) async =>
                  false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).first);
    await tester.pumpAndSettle();
  }

  Future<ChatSession> seed(String title, int age) async {
    final session =
        ChatSession.create(
          providerId: provider.id,
          model: provider.defaultModel,
        ).copyWith(
          title: title,
          updatedAt: DateTime.now().subtract(Duration(days: age)),
        );
    await chats.upsertSession(session);
    return session;
  }

  testWidgets('unconfigured assistant opens provider settings without a rail', (
    tester,
  ) async {
    await mount(tester, configured: false);
    expect(find.byType(MDockedPane), findsNothing);
    expect(find.byIcon(LucideIcons.cloudOff), findsOneWidget);
    await tap(tester, l10n.assistant.connectModel);
    expect(settings, AssistantProvidersRoute.path);
  });

  testWidgets('composer preserves text paste and IME candidate confirmation', (
    tester,
  ) async {
    await mount(tester, windows: true);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') return {'text': 'paste'};
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final field = find.byType(EditableText);
    await tester.enterText(field, 'Test ');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    final controller = tester.widget<EditableText>(field).controller;
    expect(controller.text, 'Test paste');
    controller.value = const TextEditingValue(
      text: 'ni',
      selection: TextSelection.collapsed(offset: 2),
      composing: TextRange(start: 0, end: 2),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(controller.text, 'ni');
    expect(service.requests, 0);
  });

  testWidgets(
    'rail groups sessions and switches between history and a fresh draft',
    (tester) async {
      await seed('Older', 10);
      await seed('Recent', 2);
      await seed('Today chat', 0);
      await mount(tester, windows: true);
      expect(find.text('Today chat'), findsNWidgets(2));
      expect(find.text(l10n.assistant.historyEarlier), findsOneWidget);
      expect(find.text(l10n.assistant.historyLast7), findsOneWidget);
      await tap(tester, 'Older');
      expect(find.text('Older'), findsNWidgets(2));
      await tester.tap(find.byIcon(LucideIcons.panelLeft));
      await tester.pumpAndSettle();
      expect(
        tester.widget<MDockedPane>(find.byType(MDockedPane)).collapsed,
        isTrue,
      );
      await tester.tap(find.byIcon(LucideIcons.squarePen).last);
      await tester.pumpAndSettle();
      expect(find.text(l10n.assistant.emptySubtitle), findsOneWidget);
      expect(await chats.getAllSessions(), hasLength(3));
    },
  );

  testWidgets('hover menu renames a chat and deletion opens the next chat', (
    tester,
  ) async {
    await seed('Previous', 2);
    final current = await seed('Latest', 0);
    await mount(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(
      location: tester.getCenter(find.text('Latest').first),
    );
    addTearDown(mouse.removePointer);
    await tester.pumpAndSettle();
    expect(find.byIcon(LucideIcons.ellipsis), findsNWidgets(2));
    await tester.tap(
      find
          .byIcon(LucideIcons.ellipsis)
          .at(
            tester.getCenter(find.byIcon(LucideIcons.ellipsis).first).dx < 256
                ? 0
                : 1,
          ),
    );
    await tester.pumpAndSettle();
    await tap(tester, l10n.assistant.renameChat);
    final prompt = find.byType(EditableText).last;
    await tester.enterText(prompt, 'Renamed');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect((await chats.getSession(current.id))!.title, 'Renamed');
    expect(find.text('Renamed'), findsNWidgets(2));
    await tester.tap(
      find.text('Renamed').first,
      buttons: kSecondaryMouseButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    await tap(tester, l10n.assistant.deleteChat);
    await tap(tester, l10n.common.delete);
    expect(await chats.getSession(current.id), isNull);
    expect(find.text('Previous'), findsNWidgets(2));
  });

  testWidgets('permission override is local to the active conversation', (
    tester,
  ) async {
    await seed('Previous', 2);
    await seed('Latest', 0);
    await mount(tester);
    await tap(tester, l10n.assistant.permissionConfirm);
    expect(find.text(l10n.assistant.permissionSessionOnly), findsOneWidget);
    await tap(tester, l10n.assistant.permissionAuto);
    expect(find.text(l10n.assistant.permissionAuto), findsOneWidget);
    await tap(tester, 'Previous');
    expect(find.text(l10n.assistant.permissionConfirm), findsOneWidget);
  });

  testWidgets('model picker opens above chip, filters, and saves effort', (
    tester,
  ) async {
    await mount(tester);
    await tap(tester, 'model-one');
    expect(
      tester.getTopLeft(find.byType(EditableText).first).dy,
      lessThan(tester.getTopLeft(find.byType(EditableText).last).dy),
    );
    await tester.enterText(find.byType(EditableText).first, 'two');
    await tester.pumpAndSettle();
    await tap(tester, 'model-two');
    await tap(tester, l10n.assistant.reasoningLevelHigh);
    expect(MoodiaryKVs.assistantLastModelId.get(), 'model-two');
    expect(MoodiaryKVs.assistantReasoningEffort.get(), 'high');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsOneWidget);
  });

  testWidgets(
    'deactivating assistant while model picker is open hides overlay cleanly',
    (tester) async {
      final active = ValueNotifier<bool>(true);
      addTearDown(active.dispose);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 860);
      addTearDown(tester.view.reset);
      await providers.upsertProvider(provider);
      await providers.setKey(provider.id, 'key');
      MoodiaryKVs.assistantDisclaimerAccepted.set(true);
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            moodiaryDatabaseProvider.overrideWithValue(db),
            chatRepositoryProvider.overrideWithValue(chats),
            llmProviderRepositoryProvider.overrideWithValue(providers),
            llmPresetRepositoryProvider.overrideWithValue(_Presets()),
            assistantServiceProvider.overrideWithValue(service),
            embedIndexServiceProvider.overrideWithValue(_Index()),
          ],
          child: TranslationProvider(
            child: ValueListenableBuilder<bool>(
              valueListenable: active,
              builder: (_, isActive, _) => MuiTestApp(
                density: const MuiDensity.pointer(),
                platform: .macOS,
                home: DesktopAssistantPage(
                  active: isActive,
                  openSettings: (path, {providerId}) => settings = path,
                  openDiary: (_) {},
                  pasteImage: ({
                    required insertFiles,
                    required insertPng,
                  }) async => false,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tap(tester, 'model-one');
      expect(find.byType(EditableText), findsNWidgets(2));
      active.value = false;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(EditableText), findsOneWidget);
      active.value = true;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Shift+Enter adds a line, Enter sends, a reply declines pending approval',
    (tester) async {
      await seed('Travel', 0);
      await mount(tester);
      final field = find.byType(EditableText);
      await tester.enterText(field, 'Hello');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(tester.widget<EditableText>(field).controller.text, 'Hello\n');
      expect(service.requests, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(find.byType(ToolApprovalCard), findsOneWidget);
      expect(find.text(l10n.assistant.pendingApproval), findsOneWidget);
      await tester.enterText(field, 'Wait');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(minutes: 5));
      expect(service.allowed, isFalse);
      expect(service.requests, 2);
      expect(find.byType(ToolApprovalCard), findsNothing);
    },
  );
}
