import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/moodiary_assistant.dart';
import 'package:moodiary_assistant/src/application/chat_controller.dart';
import 'package:moodiary_assistant/src/application/chat_items.dart';
import 'package:moodiary_assistant/src/data/assistant.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/data/chat_repository.dart';
import 'package:moodiary_assistant/src/data/llm_provider_repository.dart';
import 'package:moodiary_assistant/src/presentation/chat/conversation_messages.dart';
import 'package:moodiary_assistant/src/presentation/chat/mobile_assistant_page.dart';
import 'package:moodiary_assistant/src/presentation/chat/tool_approval_card.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_native/moodiary_native.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

import '../support.dart';

const _models = ['small', 'large'];

/// Saves one fact per call in [calls] on its first turn, then answers.
class _Device extends FakeLocalBackend {
  _Device({Future<void> Function()? write, this.calls = 1})
    : write = write ?? (() async {}),
      super(
        models: _models,
        reasoning: true,
        levelsOf: (m) => m == 'large' ? const [reasoningOnValue] : const [],
        sizeOf: (id) => '$id GB',
        onComplete: (_) =>
            Stream.value(const AssistantStreamEvent.text('Title')),
      );

  final Future<void> Function() write;
  final int calls;
  final open = Completer<void>();

  @override
  Stream<AssistantStreamEvent> reply(AssistantTurnRequest request) {
    requests.add(request);
    final first = requests.length == 1;
    final output = StreamController<AssistantStreamEvent>();
    var stopped = false;
    void stop() => stopped = true;
    request.control.cancel = stop;
    output
      ..onCancel = stop
      ..onListen = () async {
        if (first) {
          output.add(const AssistantPreparing(.62));
          await open.future;
        }
        for (var i = 0; first && !stopped && i < calls; i++) {
          const args = '{"items":[{"text":"I like hiking."}]}';
          output.add(
            AssistantStreamEvent.toolStarted(
              callId: '$i',
              name: 'remember_fact',
              argsJson: args,
            ),
          );
          final allowed = await request.toolGate('$i', 'remember_fact', args);
          if (allowed) {
            request.control.writing = true;
            await write();
          }
          output.add(
            AssistantStreamEvent.toolFinished(
              callId: '$i',
              result: allowed ? '{"results":[{"ok":true}]}' : 'Skipped:',
            ),
          );
          await Future<void>.value();
          request.control.writing = false;
        }
        if (!stopped) output.add(const AssistantStreamEvent.text('Finished'));
        await output.close();
      };
    return output.stream;
  }
}

class _Chats extends ChatRepository {
  _Chats(super.db);
  final delayed = <String, Future<List<ChatMessage>>>{};
  @override
  Future<List<ChatMessage>> getMessages(String sessionId) =>
      delayed[sessionId] ?? super.getMessages(sessionId);
}

class _Service implements AssistantService {
  bool controlled = false;
  final calls = <AssistantChatRequest>[];
  final streams = <StreamController<AssistantStreamEvent>>[];
  bool? allowed;
  int requests = 0;

  @override
  Stream<AssistantStreamEvent> chat(AssistantChatRequest request) {
    if (!controlled) return _respond(request);
    calls.add(request);
    final stream = StreamController<AssistantStreamEvent>();
    streams.add(stream);
    return stream.stream;
  }

  Stream<AssistantStreamEvent> _respond(AssistantChatRequest request) async* {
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
  late _Chats chats;
  late LlmProviderRepository providers;
  late MoodiaryDatabase db;
  late _Service service;
  late String settings;
  final provider = LlmProvider.create(
    name: 'Local',
    type: .openaiCompletions,
    baseUrl: 'https://example.com',
    defaultModel: 'model-one',
    customModels: const [
      CustomLlmModel(
        id: 'model-one',
        toolCall: true,
        reasoning: true,
        attachment: true,
      ),
      CustomLlmModel(
        id: 'model-two',
        toolCall: true,
        reasoning: true,
        attachment: true,
      ),
    ],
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
    chats = _Chats(db);
    addTearDown(chats.dispose);
    service = _Service();
    settings = '';
  });

  final target = ValueNotifier<({String id, int sequence})?>(null);
  setUp(() => target.value = null);
  Future<void> mount(
    WidgetTester tester, {
    Widget? mobileHome,
    _Device? device,
    bool settle = true,
    bool configured = true,
    bool windows = false,
    ValueListenable<bool>? active,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = mobileHome == null
        ? const Size(1200, 860)
        : const Size(390, 844);
    addTearDown(tester.view.reset);
    if (configured) {
      await providers.upsertProvider(provider);
      await providers.setKey(provider.id, 'key');
      MoodiaryKVs.assistantDisclaimerAccepted.set(true);
      MoodiaryKVs.assistantLocalDisclaimerAccepted.set(true);
    }
    Widget app(bool isActive) => ValueListenableBuilder(
      valueListenable: target,
      builder: (_, session, _) => MuiTestApp(
        density: const MuiDensity.pointer(),
        platform: windows ? .windows : .macOS,
        brightness: windows ? .dark : .light,
        home: DesktopAssistantPage(
          active: isActive,
          session: session,
          openSettings: (path, {providerId}) => settings = path,
          openDiary: (_) {},
        ),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          moodiaryDatabaseProvider.overrideWithValue(db),
          chatRepositoryProvider.overrideWithValue(chats),
          llmProviderRepositoryProvider.overrideWithValue(providers),
          llmPresetRepositoryProvider.overrideWithValue(FakePresets()),
          assistantServiceProvider.overrideWithValue(service),
          localAssistantProvider.overrideWithValue(device),
        ],
        child: TranslationProvider(
          child: mobileHome != null
              ? MuiTestApp(home: mobileHome)
              : active == null
              ? app(true)
              : ValueListenableBuilder<bool>(
                  valueListenable: active,
                  builder: (_, isActive, _) => app(isActive),
                ),
        ),
      ),
    );
    if (settle) await tester.pumpAndSettle();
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
    const images = BasicMessageChannel<Object?>(
      'dev.flutter.pigeon.moodiary_native.ImageTransferApi.readClipboardImages',
      ImageTransferApi.pigeonChannelCodec,
    );
    messenger.setMockDecodedMessageHandler(images, (args) async {
      expect(args, [1]);
      return [<TransferredImage>[]];
    });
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
      await tester.tap(find.byIcon(LucideIcons.panelLeftClose));
      await tester.pumpAndSettle();
      expect(
        tester.widget<MDockedPane>(find.byType(MDockedPane)).collapsed,
        isTrue,
      );
      expect(find.byIcon(LucideIcons.panelLeftOpen), findsOneWidget);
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
      tester.getTopLeft(find.byType(EditableText).last).dy,
      lessThan(tester.getTopLeft(find.byType(EditableText).first).dy),
    );
    await tester.enterText(find.byType(EditableText).last, 'two');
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
  Future<void> frames(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> send(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(EditableText), text);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await frames(tester);
  }

  testWidgets(
    'synced local session on mobile reports missing provider with cloud configured',
    (tester) async {
      final session = ChatSession.create(
        providerId: localProviderId,
        model: _models.first,
      );
      await chats.upsertSession(session);
      await mount(
        tester,
        mobileHome: MobileAssistantPage(initialSessionId: session.id),
      );
      expect(find.text(l10n.assistant.localUnavailable), findsOneWidget);
      expect(service.requests, 0);
    },
  );

  testWidgets(
    'local picker uses sizes, context/capability tags, and thinking permissions',
    (tester) async {
      await mount(tester, device: _Device());
      await tap(tester, 'small');
      expect(find.text('small GB'), findsOneWidget);
      expect(find.text('large GB'), findsOneWidget);
      expect(find.text('16K'), findsNWidgets(2));
      expect(find.text(l10n.assistant.reasoningOff), findsNothing);
      await tap(tester, 'large');
      expect(MoodiaryKVs.assistantLastModelId.get(), 'large');
      await tap(tester, l10n.assistant.reasoningOff);
      expect(MoodiaryKVs.assistantReasoningEffort.get(), reasoningOffValue);
    },
  );

  testWidgets(
    'explicit local switch persists before send and blocks cloud return',
    (tester) async {
      final session = await seed('Existing', 0);
      target.value = (id: session.id, sequence: 1);
      await mount(tester, device: _Device());
      final c = tester
          .widget<ConversationMessages>(find.byType(ConversationMessages))
          .conversation;
      expect(
        await c.applyModel((
          providerId: localProviderId,
          modelId: 'small',
          level: null,
        )),
        isTrue,
      );
      expect((await chats.getSession(session.id))!.providerId, localProviderId);
      expect(
        await c.applyModel((
          providerId: provider.id,
          modelId: 'model-one',
          level: null,
        )),
        isFalse,
      );
    },
  );

  testWidgets(
    'stop during a committing write persists its tool result exactly once',
    (tester) async {
      var writes = 0;
      final committing = Completer<void>();
      final local = _Device(
        write: () {
          writes++;
          return committing.future;
        },
        calls: 2,
      );
      MoodiaryKVs.assistantPermissionMode.set('full');
      await mount(tester, device: local);
      await send(tester, 'remember');
      local.open.complete();
      await frames(tester);
      expect(writes, 1);
      final c = tester
          .widget<ConversationMessages>(find.byType(ConversationMessages))
          .conversation;
      c.stop();
      committing.complete();
      await tester.pumpAndSettle();
      expect(writes, 1);
      expect(c.sending, isFalse);
      final records = await chats.getMessages(c.session!.id);
      expect(records.last.toolCalls.single.result, '{"results":[{"ok":true}]}');
      await c.regenerate();
      await tester.pumpAndSettle();
      expect(local.requests[1].tools, isFalse);
      expect(
        (await chats.getMessages(c.session!.id)).expand((m) => m.toolCalls),
        hasLength(1),
      );
      expect(writes, 1);
    },
  );

  for (final mode in AssistantPermissionMode.values) {
    testWidgets(
      'desktop local provider, progress and memory approval in ${mode.name}',
      (tester) async {
        var writes = 0;
        final local = _Device(write: () async => writes++);
        MoodiaryKVs.assistantPermissionMode.set(mode.id);
        await mount(tester, device: local);
        expect(find.text('small'), findsWidgets);
        await send(tester, 'Please remember');
        expect(
          find.text(l10n.assistant.localPreparing(percent: 62)),
          findsOneWidget,
        );
        local.open.complete();
        await frames(tester);
        if (mode != .full) {
          expect(writes, 0);
          expect(find.byType(ToolApprovalCard), findsOneWidget);
          tester
              .widget<ToolApprovalCard>(find.byType(ToolApprovalCard))
              .onSkip();
        }
        await tester.pumpAndSettle();
        expect(writes, mode == .full ? 1 : 0);
        expect(service.requests, 0);
        expect(local.requests, hasLength(1));
        expect(local.tasks, hasLength(1));
        expect(local.tasks.single.chat, isNotNull);
        expect(local.tasks.single.chat!.history.map((h) => h.text), [
          'Please remember',
          'Finished',
        ]);
      },
    );
  }

  testWidgets(
    'uninstalled local model shows distinct notice, blocks mutations, and unblocks on switch',
    (tester) async {
      final userMsg = AssistantTurn.user('Earlier question');
      final replyMsg = AssistantTurn.assistant(
        'Earlier answer',
        createdAt: userMsg.createdAt.add(const Duration(seconds: 1)),
      );
      final session =
          ChatSession.create(
            providerId: localProviderId,
            model: 'uninstalled-model',
          ).copyWith(
            compactedSummary: 'Compacted summary',
            compactedUpToMessageId: userMsg.id,
            compactedAt: DateTime.utc(2026),
          );
      await chats.upsertSession(session);
      await chats.addMessage(userMsg.toRecord(session.id));
      await chats.addMessage(replyMsg.toRecord(session.id));
      await mount(tester, device: _Device());
      final c = tester
          .widget<ConversationMessages>(find.byType(ConversationMessages))
          .conversation;
      expect(c.isOffline, isTrue);
      expect(c.sessionBlocked, isTrue);
      expect(c.canMutate, isFalse);
      expect(c.pinnedNotice, l10n.assistant.localModelMissing);
      expect(find.text(l10n.assistant.localModelMissing), findsOneWidget);

      // Blocked while model is missing: submit, regenerate, and restoreFullHistory preserve history.
      expect(c.submit('Should not send'), isFalse);
      await c.regenerate();
      await c.restoreFullHistory();
      await tester.pump();
      expect(find.text('Should not send'), findsNothing);
      expect(find.text('Earlier answer'), findsOneWidget);
      expect(
        (await chats.getSession(session.id))!.compactedSummary,
        'Compacted summary',
      );

      // Tapping the banner opens the local model picker and switching unblocks the session.
      await tap(tester, l10n.assistant.localModelMissing);
      await tap(tester, 'small');
      expect(c.sessionBlocked, isFalse);
      expect(c.canMutate, isTrue);
      expect(c.pinnedNotice, isNull);
      await c.restoreFullHistory();
      expect((await chats.getSession(session.id))!.compactedSummary, isNull);
    },
  );

  testWidgets(
    'offline disclaimer gates separately from cloud third-party disclosure',
    (tester) async {
      await providers.upsertProvider(provider);
      await providers.setKey(provider.id, 'key');
      setAssistantDefault(localProviderId);
      await mount(tester, configured: false, device: _Device());
      await tap(tester, l10n.assistant.disclaimerGateAction);
      expect(find.text(l10n.assistant.disclaimerLocalContent), findsOneWidget);
      expect(find.text(l10n.assistant.disclaimerContent), findsNothing);
      await tap(tester, l10n.assistant.disclaimerAgree);
      expect(MoodiaryKVs.assistantLocalDisclaimerAccepted.get(), isTrue);
      expect(MoodiaryKVs.assistantDisclaimerAccepted.get(), isFalse);
      expect(find.text('small'), findsOneWidget);

      await tap(tester, 'small');
      await tap(tester, 'model-one');
      expect(find.text(l10n.assistant.disclaimerGateTitle), findsOneWidget);
      await tap(tester, l10n.assistant.disclaimerGateAction);
      expect(find.text(l10n.assistant.disclaimerContent), findsOneWidget);
      expect(find.text(l10n.assistant.disclaimerLocalContent), findsNothing);
    },
  );

  testWidgets(
    'compaction is blocked while active backend disclaimer is unaccepted',
    (tester) async {
      final session = await seed('Long chat', 0);
      for (var i = 0; i < 12; i++) {
        await chats.addMessage(
          AssistantTurn.user('User message $i ' * 40).toRecord(session.id),
        );
        await chats.addMessage(
          AssistantTurn.assistant('Reply $i ' * 40).toRecord(session.id),
        );
      }
      final local = _Device();
      target.value = (id: session.id, sequence: 1);
      await mount(tester, device: local);
      MoodiaryKVs.assistantLocalDisclaimerAccepted.set(false);
      final c = tester
          .widget<ConversationMessages>(find.byType(ConversationMessages))
          .conversation;
      expect(
        await c.applyModel((
          providerId: localProviderId,
          modelId: 'small',
          level: null,
        )),
        isTrue,
      );
      await tester.pumpAndSettle();
      expect(await c.compact(), isNull);
      expect(local.tasks, isEmpty);
    },
  );

  testWidgets(
    'declining offline disclaimer when switching an existing cloud chat leaves it unpinned on cloud',
    (tester) async {
      final session = await seed('Cloud chat', 0);
      await chats.addMessage(
        AssistantTurn.user('Keep my cloud chat').toRecord(session.id),
      );
      target.value = (id: session.id, sequence: 1);
      await mount(tester, device: _Device());
      MoodiaryKVs.assistantLocalDisclaimerAccepted.set(false);

      await tap(tester, 'model-one');
      await tap(tester, 'small');
      expect(find.text(l10n.assistant.disclaimerLocalContent), findsOneWidget);
      await tap(tester, l10n.assistant.disclaimerDecline);

      final c = tester
          .widget<ConversationMessages>(find.byType(ConversationMessages))
          .conversation;
      expect(c.pinned, isFalse);
      expect((await chats.getSession(session.id))!.providerId, provider.id);
      expect(find.text('Keep my cloud chat'), findsOneWidget);
      expect(find.text('model-one'), findsOneWidget);
      expect(find.text(l10n.assistant.disclaimerGateTitle), findsNothing);
    },
  );

  testWidgets(
    'unavailable local session never demands cloud disclaimer, stays read-only, and recovers when available',
    (tester) async {
      final userMsg = AssistantTurn.user('Synced local note');
      final replyMsg = AssistantTurn.assistant(
        'Synced local reply',
        createdAt: userMsg.createdAt.add(const Duration(seconds: 1)),
      );
      final session =
          ChatSession.create(
            providerId: localProviderId,
            model: _models.first,
          ).copyWith(
            compactedSummary: 'Earlier summary',
            compactedUpToMessageId: userMsg.id,
            compactedAt: DateTime.utc(2026),
          );
      await chats.upsertSession(session);
      await chats.addMessage(userMsg.toRecord(session.id));
      await chats.addMessage(replyMsg.toRecord(session.id));
      await providers.upsertProvider(provider);
      await providers.setKey(provider.id, 'key');
      MoodiaryKVs.assistantDisclaimerAccepted.set(false);

      final localBackend = ValueNotifier<_Device?>(null);
      addTearDown(localBackend.dispose);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 860);
      addTearDown(tester.view.reset);
      target.value = (id: session.id, sequence: 1);

      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            moodiaryDatabaseProvider.overrideWithValue(db),
            chatRepositoryProvider.overrideWithValue(chats),
            llmProviderRepositoryProvider.overrideWithValue(providers),
            llmPresetRepositoryProvider.overrideWithValue(FakePresets()),
            assistantServiceProvider.overrideWithValue(service),
            localAssistantProvider.overrideWith(
              (ref) => watchListenable(ref, localBackend),
            ),
          ],
          child: TranslationProvider(
            child: ValueListenableBuilder(
              valueListenable: target,
              builder: (_, activeSession, _) => MuiTestApp(
                density: const MuiDensity.pointer(),
                platform: .macOS,
                home: DesktopAssistantPage(
                  session: activeSession,
                  openSettings: (path, {providerId}) => settings = path,
                  openDiary: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final c = tester
          .widget<ConversationMessages>(find.byType(ConversationMessages))
          .conversation;
      for (final accepted in [false, true]) {
        MoodiaryKVs.assistantLocalDisclaimerAccepted.set(accepted);
        await tester.pump();
        expect(c.isOffline, isTrue);
        expect(c.backendUnavailable, isTrue);
        expect(find.text(l10n.assistant.disclaimerGateTitle), findsNothing);
        expect(find.text(l10n.assistant.localUnavailable), findsOneWidget);
        expect(find.text('Synced local note'), findsOneWidget);
        expect(find.text('Synced local reply'), findsOneWidget);

        // Read-only while backend is unavailable: submit, regenerate, and restoreFullHistory are all blocked.
        expect(c.submit('Should not append'), isFalse);
        await c.regenerate();
        await c.restoreFullHistory();
        await tester.pump();
        expect(find.text('Should not append'), findsNothing);
        expect(find.text('Synced local reply'), findsOneWidget);
        expect(
          (await chats.getSession(session.id))!.compactedSummary,
          'Earlier summary',
        );
      }

      // Once local backend resolves and disclaimer is accepted, mutations work again.
      localBackend.value = _Device();
      await tester.pumpAndSettle();
      expect(c.backendUnavailable, isFalse);
      await c.restoreFullHistory();
      expect((await chats.getSession(session.id))!.compactedSummary, isNull);
    },
  );

  testWidgets(
    'loading local backend never falls back to cloud and recovers once resolved',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 860);
      addTearDown(tester.view.reset);
      await providers.upsertProvider(provider);
      await providers.setKey(provider.id, 'key');
      MoodiaryKVs.assistantDisclaimerAccepted.set(true);
      MoodiaryKVs.assistantLocalDisclaimerAccepted.set(true);
      setAssistantDefault(localProviderId);
      final localBackend = ValueNotifier<_Device?>(null);
      addTearDown(localBackend.dispose);

      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            moodiaryDatabaseProvider.overrideWithValue(db),
            chatRepositoryProvider.overrideWithValue(chats),
            llmProviderRepositoryProvider.overrideWithValue(providers),
            llmPresetRepositoryProvider.overrideWithValue(FakePresets()),
            assistantServiceProvider.overrideWithValue(service),
            localAssistantProvider.overrideWith(
              (ref) => watchListenable(ref, localBackend),
            ),
          ],
          child: TranslationProvider(
            child: MuiTestApp(
              density: const MuiDensity.pointer(),
              platform: .macOS,
              home: DesktopAssistantPage(
                openSettings: (path, {providerId}) => settings = path,
                openDiary: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // While physicalMemory / local backend is unresolved, local draft never
      // silently falls back to the configured cloud provider, while keeping the
      // canvas & banner mounted so the user could explicitly pick cloud if desired.
      expect(find.text('model-one'), findsNothing);
      expect(find.text(l10n.assistant.notConfiguredBanner), findsOneWidget);
      await tester.enterText(find.byType(EditableText), 'Draft while loading');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'Draft while loading',
      );
      expect(await chats.getAllSessions(), isEmpty);

      // Once local backend resolves, DesktopAssistantPage updates backends.
      localBackend.value = _Device();
      await tester.pumpAndSettle();
      expect(find.text('small'), findsOneWidget);
      expect(find.text(l10n.assistant.notConfiguredBanner), findsNothing);
    },
  );

  Future<ChatSession> start(WidgetTester tester) async {
    final current = await seed('Current', 0);
    service.controlled = true;
    await mount(tester);
    await send(tester, 'Question');
    expect(service.calls, hasLength(1));
    return current;
  }

  test(
    'a superseded read cannot replace a newer load of the same session',
    () async {
      final chat = AssistantChatController(repository: chats);
      addTearDown(chat.dispose);
      final pending = Completer<List<ChatMessage>>();
      chats.delayed['a'] = pending.future;
      final first = chat.loadSession('a');
      chats.delayed['a'] = Future.value([
        AssistantTurn.user('new').toRecord('a'),
      ]);
      await chat.loadSession('a');
      pending.complete([AssistantTurn.user('old').toRecord('a')]);
      await first;
      expect((chat.items.single as AssistantTurn).text, 'new');
    },
  );

  testWidgets('streaming deltas only notify listeners of the active reply', (
    tester,
  ) async {
    await start(tester);
    final conversation = tester
        .widget<ConversationMessages>(find.byType(ConversationMessages))
        .conversation;
    var page = 0, history = 0, reply = 0;
    conversation.addListener(() => page++);
    conversation.chat.addListener(() => history++);
    conversation.chat.streaming.addListener(() => reply++);
    service.streams.single
      ..add(const AssistantStreamEvent.reasoning('thinking'))
      ..add(const AssistantStreamEvent.text('a'))
      ..add(const AssistantStreamEvent.text('b'));
    await frames(tester);
    expect((page, history, reply), (0, 0, 3));
    expect(conversation.chat.streaming.value!.text, 'ab');
    unawaited(service.streams.single.close());
    await tester.pumpAndSettle();
  });

  testWidgets(
    'mobile sends from the composer and restores a queued draft on stop',
    (tester) async {
      final session = await seed('Mobile', 0);
      service.controlled = true;
      await mount(
        tester,
        mobileHome: MobileAssistantPage(initialSessionId: session.id),
      );
      expect(find.text('Mobile'), findsOneWidget);
      Future<void> touchSend(String text) async {
        await tester.enterText(find.byType(EditableText), text);
        await tester.pump();
        await tester.tap(find.byIcon(LucideIcons.arrowUp));
        await frames(tester);
      }

      await touchSend('Question');
      final approval = service.calls.single.toolGate!(
        '1',
        'create_category',
        '{"items":[{"name":"Travel"}]}',
      );
      await frames(tester);
      expect(find.byType(ToolApprovalCard), findsOneWidget);
      await touchSend('Draft');
      expect(await approval, isFalse);
      expect(service.calls, hasLength(1));
      await tester.tap(find.byIcon(LucideIcons.square));
      await frames(tester);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'Draft',
      );
      expect(service.streams.single.hasListener, isFalse);
      expect((await chats.getMessages(session.id)).single.content, 'Question');
      await tester.pump(const Duration(minutes: 5));
    },
  );

  testWidgets('switching before history arrives keeps the selected chat', (
    tester,
  ) async {
    final other = await seed('Other', 2);
    final old = await seed('Loading', 0);
    final pending = Completer<List<ChatMessage>>();
    chats.delayed[old.id] = pending.future;
    await mount(tester, settle: false);
    await frames(tester);
    target.value = (id: other.id, sequence: 1);
    await tester.pumpAndSettle();
    pending.complete([
      AssistantTurn.user(
        'Late history',
        createdAt: DateTime.now(),
      ).toRecord(old.id),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Other'), findsNWidgets(2));
    expect(find.text('Late history'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final switching in [true, false]) {
    testWidgets(
      'stop saves partial answer and ignores late events (switch=$switching)',
      (tester) async {
        final other = await seed('Other', 2);
        final session = await start(tester);
        final stream = service.streams.single;
        stream.add(const AssistantStreamEvent.text('Partial'));
        await frames(tester);
        if (switching) {
          await tester.tap(find.text('Other'));
          await frames(tester);
          await tester.tap(find.text(l10n.assistant.stop).last);
          await tester.pumpAndSettle();
          expect(find.text('Other'), findsNWidgets(2));
        } else {
          await tester.tap(find.byIcon(LucideIcons.square));
        }
        await frames(tester);
        expect(stream.hasListener, isFalse);
        stream.add(const AssistantStreamEvent.text('Late'));
        unawaited(stream.close());
        await tester.pumpAndSettle();
        expect((await chats.getMessages(session.id)).map((m) => m.content), [
          'Question',
          'Partial',
        ]);
        expect(await chats.getMessages(other.id), isEmpty);
        expect(find.textContaining('Late', findRichText: true), findsNothing);
      },
    );
  }

  for (final action in ['dispose', 'stop', 'finish']) {
    testWidgets('pending approval and queued reply on $action', (tester) async {
      final session = await start(tester);
      final approval = service.calls.first.toolGate!(
        '1',
        'create_category',
        '{"items":[{"name":"Travel"}]}',
      );
      await frames(tester);
      expect(find.byType(ToolApprovalCard), findsOneWidget);
      if (action == 'dispose') {
        await tester.pumpWidget(const SizedBox());
        expect(service.streams.first.hasListener, isFalse);
      } else {
        await send(tester, 'Next');
        expect(service.calls, hasLength(1));
        final input = tester
            .widget<EditableText>(find.byType(EditableText))
            .controller;
        expect(input.text, isEmpty);
        if (action == 'stop') {
          await tester.tap(find.byIcon(LucideIcons.square));
          await frames(tester);
          expect(input.text, 'Next');
        }
      }
      expect(await approval, isFalse);
      service.streams.first.add(const AssistantStreamEvent.text('First'));
      unawaited(service.streams.first.close());
      await frames(tester);
      if (action == 'finish') {
        expect(service.calls, hasLength(2));
        expect(service.calls.last.history.map((m) => m.content), [
          'Question',
          'First',
          'Next',
        ]);
        unawaited(service.streams.last.close());
        expect((await chats.getMessages(session.id)).last.content, 'Next');
      } else {
        expect(service.calls, hasLength(1));
      }
      await tester.pump(const Duration(minutes: 5));
    });
  }

  testWidgets('regenerate replaces failed answer in storage', (tester) async {
    final session = await start(tester);
    service.streams.single.addError(StateError('offline'));
    unawaited(service.streams.single.close());
    await tester.pumpAndSettle();
    expect(
      (await chats.getMessages(session.id)).last.content,
      contains('offline'),
    );
    await tester.tap(find.byIcon(LucideIcons.rotateCw));
    await frames(tester);
    expect(service.calls.last.history.single.content, 'Question');
    service.streams[1].add(const AssistantStreamEvent.text('Recovered'));
    unawaited(service.streams[1].close());
    await tester.pumpAndSettle();
    expect((await chats.getMessages(session.id)).map((m) => m.content), [
      'Question',
      'Recovered',
    ]);
  });

  testWidgets('continue after length limit replays only the accepted turn', (
    tester,
  ) async {
    final session = await start(tester);
    service.streams.single
      ..add(const AssistantStreamEvent.text('Rejected'))
      ..add(const AssistantStreamEvent.turnDiscarded())
      ..add(const AssistantStreamEvent.text('Accepted'))
      ..add(
        const AssistantStreamEvent.turn(
          finishReason: 'length',
          inputTokens: 12,
        ),
      );
    unawaited(service.streams.single.close());
    await tester.pumpAndSettle();
    expect((await chats.getMessages(session.id)).last.content, 'Accepted');
    expect(find.text(l10n.assistant.truncatedNotice), findsOneWidget);
    await tester.tap(find.byIcon(LucideIcons.arrowRight));
    await frames(tester);
    expect(service.calls[1].history.map((m) => m.content), [
      'Question',
      'Accepted',
      continueTurnForModel,
    ]);
    unawaited(service.streams.last.close());
    await tester.pumpAndSettle();
    expect(
      (await chats.getMessages(session.id)).last.content,
      continueTurnMarker,
    );
  });
}
