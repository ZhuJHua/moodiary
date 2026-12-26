import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/application/chat_items.dart';
import 'package:moodiary_assistant/src/application/context_window_usage.dart';
import 'package:moodiary_assistant/src/application/conversation_controller.dart';
import 'package:moodiary_assistant/src/application/diary_citation.dart';
import 'package:moodiary_assistant/src/application/model_selection.dart';
import 'package:moodiary_assistant/src/data/assistant.dart';
import 'package:moodiary_assistant/src/data/assistant_backends.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/data/chat_repository.dart';
import 'package:moodiary_assistant/src/data/impl/cloud_assistant.dart';
import 'package:moodiary_assistant/src/data/llm_provider_repository.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';

import '../support.dart';

class _ControlledService implements AssistantService {
  int nextInputTokens = 0;
  int nextOutputTokens = 0;
  String nextReply = 'Assistant reply';
  String summaryReply = 'Facts:\n- Earlier context summary';

  @override
  Stream<AssistantStreamEvent> chat(AssistantChatRequest request) async* {
    if (!request.tools &&
        request.systemPrompt == buildCompactionSystemPrompt()) {
      yield AssistantStreamEvent.text(summaryReply);
      return;
    }
    yield AssistantStreamEvent.text(nextReply);
    if (nextInputTokens > 0 || nextOutputTokens > 0) {
      yield AssistantStreamEvent.turn(
        finishReason: 'stop',
        inputTokens: nextInputTokens,
      );
      yield AssistantStreamEvent.usage(nextInputTokens, nextOutputTokens);
    }
  }
}

void main() {
  setUpAll(setupPluralResolvers);

  group('estimateTokens & formatContextTokens', () {
    test('estimates ASCII and non-ASCII Unicode runes cleanly', () {
      expect(estimateTokens(''), 0);
      expect(estimateTokens('abcd'), 1);
      expect(estimateTokens('abcdefgh'), 2);
      // 8 CJK runes / 1.6 = 5 tokens.
      expect(estimateTokens('今天心情非常不错'), 5);
      // Mixed 8 ASCII bytes (2) + 8 CJK runes (5) = 7 tokens.
      expect(estimateTokens('Moodiary今天心情非常不错'), 7);
    });

    test('formats token counts across K, binary powers of two, and M', () {
      expect(formatContextTokens(0), '0');
      expect(formatContextTokens(850), '850');
      expect(formatContextTokens(1350), '1.4K');
      expect(formatContextTokens(2100), '2.1K');
      expect(formatContextTokens(4096), '4K');
      expect(formatContextTokens(8192), '8K');
      expect(formatContextTokens(16384), '16K');
      expect(formatContextTokens(32000), '32K');
      expect(formatContextTokens(32500), '32.5K');
      expect(formatContextTokens(32768), '32K');
      expect(formatContextTokens(65536), '64K');
      expect(formatContextTokens(128000), '128K');
      expect(formatContextTokens(131072), '128K');
      expect(formatContextTokens(1000000), '1M');
      expect(formatContextTokens(1048576), '1M');
      expect(formatContextTokens(1500000), '1.5M');
      // Binary limit keeps used and limit in consistent 1024/1048576 units.
      expect(formatContextTokens(16300, limit: 16384), '15.9K');
      expect(formatContextTokens(16384, limit: 16384), '16K');
      expect(formatContextTokens(16300, limit: 128000), '16.3K');
    });
  });

  group('computeContextWindowUsage', () {
    test(
      'estimates system & tools baseline for local, cloud, and tools-off',
      () {
        final localWithTools = computeContextWindowUsage(
          contextLimit: 32768,
          systemTokens: 1350,
          toolsEnabled: true,
          canSendImage: false,
          notes: '',
          items: const [],
        );
        expect(localWithTools.systemAndTools, 1350);
        expect(localWithTools.conversation, 0);
        expect(localWithTools.available, 32768 - 1350);

        final cloudWithNotes = computeContextWindowUsage(
          contextLimit: 128000,
          systemTokens: 2100,
          toolsEnabled: true,
          canSendImage: true,
          notes: 'Always answer concisely.', // 24 ASCII bytes = 6 tokens
          items: const [],
        );
        expect(cloudWithNotes.systemAndTools, 2100 + 6);
        expect(cloudWithNotes.limit, 128000);

        final toolsOff = computeContextWindowUsage(
          contextLimit: 64000,
          systemTokens: 250,
          toolsEnabled: false,
          canSendImage: false,
          notes: '12345678', // 2 tokens
          items: const [],
        );
        expect(toolsOff.systemAndTools, 250 + 2);
      },
    );

    test('includes live draftText, citedDiaryId, and pendingImageName', () {
      final base = computeContextWindowUsage(
        contextLimit: 32000,
        systemTokens: 2100,
        toolsEnabled: true,
        canSendImage: true,
        notes: '',
        items: const [],
      );
      final withDraft = computeContextWindowUsage(
        contextLimit: 32000,
        systemTokens: 2100,
        toolsEnabled: true,
        canSendImage: true,
        notes: '',
        items: const [],
        draftText: 'a' * 400, // 100 tokens
      );
      expect(withDraft.conversation - base.conversation, 100);

      final withCitation = computeContextWindowUsage(
        contextLimit: 32000,
        systemTokens: 2100,
        toolsEnabled: true,
        canSendImage: true,
        notes: '',
        items: const [],
        draftText: 'a' * 400,
        citedDiaryId: 'diary-42',
      );
      expect(
        withCitation.conversation,
        estimateTokens(diaryCitationForModel('diary-42', 'a' * 400)),
      );

      final withImage = computeContextWindowUsage(
        contextLimit: 32000,
        systemTokens: 2100,
        toolsEnabled: true,
        canSendImage: true,
        notes: '',
        items: const [],
        pendingImageName: 'photo.jpg',
      );
      expect(withImage.conversation, kEstimatedImageTokens);

      final pending = [(name: 'notes.md', content: '# Hello\n${'a' * 400}')];
      final withFiles = computeContextWindowUsage(
        contextLimit: 32000,
        systemTokens: 1350,
        toolsEnabled: true,
        canSendImage: false,
        notes: '',
        items: const [],
        pendingFiles: pending,
      );
      expect(
        withFiles.conversation,
        estimateTokens(attachedFilesForModel(pending, '')),
      );
    });

    test('anchors on valid inputTokens + replayable visible reply text + draftDelta and clamps ratio', () {
      final u1 = AssistantTurn.user('Hello');
      // Aggregate multi-round outputTokens (5000) is ignored in favor of visible text ('a' * 2000 = 500 tokens).
      final a1 = AssistantTurn.assistant('a' * 2000)
          .copyWith(inputTokens: 10000, outputTokens: 5000);

      final anchored = computeContextWindowUsage(
        contextLimit: 16384,
        systemTokens: 1350,
        toolsEnabled: true,
        canSendImage: false,
        notes: '',
        items: [u1, a1],
        draftText: 'a' * 80, // 20 tokens
      );
      // total = 10000 + 500 + 20 = 10520; sys = 1350; conv = 9170
      expect(anchored.systemAndTools, 1350);
      expect(anchored.conversation, 9170);
      expect(anchored.used, 10520);
      expect(anchored.available, 16384 - 10520);

      // Overflow clamps available to 0 and ratio to 1.0 while keeping used truthful.
      final overflow = computeContextWindowUsage(
        contextLimit: 8000,
        systemTokens: 1350,
        toolsEnabled: true,
        canSendImage: false,
        notes: '',
        items: [u1, a1],
      );
      expect(overflow.used, 10500);
      expect(overflow.available, 0);
      expect(overflow.ratio, 1.0);
    });
  });

  group('AssistantConversationController context accounting lifecycle', () {
    late MoodiaryDatabase db;
    late ChatRepository chats;
    late LlmProviderRepository providers;
    late MemoryRepository memories;
    late _ControlledService service;
    late FakeLocalBackend localBackend;
    late LlmProvider cloudProvider;

    setUp(() async {
      final secure = MemorySecureKVStorage();
      KVStore.installForTesting(MemoryKVStorage());
      SecureKVStore.installForTesting(secure);
      addTearDown(KVStore.resetForTesting);
      addTearDown(SecureKVStore.resetForTesting);
      MoodiaryKVs.assistantDisclaimerAccepted.set(true);
      MoodiaryKVs.assistantLocalDisclaimerAccepted.set(true);

      db = MoodiaryDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      chats = ChatRepository(db);
      addTearDown(chats.dispose);
      providers = LlmProviderRepository(db, secure);
      addTearDown(providers.dispose);
      memories = MemoryRepository(db);
      service = _ControlledService();
      localBackend = FakeLocalBackend(
        models: const ['qwen-local'],
        contextLimit: 65536,
        reasoning: true,
      );

      cloudProvider = LlmProvider.create(
        name: 'Preset Cloud',
        type: .openaiCompletions,
        baseUrl: 'https://api.example.com/v1',
        defaultModel: 'custom-128k',
        presetId: 'preset-cloud',
        sortOrder: 0,
        toolCall: true,
      );
      await providers.upsertProvider(cloudProvider);
      await providers.setKey(cloudProvider.id, 'sk-test');
    });

    AssistantConversationController createController({
      int cloudContextLimit = 128000,
    }) {
      final presetRepo = FakePresets([
        LlmProviderPreset(
          id: 'preset-cloud',
          name: 'Preset Cloud',
          models: [
            LlmModelPreset(
              id: 'custom-128k',
              name: 'Custom 128K',
              protocol: .openaiCompletions,
              baseUrl: 'https://api.example.com/v1',
              contextLimit: cloudContextLimit,
              outputLimit: 8192,
              toolCall: true,
              reasoning: false,
            ),
          ],
        ),
      ]);
      final backends = AssistantBackends(
        CloudAssistant(service, providers, presetRepo),
        localBackend,
      );
      final controller = AssistantConversationController(
        chats: chats,
        selection: AssistantModelSelection(backends, presetRepo),
        memories: memories,
        translations: AppLocale.zh.buildSync(),
      );
      addTearDown(controller.dispose);
      return controller;
    }

    test('reopening saved cloud and local sessions restores lastTurnInputTokens from DB', () async {
      final cloudSession = ChatSession.create(
        providerId: cloudProvider.id,
        model: 'custom-128k',
      );
      final t0 = DateTime.utc(2026, 5, 1, 10);
      await chats.upsertSession(cloudSession);
      await chats.addMessage(
        AssistantTurn.user('Turn 1', createdAt: t0).toRecord(cloudSession.id),
      );
      await chats.addMessage(
        AssistantTurn.assistant(
              'Reply 1',
              createdAt: t0.add(const Duration(seconds: 1)),
              model: 'custom-128k',
              providerId: cloudProvider.id,
            )
            .copyWith(inputTokens: 4200, outputTokens: 180)
            .toRecord(cloudSession.id),
      );
      await chats.addMessage(
        AssistantTurn.user(
          'Turn 2',
          createdAt: t0.add(const Duration(seconds: 2)),
        ).toRecord(cloudSession.id),
      );
      await chats.addMessage(
        AssistantTurn.assistant(
              'a' * 1600,
              createdAt: t0.add(const Duration(seconds: 3)),
              model: 'custom-128k',
              providerId: cloudProvider.id,
            )
            .copyWith(inputTokens: 9600, outputTokens: 2500)
            .toRecord(cloudSession.id),
      );

      final controller = createController(cloudContextLimit: 128000);
      await controller.loadSessionById(cloudSession.id);

      expect(controller.lastTurnInputTokens, 9600);
      final cloudUsage = controller.contextWindowUsage();
      expect(cloudUsage.limit, 128000);
      expect(cloudUsage.used, 10000);
      expect(cloudUsage.systemAndTools, 2100);
      expect(cloudUsage.conversation, 7900);

      // Now verify a saved RAM-scaled 64K local session.
      final localSession = ChatSession.create(
        providerId: localProviderId,
        model: 'qwen-local',
      );
      await chats.upsertSession(localSession);
      await chats.addMessage(
        AssistantTurn.user('Local hi', createdAt: t0).toRecord(localSession.id),
      );
      await chats.addMessage(
        AssistantTurn.assistant(
              'a' * 1000,
              createdAt: t0.add(const Duration(seconds: 1)),
              model: 'qwen-local',
              providerId: localProviderId,
            )
            .copyWith(inputTokens: 5100, outputTokens: 1800)
            .toRecord(localSession.id),
      );

      await controller.loadSessionById(localSession.id);
      expect(controller.isOffline, isTrue);
      expect(controller.lastTurnInputTokens, 5100);
      final localUsage = controller.contextWindowUsage();
      expect(localUsage.limit, 65536);
      expect(localUsage.used, 5350);
      expect(localUsage.systemAndTools, 1350);
      expect(localUsage.conversation, 4000);
    });

    test('compact() and restoreFullHistory() invalidate anchor immediately and re-anchor on next turn', () async {
      final session = ChatSession.create(
        providerId: cloudProvider.id,
        model: 'custom-128k',
      );
      await chats.upsertSession(session);
      final base = DateTime.utc(2026, 5, 2, 12);
      for (var i = 0; i < 6; i++) {
        await chats.addMessage(
          AssistantTurn.user(
            'User turn $i ' * 30,
            createdAt: base.add(Duration(minutes: i * 2)),
          ).toRecord(session.id),
        );
        final reply =
            AssistantTurn.assistant(
              'Assistant reply $i ' * 30,
              createdAt: base.add(Duration(minutes: i * 2 + 1)),
              model: 'custom-128k',
              providerId: cloudProvider.id,
            ).copyWith(
              inputTokens: i == 5 ? 24000 : 0,
              outputTokens: i == 5 ? 600 : 0,
            );
        await chats.addMessage(reply.toRecord(session.id));
      }

      final controller = createController();
      await controller.loadSessionById(session.id);
      expect(controller.contextWindowUsage().used, 24135);
      expect(controller.canCompact, isTrue);
      expect(controller.isCompacted, isFalse);

      // Manual compact invalidates the 24,000 pre-compaction anchor immediately.
      final compacted = await controller.compact();
      expect(compacted, CompactionResult.compacted);
      expect(controller.isCompacted, isTrue);
      final compactedUsage = controller.contextWindowUsage();
      expect(compactedUsage.used, lessThan(6000));

      // Reopening the compacted session from DB BEFORE next turn also stays un-anchored!
      final reopened = createController();
      await reopened.loadSessionById(session.id);
      expect(reopened.isCompacted, isTrue);
      expect(reopened.contextWindowUsage().used, compactedUsage.used);

      // Restoring full history restores full usage (> compacted).
      await controller.restoreFullHistory();
      expect(controller.isCompacted, isFalse);
      final restoredUsage = controller.contextWindowUsage();
      expect(restoredUsage.used, greaterThan(compactedUsage.used));

      // Next turn re-anchors cleanly on the new backend inputTokens + visible reply text.
      service
        ..nextInputTokens = 14200
        ..nextOutputTokens = 3000
        ..nextReply = 'a' * 1200;
      expect(controller.submit('Follow up'), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(controller.sending, isFalse);
      expect(controller.contextWindowUsage().used, 14500);
    });

    test(
      'a new message on a serial backend cancels a running compaction',
      () async {
        var cancelled = false;
        final summary = StreamController<AssistantStreamEvent>(
          onCancel: () => cancelled = true,
        );
        localBackend = FakeLocalBackend(
          models: const ['qwen-local'],
          contextLimit: 65536,
          onComplete: (_) => summary.stream,
        );
        final session = ChatSession.create(
          providerId: localProviderId,
          model: 'qwen-local',
        ).copyWith(title: 'Titled');
        await chats.upsertSession(session);
        final base = DateTime.utc(2026, 5, 2, 12);
        for (var i = 0; i < 6; i++) {
          final at = base.add(Duration(minutes: i));
          await chats.addMessage(
            (i.isEven
                    ? AssistantTurn.user('Question $i ' * 30, createdAt: at)
                    : AssistantTurn.assistant(
                        'Reply $i ' * 30,
                        createdAt: at,
                      ).copyWith(inputTokens: 60000))
                .toRecord(session.id),
          );
        }
        final controller = createController();
        await controller.loadSessionById(session.id);

        final compacting = controller.compact();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(localBackend.tasks, hasLength(1));
        expect(cancelled, isFalse);

        expect(controller.submit('Next'), isTrue);
        expect(await compacting, isNull);
        expect(cancelled, isTrue);
        expect(controller.isCompacted, isFalse);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(localBackend.requests, hasLength(1));
      },
    );

    test('warmUp fires on refreshReady, applyModel, and addPendingFiles when ready', () async {
      final controller = createController();
      // Default active backend is local when installed -> refreshReady warms it up.
      await controller.refreshReady();
      expect(localBackend.warmUps, [(localProviderId, 'qwen-local')]);

      // Switching to cloud does not warm up local; switching back to local does.
      expect(
        await controller.applyModel((
          providerId: cloudProvider.id,
          modelId: 'custom-128k',
          level: null,
        )),
        isTrue,
      );
      expect(localBackend.warmUps, hasLength(1));

      expect(
        await controller.applyModel((
          providerId: localProviderId,
          modelId: 'qwen-local',
          level: null,
        )),
        isTrue,
      );
      expect(localBackend.warmUps, hasLength(2));

      // Attaching a pending file warms up the active local model.
      expect(
        controller.addPendingFiles([(name: 'note.md', content: 'hello')]),
        0,
      );
      expect(localBackend.warmUps, [
        (localProviderId, 'qwen-local'),
        (localProviderId, 'qwen-local'),
        (localProviderId, 'qwen-local'),
      ]);
    });
  });
}
